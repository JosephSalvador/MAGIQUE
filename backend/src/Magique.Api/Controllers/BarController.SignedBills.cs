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
        if (!CashierManager(await Staff(unit))) return Forbid();
        if (!User.IsInRole(nameof(UserRole.BarCashier)) && !User.IsInRole(nameof(UserRole.BarOperationsManager)) && !User.IsInRole(nameof(UserRole.BarSupervisor)) &&
            !User.IsInRole(nameof(UserRole.ManagingDirector)) && !User.IsInRole(nameof(UserRole.ExecutiveOwner)) &&
            !User.IsInRole(nameof(UserRole.GroupBarManager))) return Forbid();
        if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 500) return BadRequest();
        await ConfirmAsync(unit, input.Pin, "BAR_SIGN_BILL", input.OrderId, UserRole.BarCashier, UserRole.BarOperationsManager,
            UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner, UserRole.GroupBarManager);
        var order = await _db.BarOrders.SingleOrDefaultAsync(o => o.Id == input.OrderId && o.BusinessUnitId == unit, ct);
        var staff = await _db.Users.SingleOrDefaultAsync(u => u.Id == input.StaffId && u.AccountStatus == AccountStatus.Active && !u.IsLocked, ct);
        if (order == null || order.Status != BarOrderStatus.Open || order.PaymentStatus == BarPaymentStatus.Paid ||
            staff == null || (staff.Scope != UserScope.Global && !staff.GetAllBusinessUnitIds().Contains(unit))) return Conflict();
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
    public IActionResult ReleaseSignedBill() =>
        StatusCode(StatusCodes.Status410Gone, new { error = "A signed bill remains outstanding until paid." });
}
