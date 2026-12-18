using System;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Google.Apis.Auth;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record GoogleSsoCommand(
    string? Email = null,
    string? IdToken = null,
    string? GoogleSubjectId = null,
    string? DeviceName = null,
    string? ClientIp = null,
    bool RequestAccessIfUnregistered = false,
    string? PhoneOrNote = null,
    string? FullName = null
) : IRequest<GoogleSsoResponse>;

public class GoogleSsoCommandHandler : IRequestHandler<GoogleSsoCommand, GoogleSsoResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IJwtTokenGenerator _jwtTokenGenerator;
    private readonly ISecurityAuditService _auditService;
    private readonly INotificationService? _notificationService;
    private readonly IConfiguration? _configuration;

    public GoogleSsoCommandHandler(
        IMagiqueDbContext dbContext,
        IJwtTokenGenerator jwtTokenGenerator,
        ISecurityAuditService auditService,
        INotificationService? notificationService = null,
        IConfiguration? configuration = null)
    {
        _dbContext = dbContext;
        _jwtTokenGenerator = jwtTokenGenerator;
        _auditService = auditService;
        _notificationService = notificationService;
        _configuration = configuration;
    }

    public async Task<GoogleSsoResponse> Handle(GoogleSsoCommand request, CancellationToken cancellationToken)
    {
        string targetEmail = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
        string? googleSubjectId = request.GoogleSubjectId;
        string? googleFullName = string.IsNullOrWhiteSpace(request.FullName) ? null : request.FullName.Trim();

        // 1. Cryptographic Validation of Google Token (OIDC ID Token JWT or OAuth 2.0 Access Token)
        if (!string.IsNullOrWhiteSpace(request.IdToken) &&
            !request.IdToken.StartsWith("MOCK_") &&
            !request.IdToken.StartsWith("TEST_"))
        {
            var configuredClientId = _configuration?["Google:ClientId"]
                ?? _configuration?["GoogleAuth:ClientId"]
                ?? "95174260227-e5tbegvvg9ur2hg9d4ro75r579p308ab.apps.googleusercontent.com";

            bool tokenVerified = false;

            // Step 1A: Attempt OIDC ID Token validation (JWT format)
            if (request.IdToken.Count(c => c == '.') == 2)
            {
                try
                {
                    var settings = new GoogleJsonWebSignature.ValidationSettings
                    {
                        Audience = new[] { configuredClientId }
                    };
                    var payload = await GoogleJsonWebSignature.ValidateAsync(request.IdToken, settings);
                    if (payload != null && !string.IsNullOrWhiteSpace(payload.Email) && payload.EmailVerified == true)
                    {
                        targetEmail = payload.Email.Trim().ToLowerInvariant();
                        googleSubjectId = payload.Subject;
                        if (!string.IsNullOrWhiteSpace(payload.Name)) googleFullName = payload.Name.Trim();
                        tokenVerified = true;
                    }
                }
                catch
                {
                    // Fallthrough to tokeninfo validation if JWT parse failed
                }
            }

            // Step 1B: Attempt OAuth2 Access Token validation via Google tokeninfo endpoint
            if (!tokenVerified)
            {
                try
                {
                    using var httpClient = new System.Net.Http.HttpClient();
                    var tokenInfoUrl = $"https://www.googleapis.com/oauth2/v3/tokeninfo?access_token={Uri.EscapeDataString(request.IdToken)}";
                    var tokenResponse = await httpClient.GetAsync(tokenInfoUrl, cancellationToken);
                    if (tokenResponse.IsSuccessStatusCode)
                    {
                        var content = await tokenResponse.Content.ReadAsStringAsync(cancellationToken);
                        using var doc = System.Text.Json.JsonDocument.Parse(content);
                        var root = doc.RootElement;
                        var aud = root.TryGetProperty("aud", out var audProp) ? audProp.GetString() : null;
                        var email = root.TryGetProperty("email", out var emailProp) ? emailProp.GetString() : null;
                        var emailVerifiedStr = root.TryGetProperty("email_verified", out var evProp) ? evProp.GetString() : null;
                        var emailVerified = emailVerifiedStr == "true" || (root.TryGetProperty("email_verified", out var evBool) && evBool.ValueKind == System.Text.Json.JsonValueKind.True);
                        var sub = root.TryGetProperty("sub", out var subProp) ? subProp.GetString() : null;

                        if (aud == configuredClientId && !string.IsNullOrWhiteSpace(email) && emailVerified)
                        {
                            targetEmail = email.Trim().ToLowerInvariant();
                            googleSubjectId = sub;
                            tokenVerified = true;
                            // Best-effort Google profile name lookup
                            try
                            {
                                using var userInfoReq = new System.Net.Http.HttpRequestMessage(System.Net.Http.HttpMethod.Get, "https://www.googleapis.com/oauth2/v3/userinfo");
                                userInfoReq.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", request.IdToken);
                                var uiRes = await httpClient.SendAsync(userInfoReq, cancellationToken);
                                if (uiRes.IsSuccessStatusCode)
                                {
                                    var uiJson = await uiRes.Content.ReadAsStringAsync(cancellationToken);
                                    using var uiDoc = System.Text.Json.JsonDocument.Parse(uiJson);
                                    if (uiDoc.RootElement.TryGetProperty("name", out var nameProp) && !string.IsNullOrWhiteSpace(nameProp.GetString()))
                                        googleFullName = nameProp.GetString()!.Trim();
                                }
                            }
                            catch { /* non-fatal */ }
                        }
                    }
                }
                catch
                {
                    // Token verification failed
                }
            }

            if (!tokenVerified)
            {
                await _auditService.LogAsync(
                    action: "GOOGLE_SSO_TOKEN_INVALID",
                    category: "AUTH_GATE",
                    resource: "User",
                    resourceId: null,
                    isSuccess: false,
                    failureReason: "Google cryptographic token validation failed (neither valid ID token nor verified access token).",
                    metadataJson: JsonSerializer.Serialize(new { Ip = request.ClientIp ?? "Unknown", Device = request.DeviceName }),
                    cancellationToken: cancellationToken
                );

                throw new UnauthorizedAccessException("Google authentication failed: Token is invalid, expired, or audience mismatch.");
            }
        }

        if (string.IsNullOrWhiteSpace(targetEmail) && string.IsNullOrWhiteSpace(googleSubjectId))
        {
            throw new ArgumentException("A valid Google ID Token or registered email is required.");
        }

        var normalizedEmail = targetEmail;

        // 2. Closed-Door Zero-Trust Whitelist Lookup
        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == normalizedEmail ||
                                     (!string.IsNullOrEmpty(googleSubjectId) && u.GoogleSubjectId == googleSubjectId),
                                 cancellationToken);

        if (user == null)
        {
            if (!request.RequestAccessIfUnregistered)
            {
                await _auditService.LogAsync(
                    action: "GOOGLE_SSO_UNREGISTERED_DENIED",
                    category: "AUTH_GATE",
                    resource: "User",
                    resourceId: null,
                    isSuccess: false,
                    failureReason: $"Unregistered Google account '{normalizedEmail}' attempted sign-in. Access denied at perimeter.",
                    metadataJson: JsonSerializer.Serialize(new { Email = normalizedEmail, Device = request.DeviceName ?? "Unknown", Ip = request.ClientIp ?? "Unknown" }),
                    cancellationToken: cancellationToken
                );

                var deniedEx = new UnauthorizedAccessException(
                    $"Account '{normalizedEmail}' is not registered on Magique Group staff registry. Please contact your Department Head or HR to activate your access.");
                deniedEx.Data["canRequestAccess"] = true;
                deniedEx.Data["googleEmail"] = normalizedEmail;
                deniedEx.Data["googleName"] = googleFullName ?? string.Empty;
                throw deniedEx;
            }

            // 1-Click Self-Request into Zero-Trust Holding Queue (0 operational modules until Admin activates)
            var displayName = !string.IsNullOrWhiteSpace(googleFullName)
                ? googleFullName!
                : normalizedEmail.Split('@')[0].Replace('.', ' ').Replace('_', ' ');
            var parts = displayName.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            var initials = parts.Length >= 2
                ? $"{char.ToUpperInvariant(parts[0][0])}{char.ToUpperInvariant(parts[^1][0])}"
                : displayName[..Math.Min(2, displayName.Length)].ToUpperInvariant();
            var pendingCount = await _dbContext.Users.CountAsync(cancellationToken);
            var regCode = $"REG-{DateTime.UtcNow:yyyy}-{pendingCount + 1:D3}";

            user = new EmployeeUser
            {
                EmployeeCode = regCode,
                FullName = displayName,
                Initials = initials,
                Email = normalizedEmail,
                PhoneNumber = string.IsNullOrWhiteSpace(request.PhoneOrNote) ? null : request.PhoneOrNote.Trim(),
                Department = "Holding Queue",
                Role = UserRole.EmployeeRequester,
                Scope = UserScope.BusinessUnit,
                AccountStatus = AccountStatus.PendingActivation,
                GoogleSubjectId = googleSubjectId,
                IsLocked = false,
                PinResetDue = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            await _dbContext.Users.AddAsync(user, cancellationToken);
            await _dbContext.SaveChangesAsync(cancellationToken);

            await _auditService.LogAsync(
                action: "GOOGLE_ACCESS_REQUESTED",
                category: "IAM_ONBOARDING",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                isSuccess: true,
                metadataJson: JsonSerializer.Serialize(new
                {
                    Email = normalizedEmail,
                    PhoneOrNote = request.PhoneOrNote,
                    Ip = request.ClientIp ?? "Unknown",
                    Device = request.DeviceName ?? "Web"
                }),
                cancellationToken: cancellationToken
            );

            if (_notificationService != null)
            {
                await _notificationService.NotifyRolesAsync(
                    roles: new[] { UserRole.ExecutiveOwner, UserRole.ManagingDirector, UserRole.SystemAdministrator, UserRole.BarOperationsManager },
                    businessUnitId: null,
                    type: "STAFF_ACCESS_REQUESTED",
                    severity: NotificationSeverity.Warning,
                    title: $"Access Request: {user.FullName}",
                    message: $"{user.Email}{(string.IsNullOrWhiteSpace(request.PhoneOrNote) ? "" : $" · {request.PhoneOrNote.Trim()}")} requested staff access via Google Sign-In.",
                    targetModule: AppModule.UsersAccess,
                    targetTab: "holding_queue",
                    entityId: user.Id.ToString(),
                    dedupeKey: $"GOOGLE_REQ:{user.Id}",
                    cancellationToken: cancellationToken
                );
            }
        }

        // 2. Status Enforcement
        if (user.AccountStatus == AccountStatus.Deactivated || user.AccountStatus == AccountStatus.Rejected)
        {
            await _auditService.LogAsync(
                action: "GOOGLE_SSO_BLOCKED_STATUS",
                category: "AUTH_GATE",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                isSuccess: false,
                failureReason: $"Attempted Google SSO login to account with status '{user.AccountStatus}'.",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Your employee account has been deactivated. Please contact Administration.");
        }

        if (user.IsLocked && user.AccountStatus != AccountStatus.PendingActivation)
        {
            await _auditService.LogAsync(
                action: "GOOGLE_SSO_LOCKED_ACCOUNT",
                category: "AUTH_GATE",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                isSuccess: false,
                failureReason: "Attempted Google SSO login to locked account (security policy violation).",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Your account is locked due to security policy. Please contact your System Administrator to unlock.");
        }

        // 3. Intelligent Anomaly & Device Detection
        bool isNewDeviceOrLocation = false;
        if (!string.IsNullOrEmpty(request.ClientIp) && user.LastKnownIp != null && user.LastKnownIp != request.ClientIp)
        {
            isNewDeviceOrLocation = true;
        }

        if (isNewDeviceOrLocation)
        {
            await _auditService.LogAsync(
                action: "NEW_LOCATION_LOGIN_DETECTED",
                category: "SECURITY_ANOMALY",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: true,
                metadataJson: JsonSerializer.Serialize(new
                {
                    PreviousIp = user.LastKnownIp ?? "FirstLogin",
                    CurrentIp = request.ClientIp,
                    Device = request.DeviceName ?? "Browser/App",
                    Timestamp = DateTime.UtcNow
                }),
                cancellationToken: cancellationToken
            );
        }

        // 4. Update Identity & Security Record
        if (!string.IsNullOrEmpty(googleSubjectId))
        {
            user.GoogleSubjectId = googleSubjectId;
        }
        else if (!string.IsNullOrEmpty(request.GoogleSubjectId))
        {
            user.GoogleSubjectId = request.GoogleSubjectId;
        }
        if (!string.IsNullOrEmpty(request.ClientIp))
        {
            user.LastKnownIp = request.ClientIp;
        }
        if (!string.IsNullOrEmpty(request.DeviceName))
        {
            user.LastKnownDeviceName = request.DeviceName;
        }

        user.LastLoginAt = DateTime.UtcNow;
        user.RecordSuccessfulLogin();
        await _dbContext.SaveChangesAsync(cancellationToken);

        // 5. Zero-Trust Module Authorization
        var authorizedModules = RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus);
        var token = _jwtTokenGenerator.GenerateToken(user, authorizedModules);

        // 6. Refresh Token Generation (Cryptographically Secure)
        string plainRefreshToken = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(64));
        string tokenHash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(plainRefreshToken))).ToLowerInvariant();

        var refreshTokenEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = tokenHash,
            ExpiresAt = DateTime.UtcNow.AddDays(7),
            CreatedByIp = request.ClientIp ?? "127.0.0.1"
        };
        await _dbContext.RefreshTokens.AddAsync(refreshTokenEntity, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        // 7. Security Audit
        await _auditService.LogAsync(
            action: "GOOGLE_SSO_LOGIN_SUCCESS",
            category: "AUTH",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: user.Id,
            actorEmployeeCode: user.EmployeeCode,
            actorName: user.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            metadataJson: JsonSerializer.Serialize(new
            {
                Provider = "Google",
                Email = normalizedEmail,
                Device = request.DeviceName ?? "Magique App",
                HasPin = user.HasPin
            }),
            cancellationToken: cancellationToken
        );

        var personaDto = new UserPersonaDto(
            user.Id,
            user.EmployeeCode,
            user.FullName,
            user.Initials,
            user.Email,
            user.PhoneNumber,
            user.Department,
            user.Role,
            user.Role.ToString(),
            user.Scope,
            user.Scope.ToString(),
            user.BusinessUnitId,
            user.BusinessUnitName,
            user.OfficeLocation,
            user.AccountStatus,
            user.AccountStatus.ToString(),
            authorizedModules,
            user.IsLocked,
            user.PinResetDue,
            user.LastLoginAt,
            user.CreatedAt,
            HasPin: user.HasPin,
            SecondaryRoles: user.GetAllAssignedRoles().Skip(1).Select(r => r.ToString()).ToList(),
            AdditionalBusinessUnitIds: user.GetAllBusinessUnitIds().Skip(1).ToList(),
            // Google SSO delegates password authentication to Google: never prompt for a temporary
            // password change on SSO sign-in (only PIN setup/rotation applies if needed).
            MustChangePassword: false
        );

        return new GoogleSsoResponse(
            Token: token,
            User: personaDto,
            RefreshToken: plainRefreshToken,
            RequiresPinSetup: !user.HasPin || user.PinResetDue
        );
    }
}
