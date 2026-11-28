using System.Security.Claims;
using Magique.Application.Features.Settings;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/settings")]
[Authorize]
public class SettingsController : ControllerBase
{
    private readonly IMediator _mediator;

    public SettingsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    /// <summary>
    /// Returns permission-scoped enterprise settings and actor capability flags.
    /// Sensitive sections (Policies, Finance, Notifications) are omitted for roles without permission.
    /// </summary>
    [HttpGet]
    [HasPermission(Permissions.SettingsRead)]
    [ProducesResponseType(typeof(EnterpriseSettingsDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetSettings()
    {
        try
        {
            var result = await _mediator.Send(new GetEnterpriseSettingsQuery(GetCurrentUserId()));
            return Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Forbid(ex.Message);
        }
    }

    [HttpPut("organization")]
    [HasPermission(Permissions.SettingsOrgManage)]
    [ProducesResponseType(typeof(OrganizationProfileDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdateOrganization([FromBody] UpdateOrganizationSettingsRequest request)
    {
        try
        {
            var result = await _mediator.Send(new UpdateOrganizationSettingsCommand(
                GetCurrentUserId(),
                request.HoldingName,
                request.HqAddress,
                request.TinNumber,
                request.VrnNumber,
                request.ContactEmail,
                request.ContactPhone,
                request.DefaultCurrency
            ));
            return Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [HttpPut("policies")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    [ProducesResponseType(typeof(PolicySettingsDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdatePolicies([FromBody] UpdatePolicySettingsRequest request)
    {
        try
        {
            var result = await _mediator.Send(new UpdatePolicySettingsCommand(
                GetCurrentUserId(),
                request.AdminPin,
                request.RequireDualPinCheckout,
                request.ForceFirstLoginPinRotation,
                request.MaxLoginAttempts,
                request.MaxPinAttempts,
                request.BarAutoRestockAlerts,
                request.BarMandatoryBlindAudit,
                request.EnforceCreditLimitHold
            ));
            return Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    [HttpPut("finance")]
    [HasPermission(Permissions.SettingsFinanceManage)]
    [ProducesResponseType(typeof(FinanceSettingsDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdateFinance([FromBody] UpdateFinanceSettingsRequest request)
    {
        try
        {
            var result = await _mediator.Send(new UpdateFinanceSettingsCommand(
                GetCurrentUserId(),
                request.AdminPin,
                request.DefaultVatPercent,
                request.DefaultPaymentTermsDays,
                request.BaseCurrency,
                request.TraEfdEnabled,
                request.InvoiceFooterNote
            ));
            return Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    [HttpPut("notifications")]
    [HasPermission(Permissions.SettingsNotificationsManage)]
    [ProducesResponseType(typeof(NotificationSettingsDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdateNotifications([FromBody] UpdateNotificationSettingsRequest request)
    {
        try
        {
            var result = await _mediator.Send(new UpdateNotificationSettingsCommand(
                GetCurrentUserId(),
                request.SseEnabled,
                request.EmailEnabled,
                request.WebhookEnabled,
                request.WebhookUrl,
                request.SmtpHost,
                request.SmtpFrom
            ));
            return Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
        }
    }

    [HttpPost("notifications/test")]
    [HasPermission(Permissions.SettingsNotificationsManage)]
    public async Task<IActionResult> SendTestNotification()
    {
        var sent = await _mediator.Send(new SendTestNotificationCommand(GetCurrentUserId()));
        return Ok(new { sent, message = sent ? "Test notification dispatched." : "Notification pipeline not active." });
    }

    // ─── HARDWARE REGISTRY ────────────────────────────────────────────────────

    [HttpGet("hardware")]
    [HasPermission(Permissions.SettingsRead)]
    [ProducesResponseType(typeof(List<HardwareDeviceDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetHardwareDevices([FromQuery] Guid? businessUnitId = null)
    {
        var devices = await _mediator.Send(new GetHardwareDevicesQuery(GetCurrentUserId(), businessUnitId));
        return Ok(devices);
    }

    [HttpPost("hardware")]
    [HasPermission(Permissions.HardwareRegistryManage)]
    [ProducesResponseType(typeof(HardwareDeviceDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateHardwareDevice([FromBody] UpsertHardwareDeviceRequest request)
    {
        return await UpsertHardwareInternal(null, request, isCreate: true);
    }

    [HttpPut("hardware/{id:guid}")]
    [HasPermission(Permissions.HardwareRegistryManage)]
    [ProducesResponseType(typeof(HardwareDeviceDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdateHardwareDevice(Guid id, [FromBody] UpsertHardwareDeviceRequest request)
    {
        return await UpsertHardwareInternal(id, request, isCreate: false);
    }

    private async Task<IActionResult> UpsertHardwareInternal(Guid? id, UpsertHardwareDeviceRequest request, bool isCreate)
    {
        if (!Enum.TryParse<HardwareDeviceType>(request.DeviceType, true, out var deviceType))
            return BadRequest(new { message = $"Invalid deviceType '{request.DeviceType}'." });
        if (!Enum.TryParse<HardwareConnectionType>(request.ConnectionType, true, out var connectionType))
            return BadRequest(new { message = $"Invalid connectionType '{request.ConnectionType}'." });
        if (!Enum.TryParse<HardwareProtocol>(request.Protocol, true, out var protocol))
            return BadRequest(new { message = $"Invalid protocol '{request.Protocol}'." });

        try
        {
            var result = await _mediator.Send(new UpsertHardwareDeviceCommand(
                id,
                GetCurrentUserId(),
                request.BusinessUnitId,
                request.LocationId,
                request.Name,
                deviceType,
                connectionType,
                request.ConnectionTarget,
                request.Port,
                request.PaperWidthMm,
                request.LabelHeightMm,
                protocol,
                request.AutoCut,
                request.OpenCashDrawerOnCash,
                request.IsDefaultForLocation,
                request.IsActive,
                request.Notes
            ));
            return isCreate ? CreatedAtAction(nameof(GetHardwareDevices), null, result) : Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [HttpDelete("hardware/{id:guid}")]
    [HasPermission(Permissions.HardwareRegistryManage)]
    public async Task<IActionResult> DeleteHardwareDevice(Guid id, [FromQuery] string? pin = null, [FromBody] DeleteHardwareRequest? body = null)
    {
        try
        {
            var effectivePin = pin ?? body?.Pin;
            await _mediator.Send(new DeleteHardwareDeviceCommand(id, GetCurrentUserId(), effectivePin));
            return Ok(new { deleted = true });
        }
        catch (UnauthorizedAccessException ex)
        {
            return StatusCode(StatusCodes.Status401Unauthorized, new { message = ex.Message });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [HttpPost("hardware/{id:guid}/test-result")]
    [HasPermission(Permissions.HardwareBindLocal)]
    public async Task<IActionResult> RecordHardwareTestResult(Guid id, [FromBody] HardwareTestResultRequest request)
    {
        var updated = await _mediator.Send(new RecordHardwareTestResultCommand(
            id,
            GetCurrentUserId(),
            request.IsSuccess,
            request.StatusMessage ?? (request.IsSuccess ? "Test print succeeded" : "Test failed")
        ));
        return updated ? Ok(new { recorded = true }) : NotFound(new { message = "Hardware device not found." });
    }

    // ─── SYSTEM HEALTH ────────────────────────────────────────────────────────

    [HttpGet("health")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    [ProducesResponseType(typeof(SystemHealthDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetSystemHealth()
    {
        var health = await _mediator.Send(new GetSystemHealthQuery());
        return Ok(health);
    }
}

public record UpdateOrganizationSettingsRequest(
    string HoldingName,
    string HqAddress,
    string TinNumber,
    string VrnNumber,
    string ContactEmail,
    string ContactPhone,
    string DefaultCurrency
);

public record UpdatePolicySettingsRequest(
    string AdminPin,
    bool RequireDualPinCheckout,
    bool ForceFirstLoginPinRotation,
    int MaxLoginAttempts,
    int MaxPinAttempts,
    bool BarAutoRestockAlerts,
    bool BarMandatoryBlindAudit,
    bool EnforceCreditLimitHold
);

public record UpdateFinanceSettingsRequest(
    string AdminPin,
    decimal DefaultVatPercent,
    int DefaultPaymentTermsDays,
    string BaseCurrency,
    bool TraEfdEnabled,
    string InvoiceFooterNote
);

public record UpdateNotificationSettingsRequest(
    bool SseEnabled,
    bool EmailEnabled,
    bool WebhookEnabled,
    string? WebhookUrl,
    string SmtpHost,
    string SmtpFrom
);

public record UpsertHardwareDeviceRequest(
    Guid BusinessUnitId,
    Guid? LocationId,
    string Name,
    string DeviceType,
    string ConnectionType,
    string ConnectionTarget,
    int? Port,
    int? PaperWidthMm,
    int? LabelHeightMm,
    string Protocol,
    bool AutoCut = true,
    bool OpenCashDrawerOnCash = false,
    bool IsDefaultForLocation = false,
    bool IsActive = true,
    string? Notes = null
);

public record HardwareTestResultRequest(
    bool IsSuccess,
    string? StatusMessage
);

public record DeleteHardwareRequest(
    string? Pin = null
);
