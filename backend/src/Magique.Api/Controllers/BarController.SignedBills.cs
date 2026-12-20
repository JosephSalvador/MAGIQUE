using System.Text.Json;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    public record SignedBillRequest(Guid OrderId, Guid StaffId, string Reason, string Pin);
    public record SignedBillEntry(Guid StaffId, Guid SignedBy, string Reason, DateTime SignedAt,
        bool Released = false, Guid? ReleasedBy = null, DateTime? ReleasedAt = null);

    [HttpPost("controls/{unit:guid}/signed-bill")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> SignBill(Guid unit, SignedBillRequest input, CancellationToken ct)
    {
        await Staff(unit);
        if (!User.IsInRole(nameof(UserRole.BarOperationsManager)) && !User.IsInRole(nameof(UserRole.BarSupervisor)) &&
            !User.IsInRole(nameof(UserRole.ManagingDirector)) && !User.IsInRole(nameof(UserRole.ExecutiveOwner)) &&
            !User.IsInRole(nameof(UserRole.GroupBarManager))) return Forbid();
        if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 500) return BadRequest();
        await ConfirmAsync(unit, input.Pin, "BAR_SIGN_BILL", input.OrderId, UserRole.BarOperationsManager,
            UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner, UserRole.GroupBarManager);
        var order = await _db.BarOrders.SingleOrDefaultAsync(o => o.Id == input.OrderId && o.BusinessUnitId == unit, ct);
        var staff = await _db.Users.SingleOrDefaultAsync(u => u.Id == input.StaffId && u.AccountStatus == AccountStatus.Active, ct);
        if (order == null || order.Status != BarOrderStatus.Open || order.PaymentStatus == BarPaymentStatus.Paid ||
            staff == null || !staff.GetAllBusinessUnitIds().Contains(unit)) return Conflict();
        var key = "signed-bill-" + input.OrderId;
        var row = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == key, ct);
        if (row != null) return Conflict(new { error = "Bill already has a signed record." });
        var entry = new SignedBillEntry(staff.Id, GetCurrentUserId(), input.Reason.Trim(), DateTime.UtcNow);
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarSignedBill", Key = key,
            Value = JsonSerializer.Serialize(entry) });
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }

    [HttpPost("controls/{unit:guid}/release-signed-bill")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ReleaseSignedBill(Guid unit, SignedBillRequest input, CancellationToken ct)
    {
        await Staff(unit);
        if (!User.IsInRole(nameof(UserRole.BarOperationsManager)) && !User.IsInRole(nameof(UserRole.BarSupervisor)) &&
            !User.IsInRole(nameof(UserRole.ManagingDirector)) && !User.IsInRole(nameof(UserRole.ExecutiveOwner)) &&
            !User.IsInRole(nameof(UserRole.GroupBarManager))) return Forbid();
        if (string.IsNullOrWhiteSpace(input.Reason)) return BadRequest();
        await ConfirmAsync(unit, input.Pin, "BAR_RELEASE_SIGNED_BILL", input.OrderId, UserRole.BarOperationsManager,
            UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner, UserRole.GroupBarManager);
        var row = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit &&
            s.Key == "signed-bill-" + input.OrderId, ct);
        if (row == null) return NotFound();
        var entry = JsonSerializer.Deserialize<SignedBillEntry>(row.Value);
        if (entry == null || entry.Released) return Conflict();
        // Retain the original signature and the reason for release in the audit log.
        row.Value = JsonSerializer.Serialize(entry with { Released = true, ReleasedBy = GetCurrentUserId(),
            ReleasedAt = DateTime.UtcNow, Reason = entry.Reason + " | Release: " + input.Reason.Trim().Substring(0, Math.Min(500, input.Reason.Trim().Length)) });
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }
}
