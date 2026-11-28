using System.Net;
using System.Net.Http.Json;
using System.Net.Mail;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Notifications;
using Magique.Domain.Enums;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Magique.Infrastructure.Notifications;

/// <summary>
/// Phase 3 External Channel Dispatcher:
/// Dispatches notifications to configured SMTP Email, Outbound Webhook (Slack/WhatsApp/Teams),
/// and Push Gateway (FCM/APNs) without blocking the primary API transaction.
/// Gracefully no-ops when external channel credentials are not configured in local dev.
/// </summary>
public class ExternalNotificationDispatcher : IExternalNotificationDispatcher
{
    private static readonly HttpClient SharedHttpClient = new() { Timeout = TimeSpan.FromSeconds(6) };

    private readonly IConfiguration _configuration;
    private readonly ILogger<ExternalNotificationDispatcher> _logger;

    public ExternalNotificationDispatcher(
        IConfiguration configuration,
        ILogger<ExternalNotificationDispatcher> logger)
    {
        _configuration = configuration;
        _logger = logger;
    }

    public async Task DispatchAsync(
        NotificationDto notification,
        string? recipientEmail,
        IReadOnlyList<string> deviceTokens,
        CancellationToken cancellationToken = default)
    {
        var tasks = new List<Task>();

        // 1. Outbound Webhook (e.g., Slack / Teams / WhatsApp Gateway)
        var webhookUrl = _configuration["Notifications:Webhook:Url"];
        if (!string.IsNullOrWhiteSpace(webhookUrl))
        {
            tasks.Add(SendWebhookAsync(webhookUrl, notification, cancellationToken));
        }

        // 2. SMTP Email (for Warning & Critical alerts, or all if configured)
        var smtpHost = _configuration["Notifications:Smtp:Host"];
        if (!string.IsNullOrWhiteSpace(smtpHost) && !string.IsNullOrWhiteSpace(recipientEmail))
        {
            var criticalOnly = _configuration.GetValue("Notifications:Smtp:CriticalAndWarningOnly", true);
            if (!criticalOnly || notification.Severity != NotificationSeverity.Info)
            {
                tasks.Add(SendSmtpEmailAsync(smtpHost, recipientEmail, notification));
            }
        }

        // 3. Push Gateway / FCM HTTP Endpoint
        var pushEndpoint = _configuration["Notifications:Push:Endpoint"];
        var pushApiKey = _configuration["Notifications:Push:ApiKey"];
        if (!string.IsNullOrWhiteSpace(pushEndpoint) && deviceTokens.Count > 0)
        {
            tasks.Add(SendPushAsync(pushEndpoint, pushApiKey, deviceTokens, notification, cancellationToken));
        }

        if (tasks.Count > 0)
        {
            await Task.WhenAll(tasks);
        }
    }

    private async Task SendWebhookAsync(string webhookUrl, NotificationDto notification, CancellationToken cancellationToken)
    {
        try
        {
            var payload = new
            {
                eventType = notification.Type,
                severity = notification.SeverityName,
                title = notification.Title,
                message = notification.Message,
                module = notification.TargetModuleName,
                entityId = notification.EntityId,
                timestampUtc = notification.CreatedAt
            };
            using var response = await SharedHttpClient.PostAsJsonAsync(webhookUrl, payload, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                _logger.LogWarning("Webhook notification delivery returned {StatusCode} for {Type}", response.StatusCode, notification.Type);
            }
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "Webhook notification delivery failed for {Type}", notification.Type);
        }
    }

    private async Task SendSmtpEmailAsync(string smtpHost, string recipientEmail, NotificationDto notification)
    {
        try
        {
            var port = _configuration.GetValue("Notifications:Smtp:Port", 587);
            var username = _configuration["Notifications:Smtp:Username"];
            var password = _configuration["Notifications:Smtp:Password"];
            var fromAddress = _configuration["Notifications:Smtp:From"] ?? username ?? "noreply@magicalnetwork.co.tz";
            var enableSsl = _configuration.GetValue("Notifications:Smtp:EnableSsl", true);

            using var client = new SmtpClient(smtpHost, port)
            {
                EnableSsl = enableSsl
            };
            if (!string.IsNullOrWhiteSpace(username))
            {
                client.Credentials = new NetworkCredential(username, password);
            }

            using var mail = new MailMessage(fromAddress, recipientEmail)
            {
                Subject = $"[Magique OS · {notification.SeverityName.ToUpperInvariant()}] {notification.Title}",
                Body = $"{notification.Message}\n\nModule: {notification.TargetModuleName}\nTime (UTC): {notification.CreatedAt:yyyy-MM-dd HH:mm:ss}"
            };

            await client.SendMailAsync(mail);
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "SMTP email notification failed for {Recipient}", recipientEmail);
        }
    }

    private async Task SendPushAsync(
        string pushEndpoint,
        string? pushApiKey,
        IReadOnlyList<string> deviceTokens,
        NotificationDto notification,
        CancellationToken cancellationToken)
    {
        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, pushEndpoint)
            {
                Content = JsonContent.Create(new
                {
                    tokens = deviceTokens,
                    notification = new
                    {
                        title = notification.Title,
                        body = notification.Message
                    },
                    data = new
                    {
                        id = notification.Id.ToString(),
                        type = notification.Type,
                        module = notification.TargetModuleName,
                        targetTab = notification.TargetTab ?? string.Empty,
                        entityId = notification.EntityId ?? string.Empty
                    }
                })
            };

            if (!string.IsNullOrWhiteSpace(pushApiKey))
            {
                req.Headers.TryAddWithoutValidation("Authorization", $"Bearer {pushApiKey}");
            }

            using var res = await SharedHttpClient.SendAsync(req, cancellationToken);
            if (!res.IsSuccessStatusCode)
            {
                _logger.LogWarning("Push gateway returned {StatusCode} for {Type}", res.StatusCode, notification.Type);
            }
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "Push notification delivery failed for {Type}", notification.Type);
        }
    }
}
