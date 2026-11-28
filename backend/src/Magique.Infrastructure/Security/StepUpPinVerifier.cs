using System;
using System.Collections.Generic;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Infrastructure.Security;

public class StepUpPinVerifier : IStepUpPinVerifier
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;
    private readonly ISystemSettingsProvider _settingsProvider;
    private readonly INotificationService? _notificationService;
    private readonly ILogger<StepUpPinVerifier> _logger;

    public StepUpPinVerifier(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService auditService,
        ISystemSettingsProvider settingsProvider,
        ILogger<StepUpPinVerifier> logger,
        INotificationService? notificationService = null)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
        _settingsProvider = settingsProvider;
        _logger = logger;
        _notificationService = notificationService;
    }

    public async Task<EmployeeUser> VerifyAndAuditAsync(
        Guid actorUserId,
        string? pin,
        string actionName,
        string category,
        string resource,
        string resourceId,
        string? notes = null,
        Dictionary<string, object>? additionalMetadata = null,
        CancellationToken cancellationToken = default)
    {
        if (actorUserId == Guid.Empty)
        {
            throw new UnauthorizedAccessException("Authentication required: Actor ID is missing.");
        }

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == actorUserId, cancellationToken);
        if (actor == null)
        {
            throw new KeyNotFoundException("User account not found.");
        }

        if (actor.AccountStatus != AccountStatus.Active)
        {
            throw new UnauthorizedAccessException($"User account is not active (status: {actor.AccountStatus}). Confirmation rejected.");
        }

        if (actor.IsLocked)
        {
            throw new UnauthorizedAccessException("Your account is locked due to repeated invalid PIN attempts. Contact an administrator to unlock.");
        }

        if (string.IsNullOrWhiteSpace(actor.PinHash) || string.IsNullOrWhiteSpace(actor.PinSalt))
        {
            throw new UnauthorizedAccessException("Security PIN is not configured for your account. Please set up a 4-digit PIN first.");
        }

        // Validate PIN format
        if (string.IsNullOrWhiteSpace(pin) || pin.Trim().Length != 4)
        {
            await _auditService.LogAsync(
                action: $"{actionName}_PIN_REQUIRED",
                category: "SECURITY_VIOLATION",
                resource: resource,
                resourceId: resourceId,
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: actor.BusinessUnitId,
                businessUnitName: actor.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Action '{actionName}' requires 4-digit Security PIN confirmation.",
                cancellationToken: cancellationToken);

            throw new UnauthorizedAccessException("4-digit Security PIN is required to confirm this action.");
        }

        // Verify cryptographic hash
        bool isValid = _pinHasher.VerifyPin(pin.Trim(), actor.PinSalt, actor.PinHash);

        int maxAttempts = await _settingsProvider.GetIntAsync("security.max_pin_attempts", 3, actor.BusinessUnitId, cancellationToken);
        if (maxAttempts <= 0) maxAttempts = 3;

        if (!isValid)
        {
            actor.RecordFailedPinAttempt(maxAttempts);
            await _dbContext.SaveChangesAsync(cancellationToken);

            int remaining = Math.Max(0, maxAttempts - actor.FailedPinAttempts);

            await _auditService.LogAsync(
                action: $"{actionName}_PIN_FAILED",
                category: "SECURITY_VIOLATION",
                resource: resource,
                resourceId: resourceId,
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: actor.BusinessUnitId,
                businessUnitName: actor.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Invalid Security PIN entered for '{actionName}'. Attempt {actor.FailedPinAttempts} of {maxAttempts}.",
                metadataJson: JsonSerializer.Serialize(new
                {
                    Action = actionName,
                    FailedAttempts = actor.FailedPinAttempts,
                    MaxAttempts = maxAttempts,
                    IsLocked = actor.IsLocked
                }),
                cancellationToken: cancellationToken);

            if (actor.IsLocked)
            {
                if (_notificationService != null)
                {
                    try
                    {
                        await _notificationService.NotifyRolesAsync(
                            new[] { UserRole.SystemAdministrator, UserRole.ManagingDirector },
                            actor.BusinessUnitId,
                            type: "SECURITY_LOCKOUT",
                            severity: NotificationSeverity.Critical,
                            title: "SECURITY ALERT: Staff Account Locked",
                            message: $"Account for {actor.FullName} ({actor.EmployeeCode}) has been automatically locked after {maxAttempts} failed PIN attempts during '{actionName}'.",
                            targetModule: AppModule.UsersAccess,
                            targetTab: "users",
                            entityId: actor.Id.ToString(),
                            cancellationToken: cancellationToken);
                    }
                    catch (Exception ex)
                    {
                        _logger.LogWarning(ex, "Failed to send account lock alert to admins for user {UserId}", actor.Id);
                    }
                }

                throw new UnauthorizedAccessException($"Your account has been locked due to {maxAttempts} consecutive invalid PIN entries. Please contact an administrator.");
            }

            throw new UnauthorizedAccessException($"Invalid Security PIN. {remaining} attempt(s) remaining before account is locked.");
        }

        // Successful PIN confirmation: reset failure counter
        actor.RecordSuccessfulPinVerification();

        var metadata = new Dictionary<string, object>
        {
            ["PinConfirmed"] = true,
            ["ConfirmationMethod"] = "StepUpPin",
            ["SignedByEmployeeCode"] = actor.EmployeeCode,
            ["SignedByName"] = actor.FullName,
            ["Action"] = actionName,
            ["ConfirmedAt"] = DateTime.UtcNow
        };

        if (!string.IsNullOrWhiteSpace(notes))
        {
            metadata["Notes"] = notes;
        }

        if (additionalMetadata != null)
        {
            foreach (var kv in additionalMetadata)
            {
                metadata[kv.Key] = kv.Value;
            }
        }

        await _auditService.LogAsync(
            action: actionName,
            category: category,
            resource: resource,
            resourceId: resourceId,
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            businessUnitId: actor.BusinessUnitId,
            businessUnitName: actor.BusinessUnitName,
            isSuccess: true,
            metadataJson: JsonSerializer.Serialize(metadata),
            cancellationToken: cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);
        return actor;
    }
}
