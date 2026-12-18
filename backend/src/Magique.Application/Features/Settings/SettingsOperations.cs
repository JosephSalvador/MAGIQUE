using System.Diagnostics;
using System.Globalization;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using MediatR;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Settings;

// ─── DTOs ─────────────────────────────────────────────────────────────────────

public record SettingsCapabilitiesDto(
    bool CanManageOrganization,
    bool CanManageSecurityPolicies,
    bool CanManageFinance,
    bool CanManageNotifications,
    bool CanBindLocalHardware,
    bool CanManageHardwareRegistry,
    bool IsGlobalScope,
    IReadOnlyList<string> Permissions
);

public record OrganizationProfileDto(
    string HoldingName,
    string HqAddress,
    string TinNumber,
    string VrnNumber,
    string ContactEmail,
    string ContactPhone,
    string DefaultCurrency
);

public record PolicySettingsDto(
    bool RequireDualPinCheckout,
    bool ForceFirstLoginPinRotation,
    int MaxLoginAttempts,
    int MaxPinAttempts,
    bool BarAutoRestockAlerts,
    bool BarMandatoryBlindAudit,
    bool EnforceCreditLimitHold
);

public record FinanceSettingsDto(
    decimal DefaultVatPercent,
    int DefaultPaymentTermsDays,
    string BaseCurrency,
    bool TraEfdEnabled,
    string InvoiceFooterNote,
    List<SequencePreviewDto> CodeSequences
);

public record SequencePreviewDto(string Prefix, int CurrentValue, string NextPreview);

public record NotificationSettingsDto(
    bool SseEnabled,
    bool EmailEnabled,
    bool WebhookEnabled,
    bool HasWebhookUrl,
    string SmtpHost,
    string SmtpFrom
);

public record EnterpriseSettingsDto(
    SettingsCapabilitiesDto Capabilities,
    OrganizationProfileDto Organization,
    PolicySettingsDto? Policies,
    FinanceSettingsDto? Finance,
    NotificationSettingsDto? Notifications
);

public record HardwareDeviceDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    Guid? LocationId,
    string? LocationName,
    string DeviceCode,
    string Name,
    string DeviceType,
    string ConnectionType,
    string ConnectionTarget,
    int? Port,
    int? PaperWidthMm,
    int? LabelHeightMm,
    string Protocol,
    bool AutoCut,
    bool OpenCashDrawerOnCash,
    bool IsDefaultForLocation,
    bool IsActive,
    DateTime? LastTestedAt,
    string? LastTestStatus,
    string? Notes
);

public record LocationDto(
    Guid Id,
    Guid BusinessUnitId,
    string Code,
    string Name,
    string LocationType,
    string Address,
    bool IsPrimary,
    bool IsActive
);

public record SystemHealthDto(
    string Status,
    string DatabaseStatus,
    long DatabaseLatencyMs,
    int BusinessUnitsCount,
    int ActiveUsersCount,
    int HardwareDevicesCount,
    DateTime ServerUtcTime,
    string SchemaArchitecture
);

// ─── GET ENTERPRISE SETTINGS (PERMISSION-SCOPED) ──────────────────────────────

public record GetEnterpriseSettingsQuery(Guid ActorUserId) : IRequest<EnterpriseSettingsDto>;

public class GetEnterpriseSettingsQueryHandler : IRequestHandler<GetEnterpriseSettingsQuery, EnterpriseSettingsDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetEnterpriseSettingsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<EnterpriseSettingsDto> Handle(GetEnterpriseSettingsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User account not found.");

        var perms = RolePermissionMatrix.GetPermissions(actor.Role, actor.AccountStatus);
        bool Has(string p) => perms.Contains(p);

        var caps = new SettingsCapabilitiesDto(
            CanManageOrganization: Has(Permissions.SettingsOrgManage),
            CanManageSecurityPolicies: Has(Permissions.SettingsSecurityManage),
            CanManageFinance: Has(Permissions.SettingsFinanceManage),
            CanManageNotifications: Has(Permissions.SettingsNotificationsManage),
            CanBindLocalHardware: Has(Permissions.HardwareBindLocal),
            CanManageHardwareRegistry: Has(Permissions.HardwareRegistryManage),
            IsGlobalScope: actor.Scope == UserScope.Global || actor.Role == UserRole.ManagingDirector || actor.Role == UserRole.SystemAdministrator,
            Permissions: perms
        );

        var rows = await _dbContext.SystemSettings
            .AsNoTracking()
            .Where(s => s.BusinessUnitId == null)
            .ToDictionaryAsync(s => s.Key, s => s.Value, StringComparer.OrdinalIgnoreCase, cancellationToken);

        string Str(string k, string d) => rows.TryGetValue(k, out var v) ? v : d;
        bool Bool(string k, bool d) => rows.TryGetValue(k, out var v) && bool.TryParse(v, out var b) ? b : d;
        int Int(string k, int d) => rows.TryGetValue(k, out var v) && int.TryParse(v, out var i) ? i : d;
        decimal Dec(string k, decimal d) => rows.TryGetValue(k, out var v) && decimal.TryParse(v, NumberStyles.Number, CultureInfo.InvariantCulture, out var m) ? m : d;

        var org = new OrganizationProfileDto(
            HoldingName: Str("org.holding_name", "Magical Network (Magique Group Ltd.)"),
            HqAddress: Str("org.hq_address", "Mikocheni, Industrial Way Road, Suredi Street, Dar es Salaam"),
            TinNumber: Str("org.tin_number", "145-882-901"),
            VrnNumber: Str("org.vrn_number", "40-228193-X"),
            ContactEmail: Str("org.contact_email", "info@magicalnetwork.co.tz"),
            ContactPhone: Str("org.contact_phone", "+255 686 430 127"),
            DefaultCurrency: Str("org.default_currency", "TZS")
        );

        PolicySettingsDto? policies = caps.CanManageSecurityPolicies
            ? new PolicySettingsDto(
                RequireDualPinCheckout: Bool("security.require_dual_pin_checkout", true),
                ForceFirstLoginPinRotation: Bool("security.force_first_login_pin_rotation", true),
                MaxLoginAttempts: Int("security.max_login_attempts", 5),
                MaxPinAttempts: Int("security.max_pin_attempts", 3),
                BarAutoRestockAlerts: Bool("operations.bar_auto_restock_alerts", true),
                BarMandatoryBlindAudit: Bool("operations.bar_mandatory_blind_audit", true),
                EnforceCreditLimitHold: Bool("operations.enforce_credit_limit_hold", true)
            )
            : null;

        FinanceSettingsDto? finance = null;
        if (caps.CanManageFinance)
        {
            var seqs = await _dbContext.IdentityCodeSequences
                .AsNoTracking()
                .OrderBy(s => s.Prefix)
                .ToListAsync(cancellationToken);

            var seqDtos = seqs.Select(s =>
            {
                var next = s.CurrentValue + 1;
                return new SequencePreviewDto(s.Prefix, s.CurrentValue, $"{s.Prefix}-{next.ToString().PadLeft(s.MinPadding, '0')}");
            }).ToList();

            finance = new FinanceSettingsDto(
                DefaultVatPercent: Dec("finance.default_vat_percent", 18m),
                DefaultPaymentTermsDays: Int("finance.default_payment_terms_days", 14),
                BaseCurrency: Str("finance.base_currency", "TZS"),
                TraEfdEnabled: Bool("finance.tra_efd_enabled", false),
                InvoiceFooterNote: Str("finance.invoice_footer_note", "Thank you for doing business with Magique Group."),
                CodeSequences: seqDtos
            );
        }

        NotificationSettingsDto? notifications = caps.CanManageNotifications
            ? new NotificationSettingsDto(
                SseEnabled: Bool("notifications.sse_enabled", true),
                EmailEnabled: Bool("notifications.email_enabled", false),
                WebhookEnabled: Bool("notifications.webhook_enabled", false),
                HasWebhookUrl: !string.IsNullOrWhiteSpace(Str("notifications.webhook_url", "")),
                SmtpHost: Str("notifications.smtp_host", ""),
                SmtpFrom: Str("notifications.smtp_from", "noreply@magicalnetwork.co.tz")
            )
            : null;

        return new EnterpriseSettingsDto(caps, org, policies, finance, notifications);
    }
}

// ─── UPDATE ORGANIZATION PROFILE ──────────────────────────────────────────────

public record UpdateOrganizationSettingsCommand(
    Guid ActorUserId,
    string HoldingName,
    string HqAddress,
    string TinNumber,
    string VrnNumber,
    string ContactEmail,
    string ContactPhone,
    string DefaultCurrency
) : IRequest<OrganizationProfileDto>;

public class UpdateOrganizationSettingsCommandHandler : IRequestHandler<UpdateOrganizationSettingsCommand, OrganizationProfileDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateOrganizationSettingsCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<OrganizationProfileDto> Handle(UpdateOrganizationSettingsCommand request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        if (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Permissions.SettingsOrgManage))
            throw new UnauthorizedAccessException("You do not have permission to update organization settings.");

        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.holding_name", request.HoldingName.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.hq_address", request.HqAddress.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.tin_number", request.TinNumber.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.vrn_number", request.VrnNumber.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.contact_email", request.ContactEmail.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.contact_phone", request.ContactPhone.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Organization", "org.default_currency", request.DefaultCurrency.Trim().ToUpperInvariant(), "String", false, actor.Id, cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "SETTINGS_ORG_UPDATED",
            category: "SETTINGS",
            resource: "SystemSetting",
            resourceId: "Organization",
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            businessUnitName: "Magique Group Holding",
            isSuccess: true,
            metadataJson: $"{{\"HoldingName\":\"{request.HoldingName.Trim()}\",\"TIN\":\"{request.TinNumber.Trim()}\"}}",
            cancellationToken: cancellationToken);

        return new OrganizationProfileDto(
            request.HoldingName.Trim(),
            request.HqAddress.Trim(),
            request.TinNumber.Trim(),
            request.VrnNumber.Trim(),
            request.ContactEmail.Trim(),
            request.ContactPhone.Trim(),
            request.DefaultCurrency.Trim().ToUpperInvariant()
        );
    }
}

// ─── UPDATE SECURITY & OPERATIONAL POLICIES (STEP-UP PIN REQUIRED) ────────────

public record UpdatePolicySettingsCommand(
    Guid ActorUserId,
    string AdminPin,
    bool RequireDualPinCheckout,
    bool ForceFirstLoginPinRotation,
    int MaxLoginAttempts,
    int MaxPinAttempts,
    bool BarAutoRestockAlerts,
    bool BarMandatoryBlindAudit,
    bool EnforceCreditLimitHold
) : IRequest<PolicySettingsDto>;

public class UpdatePolicySettingsCommandHandler : IRequestHandler<UpdatePolicySettingsCommand, PolicySettingsDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;

    public UpdatePolicySettingsCommandHandler(IMagiqueDbContext dbContext, IPinHasher pinHasher, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<PolicySettingsDto> Handle(UpdatePolicySettingsCommand request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        if (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Permissions.SettingsSecurityManage))
            throw new UnauthorizedAccessException("You do not have permission to modify security policies.");

        await SettingsUpsertHelper.VerifyStepUpPinAsync(_dbContext, _pinHasher, _auditService, actor, request.AdminPin, "SETTINGS_POLICIES_UPDATE", cancellationToken);

        int clampedLogin = Math.Clamp(request.MaxLoginAttempts, 3, 10);
        int clampedPin = Math.Clamp(request.MaxPinAttempts, 2, 6);

        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Security", "security.require_dual_pin_checkout", request.RequireDualPinCheckout.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Security", "security.force_first_login_pin_rotation", request.ForceFirstLoginPinRotation.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Security", "security.max_login_attempts", clampedLogin.ToString(CultureInfo.InvariantCulture), "Int", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Security", "security.max_pin_attempts", clampedPin.ToString(CultureInfo.InvariantCulture), "Int", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Operations", "operations.bar_auto_restock_alerts", request.BarAutoRestockAlerts.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Operations", "operations.bar_mandatory_blind_audit", request.BarMandatoryBlindAudit.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Operations", "operations.enforce_credit_limit_hold", request.EnforceCreditLimitHold.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "SETTINGS_POLICIES_UPDATED",
            category: "SECURITY",
            resource: "SystemSetting",
            resourceId: "Policies",
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            businessUnitName: "Magique Group Holding",
            isSuccess: true,
            metadataJson: $"{{\"DualPin\":{request.RequireDualPinCheckout.ToString().ToLowerInvariant()},\"MaxLogin\":{clampedLogin},\"MaxPin\":{clampedPin},\"CreditHold\":{request.EnforceCreditLimitHold.ToString().ToLowerInvariant()}}}",
            cancellationToken: cancellationToken);

        return new PolicySettingsDto(
            request.RequireDualPinCheckout,
            request.ForceFirstLoginPinRotation,
            clampedLogin,
            clampedPin,
            request.BarAutoRestockAlerts,
            request.BarMandatoryBlindAudit,
            request.EnforceCreditLimitHold
        );
    }
}

// ─── UPDATE FINANCE & TAX SETTINGS (STEP-UP PIN REQUIRED) ─────────────────────

public record UpdateFinanceSettingsCommand(
    Guid ActorUserId,
    string AdminPin,
    decimal DefaultVatPercent,
    int DefaultPaymentTermsDays,
    string BaseCurrency,
    bool TraEfdEnabled,
    string InvoiceFooterNote
) : IRequest<FinanceSettingsDto>;

public class UpdateFinanceSettingsCommandHandler : IRequestHandler<UpdateFinanceSettingsCommand, FinanceSettingsDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;

    public UpdateFinanceSettingsCommandHandler(IMagiqueDbContext dbContext, IPinHasher pinHasher, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<FinanceSettingsDto> Handle(UpdateFinanceSettingsCommand request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        if (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Permissions.SettingsFinanceManage))
            throw new UnauthorizedAccessException("You do not have permission to modify finance & tax settings.");

        await SettingsUpsertHelper.VerifyStepUpPinAsync(_dbContext, _pinHasher, _auditService, actor, request.AdminPin, "SETTINGS_FINANCE_UPDATE", cancellationToken);

        decimal vat = Math.Clamp(request.DefaultVatPercent, 0m, 50m);
        int terms = Math.Clamp(request.DefaultPaymentTermsDays, 0, 180);
        string currency = string.IsNullOrWhiteSpace(request.BaseCurrency) ? "TZS" : request.BaseCurrency.Trim().ToUpperInvariant();

        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Finance", "finance.default_vat_percent", vat.ToString(CultureInfo.InvariantCulture), "Decimal", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Finance", "finance.default_payment_terms_days", terms.ToString(CultureInfo.InvariantCulture), "Int", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Finance", "finance.base_currency", currency, "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Finance", "finance.tra_efd_enabled", request.TraEfdEnabled.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Finance", "finance.invoice_footer_note", request.InvoiceFooterNote.Trim(), "String", false, actor.Id, cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "SETTINGS_FINANCE_UPDATED",
            category: "FINANCE",
            resource: "SystemSetting",
            resourceId: "Finance",
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            businessUnitName: "Magique Group Holding",
            isSuccess: true,
            metadataJson: $"{{\"VatPercent\":{vat.ToString(CultureInfo.InvariantCulture)},\"TermsDays\":{terms},\"Currency\":\"{currency}\",\"EfdEnabled\":{request.TraEfdEnabled.ToString().ToLowerInvariant()}}}",
            cancellationToken: cancellationToken);

        var seqs = await _dbContext.IdentityCodeSequences.AsNoTracking().OrderBy(s => s.Prefix).ToListAsync(cancellationToken);
        var seqDtos = seqs.Select(s => new SequencePreviewDto(s.Prefix, s.CurrentValue, $"{s.Prefix}-{(s.CurrentValue + 1).ToString().PadLeft(s.MinPadding, '0')}")).ToList();

        return new FinanceSettingsDto(vat, terms, currency, request.TraEfdEnabled, request.InvoiceFooterNote.Trim(), seqDtos);
    }
}

// ─── UPDATE NOTIFICATION CHANNELS & SEND TEST ALERT ───────────────────────────

public record UpdateNotificationSettingsCommand(
    Guid ActorUserId,
    bool SseEnabled,
    bool EmailEnabled,
    bool WebhookEnabled,
    string? WebhookUrl,
    string SmtpHost,
    string SmtpFrom
) : IRequest<NotificationSettingsDto>;

public class UpdateNotificationSettingsCommandHandler : IRequestHandler<UpdateNotificationSettingsCommand, NotificationSettingsDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateNotificationSettingsCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<NotificationSettingsDto> Handle(UpdateNotificationSettingsCommand request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        if (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Permissions.SettingsNotificationsManage))
            throw new UnauthorizedAccessException("You do not have permission to configure notification channels.");

        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Notifications", "notifications.sse_enabled", request.SseEnabled.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Notifications", "notifications.email_enabled", request.EmailEnabled.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Notifications", "notifications.webhook_enabled", request.WebhookEnabled.ToString().ToLowerInvariant(), "Bool", false, actor.Id, cancellationToken);
        if (request.WebhookUrl != null)
        {
            await SettingsUpsertHelper.UpsertAsync(_dbContext, "Notifications", "notifications.webhook_url", request.WebhookUrl.Trim(), "String", true, actor.Id, cancellationToken);
        }
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Notifications", "notifications.smtp_host", request.SmtpHost.Trim(), "String", false, actor.Id, cancellationToken);
        await SettingsUpsertHelper.UpsertAsync(_dbContext, "Notifications", "notifications.smtp_from", request.SmtpFrom.Trim(), "String", false, actor.Id, cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "SETTINGS_NOTIFICATIONS_UPDATED",
            category: "SETTINGS",
            resource: "SystemSetting",
            resourceId: "Notifications",
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            isSuccess: true,
            cancellationToken: cancellationToken);

        var webhookRow = await _dbContext.SystemSettings.AsNoTracking()
            .FirstOrDefaultAsync(s => s.BusinessUnitId == null && s.Key == "notifications.webhook_url", cancellationToken);

        return new NotificationSettingsDto(
            request.SseEnabled,
            request.EmailEnabled,
            request.WebhookEnabled,
            !string.IsNullOrWhiteSpace(webhookRow?.Value),
            request.SmtpHost.Trim(),
            request.SmtpFrom.Trim()
        );
    }
}

public record SendTestNotificationCommand(Guid ActorUserId) : IRequest<bool>;

public class SendTestNotificationCommandHandler : IRequestHandler<SendTestNotificationCommand, bool>
{
    private readonly INotificationService? _notificationService;

    public SendTestNotificationCommandHandler(INotificationService? notificationService = null)
    {
        _notificationService = notificationService;
    }

    public async Task<bool> Handle(SendTestNotificationCommand request, CancellationToken cancellationToken)
    {
        if (_notificationService == null) return false;
        await _notificationService.NotifyUserAsync(
            recipientUserId: request.ActorUserId,
            businessUnitId: null,
            type: "SYSTEM_TEST_ALERT",
            severity: NotificationSeverity.Info,
            title: "Test Notification Verified",
            message: $"Real-time PostgreSQL & SSE delivery pipeline is operational ({DateTime.UtcNow:HH:mm:ss} UTC).",
            targetModule: AppModule.Settings,
            cancellationToken: cancellationToken);
        return true;
    }
}

// ─── HARDWARE REGISTRY CRUD (COMPANY-SCOPED RBAC) ─────────────────────────────

public record GetHardwareDevicesQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<HardwareDeviceDto>>;

public class GetHardwareDevicesQueryHandler : IRequestHandler<GetHardwareDevicesQuery, List<HardwareDeviceDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetHardwareDevicesQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<HardwareDeviceDto>> Handle(GetHardwareDevicesQuery request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        bool isGlobal = actor.Scope == UserScope.Global || actor.Role == UserRole.ManagingDirector || actor.Role == UserRole.SystemAdministrator;

        var query = _dbContext.HardwareDevices.AsNoTracking().Where(d => !d.IsDeleted);
        if (!isGlobal)
        {
            if (!actor.BusinessUnitId.HasValue) return new List<HardwareDeviceDto>();
            query = query.Where(d => d.BusinessUnitId == actor.BusinessUnitId.Value);
        }
        else if (request.BusinessUnitId.HasValue)
        {
            query = query.Where(d => d.BusinessUnitId == request.BusinessUnitId.Value);
        }

        var devices = await query.OrderBy(d => d.DeviceCode).ToListAsync(cancellationToken);
        var buNames = await _dbContext.BusinessUnits.AsNoTracking().ToDictionaryAsync(b => b.Id, b => b.Name, cancellationToken);
        var locNames = await _dbContext.Locations.AsNoTracking().ToDictionaryAsync(l => l.Id, l => l.Name, cancellationToken);

        return devices.Select(d => new HardwareDeviceDto(
            d.Id,
            d.BusinessUnitId,
            buNames.TryGetValue(d.BusinessUnitId, out var bn) ? bn : "Unknown Subsidiary",
            d.LocationId,
            d.LocationId.HasValue && locNames.TryGetValue(d.LocationId.Value, out var ln) ? ln : null,
            d.DeviceCode,
            d.Name,
            d.DeviceType.ToString(),
            d.ConnectionType.ToString(),
            d.ConnectionTarget,
            d.Port,
            d.PaperWidthMm,
            d.LabelHeightMm,
            d.Protocol.ToString(),
            d.AutoCut,
            d.OpenCashDrawerOnCash,
            d.IsDefaultForLocation,
            d.IsActive,
            d.LastTestedAt,
            d.LastTestStatus,
            d.Notes
        )).ToList();
    }
}

public record UpsertHardwareDeviceCommand(
    Guid? Id,
    Guid ActorUserId,
    Guid BusinessUnitId,
    Guid? LocationId,
    string Name,
    HardwareDeviceType DeviceType,
    HardwareConnectionType ConnectionType,
    string ConnectionTarget,
    int? Port,
    int? PaperWidthMm,
    int? LabelHeightMm,
    HardwareProtocol Protocol,
    bool AutoCut,
    bool OpenCashDrawerOnCash,
    bool IsDefaultForLocation,
    bool IsActive,
    string? Notes
) : IRequest<HardwareDeviceDto>;

public class UpsertHardwareDeviceCommandHandler : IRequestHandler<UpsertHardwareDeviceCommand, HardwareDeviceDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpsertHardwareDeviceCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<HardwareDeviceDto> Handle(UpsertHardwareDeviceCommand request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        if (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Permissions.HardwareRegistryManage))
            throw new UnauthorizedAccessException("You do not have permission to manage the hardware registry.");

        bool isGlobal = actor.Scope == UserScope.Global || actor.Role == UserRole.ManagingDirector || actor.Role == UserRole.SystemAdministrator;
        if (!isGlobal && actor.BusinessUnitId != request.BusinessUnitId)
        {
            await _auditService.LogAsync(
                action: "CROSS_BUSINESS_BLOCKED",
                category: "SECURITY_VIOLATION",
                resource: "HardwareDevice",
                resourceId: request.BusinessUnitId.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: actor.BusinessUnitId,
                isSuccess: false,
                failureReason: "Attempted to register or edit hardware in another subsidiary.",
                cancellationToken: cancellationToken);
            throw new UnauthorizedAccessException("You can only manage hardware devices within your assigned company.");
        }

        if (string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Device name is required.");
        if (string.IsNullOrWhiteSpace(request.ConnectionTarget))
            throw new ArgumentException("Connection target (printer name, IP address, COM port, or USB HID) is required.");

        var bu = await _dbContext.BusinessUnits.AsNoTracking()
            .FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken)
            ?? throw new KeyNotFoundException("Business Unit not found.");

        HardwareDevice device;
        if (request.Id.HasValue)
        {
            device = await _dbContext.HardwareDevices
                .FirstOrDefaultAsync(d => d.Id == request.Id.Value && !d.IsDeleted, cancellationToken)
                ?? throw new KeyNotFoundException("Hardware device not found.");

            if (!isGlobal && device.BusinessUnitId != actor.BusinessUnitId)
                throw new UnauthorizedAccessException("Cross-company hardware modification denied.");
        }
        else
        {
            var seq = await _dbContext.IdentityCodeSequences.FirstOrDefaultAsync(s => s.Prefix == "DEV", cancellationToken);
            int nextVal;
            if (seq == null)
            {
                nextVal = Math.Max(1000, await _dbContext.HardwareDevices.CountAsync(cancellationToken) + 1000) + 1;
                seq = new IdentityCodeSequence { Prefix = "DEV", CurrentValue = nextVal, MinPadding = 4, UpdatedAt = DateTime.UtcNow };
                await _dbContext.IdentityCodeSequences.AddAsync(seq, cancellationToken);
            }
            else
            {
                seq.CurrentValue += 1;
                seq.UpdatedAt = DateTime.UtcNow;
                nextVal = seq.CurrentValue;
            }

            device = new HardwareDevice
            {
                DeviceCode = $"DEV-{nextVal:D4}",
                CreatedByUserId = actor.Id
            };
            await _dbContext.HardwareDevices.AddAsync(device, cancellationToken);
        }

        device.BusinessUnitId = request.BusinessUnitId;
        device.LocationId = request.LocationId;
        device.Name = request.Name.Trim();
        device.DeviceType = request.DeviceType;
        device.ConnectionType = request.ConnectionType;
        device.ConnectionTarget = request.ConnectionTarget.Trim();
        device.Port = request.Port;
        device.PaperWidthMm = request.PaperWidthMm;
        device.LabelHeightMm = request.LabelHeightMm;
        device.Protocol = request.Protocol;
        device.AutoCut = request.AutoCut;
        device.OpenCashDrawerOnCash = request.OpenCashDrawerOnCash;
        device.IsDefaultForLocation = request.IsDefaultForLocation;
        device.IsActive = request.IsActive;
        device.Notes = request.Notes?.Trim();
        device.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: request.Id.HasValue ? "HARDWARE_DEVICE_UPDATED" : "HARDWARE_DEVICE_REGISTERED",
            category: "SETTINGS",
            resource: "HardwareDevice",
            resourceId: device.DeviceCode,
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            businessUnitId: bu.Id,
            businessUnitName: bu.Name,
            isSuccess: true,
            metadataJson: $"{{\"Name\":\"{device.Name}\",\"Type\":\"{device.DeviceType}\",\"Target\":\"{device.ConnectionTarget}\"}}",
            cancellationToken: cancellationToken);

        string? locName = null;
        if (device.LocationId.HasValue)
        {
            locName = (await _dbContext.Locations.AsNoTracking().FirstOrDefaultAsync(l => l.Id == device.LocationId.Value, cancellationToken))?.Name;
        }

        return new HardwareDeviceDto(
            device.Id, device.BusinessUnitId, bu.Name, device.LocationId, locName,
            device.DeviceCode, device.Name, device.DeviceType.ToString(), device.ConnectionType.ToString(),
            device.ConnectionTarget, device.Port, device.PaperWidthMm, device.LabelHeightMm,
            device.Protocol.ToString(), device.AutoCut, device.OpenCashDrawerOnCash,
            device.IsDefaultForLocation, device.IsActive, device.LastTestedAt, device.LastTestStatus, device.Notes
        );
    }
}

public record DeleteHardwareDeviceCommand(Guid DeviceId, Guid ActorUserId, string? AdminPin = null) : IRequest<bool>;

public class DeleteHardwareDeviceCommandHandler : IRequestHandler<DeleteHardwareDeviceCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public DeleteHardwareDeviceCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(DeleteHardwareDeviceCommand request, CancellationToken cancellationToken)
    {
        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken)
            ?? throw new UnauthorizedAccessException("User not found.");

        if (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Permissions.HardwareRegistryManage))
            throw new UnauthorizedAccessException("Insufficient permission to delete hardware devices.");

        var device = await _dbContext.HardwareDevices.FirstOrDefaultAsync(d => d.Id == request.DeviceId && !d.IsDeleted, cancellationToken)
            ?? throw new KeyNotFoundException("Hardware device not found.");

        bool isGlobal = actor.Scope == UserScope.Global || actor.Role == UserRole.ManagingDirector || actor.Role == UserRole.SystemAdministrator;
        if (!isGlobal && device.BusinessUnitId != actor.BusinessUnitId)
            throw new UnauthorizedAccessException("Cannot delete hardware belonging to another subsidiary.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.AdminPin,
                actionName: "DELETE_HARDWARE_DEVICE",
                category: "SETTINGS",
                resource: "HardwareDevice",
                resourceId: device.DeviceCode,
                notes: $"Removed device {device.Name} ({device.DeviceCode})",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["DeviceName"] = device.Name,
                    ["DeviceCode"] = device.DeviceCode,
                    ["ConnectionTarget"] = device.ConnectionTarget
                },
                cancellationToken: cancellationToken);
        }

        device.IsDeleted = true;
        device.IsActive = false;
        device.DeletedAt = DateTime.UtcNow;
        device.UpdatedAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "HARDWARE_DEVICE_REMOVED",
            category: "SETTINGS",
            resource: "HardwareDevice",
            resourceId: device.DeviceCode,
            actorUserId: actor.Id,
            actorEmployeeCode: actor.EmployeeCode,
            actorName: actor.FullName,
            businessUnitId: device.BusinessUnitId,
            isSuccess: true,
            cancellationToken: cancellationToken);

        return true;
    }
}

public record RecordHardwareTestResultCommand(Guid DeviceId, Guid ActorUserId, bool IsSuccess, string StatusMessage) : IRequest<bool>;

public class RecordHardwareTestResultCommandHandler : IRequestHandler<RecordHardwareTestResultCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public RecordHardwareTestResultCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(RecordHardwareTestResultCommand request, CancellationToken cancellationToken)
    {
        var device = await _dbContext.HardwareDevices.FirstOrDefaultAsync(d => d.Id == request.DeviceId && !d.IsDeleted, cancellationToken);
        if (device == null) return false;

        device.LastTestedAt = DateTime.UtcNow;
        device.LastTestStatus = $"{(request.IsSuccess ? "OK" : "FAIL")}: {request.StatusMessage}".Trim();
        device.UpdatedAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// ─── SYSTEM HEALTH DIAGNOSTICS ────────────────────────────────────────────────

public record GetSystemHealthQuery() : IRequest<SystemHealthDto>;

public class GetSystemHealthQueryHandler : IRequestHandler<GetSystemHealthQuery, SystemHealthDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetSystemHealthQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<SystemHealthDto> Handle(GetSystemHealthQuery request, CancellationToken cancellationToken)
    {
        var sw = Stopwatch.StartNew();
        int buCount = await _dbContext.BusinessUnits.CountAsync(b => b.IsActive && !b.IsDeleted, cancellationToken);
        int userCount = await _dbContext.Users.CountAsync(u => u.AccountStatus == AccountStatus.Active, cancellationToken);
        int hwCount = await _dbContext.HardwareDevices.CountAsync(d => d.IsActive && !d.IsDeleted, cancellationToken);
        sw.Stop();

        return new SystemHealthDto(
            Status: "Healthy",
            DatabaseStatus: "Connected (PostgreSQL)",
            DatabaseLatencyMs: sw.ElapsedMilliseconds,
            BusinessUnitsCount: buCount,
            ActiveUsersCount: userCount,
            HardwareDevicesCount: hwCount,
            ServerUtcTime: DateTime.UtcNow,
            SchemaArchitecture: "6 Enterprise Schemas (iam, org, assets, hospitality, finance, audit)"
        );
    }
}

// ─── BUSINESS UNIT EDIT & LOCATIONS MANAGEMENT ────────────────────────────────

public record UpdateBusinessUnitCommand(
    Guid Id,
    Guid ActorUserId,
    string Name,
    string BusinessType,
    string OfficeLocation,
    string? TaxIdentificationNumber,
    string? VrnNumber,
    string Currency,
    bool IsActive,
    string? Category = null,
    List<string>? EnabledModules = null
) : IRequest<bool>;

public class UpdateBusinessUnitCommandHandler : IRequestHandler<UpdateBusinessUnitCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateBusinessUnitCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<bool> Handle(UpdateBusinessUnitCommand request, CancellationToken cancellationToken)
    {
        var bu = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.Id && !b.IsDeleted, cancellationToken)
            ?? throw new KeyNotFoundException("Business Unit not found.");

        bu.UpdateDetails(request.Name, request.OfficeLocation, request.BusinessType);
        bu.TaxIdentificationNumber = request.TaxIdentificationNumber?.Trim();
        bu.VrnNumber = request.VrnNumber?.Trim();
        bu.Currency = string.IsNullOrWhiteSpace(request.Currency) ? "TZS" : request.Currency.Trim().ToUpperInvariant();
        bu.IsActive = request.IsActive;
        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            bu.Category = request.Category.Trim();
        }
        if (request.EnabledModules != null)
        {
            var parsedMods = request.EnabledModules
                .Select(m => Enum.TryParse<AppModule>(m, true, out var parsed) ? (AppModule?)parsed : null)
                .Where(m => m.HasValue)
                .Select(m => m!.Value);
            bu.SetEnabledModules(parsedMods);
        }
        bu.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "BUSINESS_UNIT_UPDATED",
            category: "SETTINGS",
            resource: "BusinessUnit",
            resourceId: bu.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: bu.Id,
            businessUnitName: bu.Name,
            isSuccess: true,
            cancellationToken: cancellationToken);

        return true;
    }
}

public record GetLocationsByCompanyQuery(Guid BusinessUnitId) : IRequest<List<LocationDto>>;

public class GetLocationsByCompanyQueryHandler : IRequestHandler<GetLocationsByCompanyQuery, List<LocationDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetLocationsByCompanyQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<LocationDto>> Handle(GetLocationsByCompanyQuery request, CancellationToken cancellationToken)
    {
        return await _dbContext.Locations
            .AsNoTracking()
            .Where(l => l.BusinessUnitId == request.BusinessUnitId && !l.IsDeleted)
            .OrderByDescending(l => l.IsPrimary)
            .ThenBy(l => l.Name)
            .Select(l => new LocationDto(l.Id, l.BusinessUnitId, l.Code, l.Name, l.LocationType.ToString(), l.Address, l.IsPrimary, l.IsActive))
            .ToListAsync(cancellationToken);
    }
}

public record CreateLocationCommand(
    Guid BusinessUnitId,
    string Code,
    string Name,
    LocationType LocationType,
    string Address,
    bool IsPrimary
) : IRequest<LocationDto>;

public class CreateLocationCommandHandler : IRequestHandler<CreateLocationCommand, LocationDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public CreateLocationCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<LocationDto> Handle(CreateLocationCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Code) || string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Location code and name are required.");

        var cleanCode = request.Code.Trim().ToUpperInvariant();
        bool exists = await _dbContext.Locations.AnyAsync(l => l.BusinessUnitId == request.BusinessUnitId && l.Code.ToUpper() == cleanCode, cancellationToken);
        if (exists)
            throw new InvalidOperationException($"Location code '{cleanCode}' already exists in this company.");

        var loc = new Location
        {
            BusinessUnitId = request.BusinessUnitId,
            Code = cleanCode,
            Name = request.Name.Trim(),
            LocationType = request.LocationType,
            Address = request.Address.Trim(),
            IsPrimary = request.IsPrimary,
            IsActive = true
        };

        await _dbContext.Locations.AddAsync(loc, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return new LocationDto(loc.Id, loc.BusinessUnitId, loc.Code, loc.Name, loc.LocationType.ToString(), loc.Address, loc.IsPrimary, loc.IsActive);
    }
}

// ─── INTERNAL HELPERS ─────────────────────────────────────────────────────────

internal static class SettingsUpsertHelper
{
    public static async Task UpsertAsync(
        IMagiqueDbContext db,
        string category,
        string key,
        string value,
        string dataType,
        bool isSensitive,
        Guid actorUserId,
        CancellationToken cancellationToken)
    {
        var row = await db.SystemSettings
            .FirstOrDefaultAsync(s => s.BusinessUnitId == null && s.Key == key, cancellationToken);
        if (row == null)
        {
            await db.SystemSettings.AddAsync(new SystemSetting
            {
                Category = category,
                Key = key,
                Value = value,
                DataType = dataType,
                IsSensitive = isSensitive,
                UpdatedByUserId = actorUserId,
                UpdatedAt = DateTime.UtcNow
            }, cancellationToken);
        }
        else
        {
            row.Value = value;
            row.UpdatedByUserId = actorUserId;
            row.UpdatedAt = DateTime.UtcNow;
        }
    }

    public static async Task VerifyStepUpPinAsync(
        IMagiqueDbContext db,
        IPinHasher pinHasher,
        ISecurityAuditService auditService,
        EmployeeUser actor,
        string? adminPin,
        string actionName,
        CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(adminPin) || adminPin.Trim().Length != 4)
            throw new UnauthorizedAccessException("4-digit Admin Security PIN is required to authorize this change.");

        bool valid = !string.IsNullOrEmpty(actor.PinHash) &&
                     !string.IsNullOrEmpty(actor.PinSalt) &&
                     pinHasher.VerifyPin(adminPin.Trim(), actor.PinSalt, actor.PinHash);

        if (!valid)
        {
            actor.RecordFailedPinAttempt();
            await db.SaveChangesAsync(cancellationToken);
            await auditService.LogAsync(
                action: $"{actionName}_PIN_FAILED",
                category: "SECURITY_VIOLATION",
                resource: "SystemSetting",
                resourceId: actor.EmployeeCode,
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                isSuccess: false,
                failureReason: "Invalid step-up PIN during sensitive settings update.",
                cancellationToken: cancellationToken);
            throw new UnauthorizedAccessException("Invalid Admin Security PIN.");
        }

        actor.RecordSuccessfulPinVerification();
    }
}
