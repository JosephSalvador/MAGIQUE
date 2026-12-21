using System.Security.Claims;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/bar")]
[Authorize]
public partial class BarController : ControllerBase
{
    private readonly IMediator _mediator;

    private readonly IMagiqueDbContext _db;
    private readonly IStepUpPinVerifier _pins;

    public BarController(IMediator mediator, IMagiqueDbContext db, IStepUpPinVerifier pins)
    {
        _mediator = mediator;
        _db = db;
        _pins = pins;
    }

    private async Task ConfirmAsync(Guid unit, string? pin, string action, Guid resource, params UserRole[] roles)
    {
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId());
        if (actor.AccountStatus != AccountStatus.Active || actor.IsLocked ||
            !actor.GetAllAssignedRoles().Any(roles.Contains) ||
            (actor.Scope != UserScope.Global && !actor.GetAllBusinessUnitIds().Contains(unit)))
            throw new UnauthorizedAccessException("You cannot perform this action at this venue.");
        if (string.IsNullOrWhiteSpace(pin))
            throw new InvalidOperationException("Enter your personal PIN.");
        await _pins.VerifyAndAuditAsync(actor.Id, pin, action, "BAR", "Bar", resource.ToString(),
            cancellationToken: HttpContext.RequestAborted);
    }

    private bool CanReviewStock() => new[] { UserRole.MainStoreManager, UserRole.BarOperationsManager,
        UserRole.BarSupervisor, UserRole.InventoryAuditor, UserRole.ExecutiveOwner, UserRole.ManagingDirector,
        UserRole.DirectorOfOperations, UserRole.GroupBarManager, UserRole.SystemAdministrator }
        .Any(r => User.IsInRole(r.ToString()));

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    [HttpGet("products")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(List<BarProductDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetProducts([FromQuery] Guid? businessUnitId, [FromQuery] string? category)
    {
        var products = await _mediator.Send(new GetBarProductsQuery(await ScopeAsync(businessUnitId), category));
        return Ok(products);
    }

    [HttpPost("products")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarProductDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateProduct([FromBody] CreateBarProductRequest request)
    {
        var product = await _mediator.Send(new CreateBarProductCommand(
            request.BusinessUnitId,
            request.Code,
            request.Name,
            request.Category,
            request.UnitType,
            request.VolumeMl,
            request.PriceTzs,
            request.InitialMainStoreUnits,
            request.InitialFrontBarUnits,
            request.MinReorderPoint,
            GetCurrentUserId(),
            request.DefaultStationId,
            request.TrackingMode,
            request.UnitsPerCrate,
            request.TotsPerBottle,
            request.AllowWholeBottleSale,
            request.AllowTotSale,
            request.RequiresEmptyBottleReturn,
            request.CostPriceTzs,
            request.TotSellingPriceTzs,
            request.ImageUrl,
            request.AllergenTags,
            request.IsPopularQuickPick
        ));
        return CreatedAtAction(nameof(GetProducts), new { businessUnitId = product.BusinessUnitId }, product);
    }

    [HttpGet("products/hidden")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> GetHiddenProducts([FromQuery] Guid? businessUnitId, CancellationToken ct)
    {
        var buId = await ScopeAsync(businessUnitId, allowGroup: true);
        var hidden = await _db.BarProducts.AsNoTracking()
            .Where(p => !p.IsActive && !p.IsDeleted && (!buId.HasValue || p.BusinessUnitId == buId.Value))
            .OrderByDescending(p => p.UpdatedAt)
            .Select(p => new
            {
                p.Id,
                p.Name,
                p.Category,
                sellingPriceTzs = p.PriceTzs,
                p.CostPriceTzs,
                p.UpdatedAt
            })
            .ToListAsync(ct);
        return Ok(hidden);
    }

    [HttpPatch("products/{id:guid}/pos-visibility")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SetProductPosVisibility(Guid id, [FromBody] SetBarProductPosVisibilityRequest request, CancellationToken ct)
    {
        var product = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == id && !p.IsDeleted, ct);
        if (product == null) return NotFound(new { message = "Bar product not found." });

        await ScopeAsync(product.BusinessUnitId);
        product.IsActive = request.IsActive;
        product.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);

        return Ok(new { id = product.Id, name = product.Name, isActive = product.IsActive });
    }

    /// <summary>
    /// Atomically claims a short-lived (90s) concurrency lease on a table when a waiter clicks it,
    /// preventing multiple waiters from opening the same table simultaneously.
    /// </summary>
    [HttpPost("tables/{id:guid}/claim")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> ClaimTable(Guid id, CancellationToken ct)
    {
        var userId = GetCurrentUserId();
        var table = await _db.VenueTables.AsNoTracking().SingleOrDefaultAsync(t => t.Id == id && t.IsActive, ct);
        if (table == null) return NotFound(new { message = "Meza haijapatikana. / Table not found." });

        await ScopeAsync(table.BusinessUnitId);

        // Reject if another waiter already owns an open unpaid tab on this table
        var existingOtherOrder = await _db.BarOrders.AsNoTracking()
            .Where(o => o.VenueTableId == id && o.Status == BarOrderStatus.Open &&
                        o.PaymentStatus != BarPaymentStatus.Paid && o.WaiterUserId != userId)
            .Select(o => new { o.WaiterName })
            .FirstOrDefaultAsync(ct);
        if (existingOtherOrder != null)
        {
            var holder = string.IsNullOrWhiteSpace(existingOtherOrder.WaiterName) ? "mhudumu mwingine" : existingOtherOrder.WaiterName;
            return Conflict(new
            {
                message = $"Meza {table.Label} tayari inahudumiwa na {holder}. / Table {table.Label} is already served by {holder}.",
                lockedByName = holder
            });
        }

        var actor = await _db.Users.AsNoTracking().Where(u => u.Id == userId).Select(u => u.FullName).FirstOrDefaultAsync(ct);
        var waiterName = string.IsNullOrWhiteSpace(actor) ? "Staff" : actor;
        var nowUtc = DateTime.UtcNow;
        var untilUtc = nowUtc.AddSeconds(90);

        // Atomic row-level conditional UPDATE: strictly one concurrent caller wins
        var affected = await _db.VenueTables
            .Where(t => t.Id == id && t.IsActive &&
                        (t.LockedByUserId == null || t.LockedByUserId == userId || t.LockedUntilUtc == null || t.LockedUntilUtc <= nowUtc))
            .ExecuteUpdateAsync(s => s
                .SetProperty(t => t.LockedByUserId, userId)
                .SetProperty(t => t.LockedByName, waiterName)
                .SetProperty(t => t.LockedUntilUtc, untilUtc), ct);

        if (affected == 0)
        {
            var current = await _db.VenueTables.AsNoTracking()
                .Where(t => t.Id == id)
                .Select(t => new { t.Label, t.LockedByName })
                .FirstOrDefaultAsync(ct);
            var holder = string.IsNullOrWhiteSpace(current?.LockedByName) ? "mhudumu mwingine" : current!.LockedByName;
            return Conflict(new
            {
                message = $"Meza {table.Label} imeshikwa na {holder}. / Table {table.Label} is currently held by {holder}.",
                lockedByName = holder
            });
        }

        return Ok(new
        {
            claimed = true,
            tableId = id,
            label = table.Label,
            lockedByUserId = userId,
            lockedByName = waiterName,
            lockedUntilUtc = untilUtc
        });
    }

    /// <summary>
    /// Releases the caller's concurrency lease on a table when backing out without submitting an order.
    /// </summary>
    [HttpDelete("tables/{id:guid}/claim")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> ReleaseTableClaim(Guid id, CancellationToken ct)
    {
        var userId = GetCurrentUserId();
        await _db.VenueTables
            .Where(t => t.Id == id && t.LockedByUserId == userId)
            .ExecuteUpdateAsync(s => s
                .SetProperty(t => t.LockedByUserId, (Guid?)null)
                .SetProperty(t => t.LockedByName, (string?)null)
                .SetProperty(t => t.LockedUntilUtc, (DateTime?)null), ct);
        return Ok(new { released = true, tableId = id });
    }

    [HttpPost("stations")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarStationDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateStation([FromBody] CreateBarStationRequest request)
    {
        var station = await _mediator.Send(new CreateBarStationCommand(
            request.BusinessUnitId,
            request.Code,
            request.Name,
            request.StationType,
            request.DefaultPaymentMode,
            request.IsIndependentSettlement,
            request.OperatorOrVendorName,
            request.TracksStock,
            GetCurrentUserId()
        ));
        return StatusCode(StatusCodes.Status201Created, station);
    }

    [HttpPost("zones")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(VenueZoneDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateZone([FromBody] CreateVenueZoneRequest request)
    {
        var zone = await _mediator.Send(new CreateVenueZoneCommand(
            request.BusinessUnitId,
            request.Code,
            request.Name,
            request.PaymentMode,
            request.MaxTabLimitTzs,
            request.TableCount,
            request.TablePrefix,
            GetCurrentUserId(),
            request.ZoneMode,
            request.AllowGuestSelfOrder
        ));
        return StatusCode(StatusCodes.Status201Created, zone);
    }

    [HttpPatch("zones/{id:guid}/default-station")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SetZoneDefaultStation(Guid id, [FromBody] SetZoneDefaultStationRequest request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.SingleOrDefaultAsync(z => z.Id == id && z.IsActive, ct);
        if (zone == null) return NotFound(new { message = "Venue zone not found." });

        await ScopeAsync(zone.BusinessUnitId);

        if (request.DefaultBarStationId.HasValue)
        {
            var validStation = await _db.BarStations.AsNoTracking()
                .AnyAsync(s => s.Id == request.DefaultBarStationId.Value && s.BusinessUnitId == zone.BusinessUnitId && s.IsActive, ct);
            if (!validStation)
                return BadRequest(new { message = "Selected counter does not belong to this venue." });
        }

        zone.DefaultBarStationId = request.DefaultBarStationId;
        await _db.SaveChangesAsync(ct);

        return Ok(new { id = zone.Id, name = zone.Name, defaultBarStationId = zone.DefaultBarStationId });
    }

    [HttpPatch("zones/{id:guid}")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(VenueZoneDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdateZone(Guid id, [FromBody] UpdateVenueZoneRequest request)
    {
        var zone = await _mediator.Send(new UpdateVenueZoneCommand(id, request.AllowGuestSelfOrder));
        return Ok(zone);
    }

    [HttpPost("tables")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(VenueTableDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> AddSingleTable([FromBody] AddSingleVenueTableRequest request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.AsNoTracking().SingleOrDefaultAsync(z => z.Id == request.VenueZoneId && z.IsActive, ct);
        if (zone == null) return NotFound(new { message = "Venue zone not found." });
        await ScopeAsync(zone.BusinessUnitId);
        var table = await _mediator.Send(new AddSingleVenueTableCommand(
            request.VenueZoneId, request.Label, request.Capacity, GetCurrentUserId()), ct);
        return StatusCode(StatusCodes.Status201Created, table);
    }

    [HttpPost("tables/batch")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(List<VenueTableDto>), StatusCodes.Status201Created)]
    public async Task<IActionResult> AddTablesBatch([FromBody] AddBatchVenueTablesRequest request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.AsNoTracking().SingleOrDefaultAsync(z => z.Id == request.VenueZoneId && z.IsActive, ct);
        if (zone == null) return NotFound(new { message = "Venue zone not found." });
        await ScopeAsync(zone.BusinessUnitId);
        var tables = await _mediator.Send(new AddBatchVenueTablesCommand(
            request.VenueZoneId, request.Count, request.Prefix, request.Capacity, GetCurrentUserId()), ct);
        return StatusCode(StatusCodes.Status201Created, tables);
    }

    [HttpPost("tables/reduce")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(ReduceVenueTablesResult), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReduceTables([FromBody] ReduceVenueTablesRequest request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.AsNoTracking().SingleOrDefaultAsync(z => z.Id == request.VenueZoneId && z.IsActive, ct);
        if (zone == null) return NotFound(new { message = "Venue zone not found." });
        await ScopeAsync(zone.BusinessUnitId);
        var result = await _mediator.Send(new ReduceVenueTablesCommand(
            request.VenueZoneId, request.RemoveCount, request.TableIds, GetCurrentUserId()), ct);
        return Ok(result);
    }

    [HttpPatch("tables/{id:guid}")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(VenueTableDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpdateTable(Guid id, [FromBody] UpdateVenueTableRequest request, CancellationToken ct)
    {
        var existing = await _db.VenueTables.AsNoTracking().SingleOrDefaultAsync(t => t.Id == id, ct);
        if (existing == null) return NotFound(new { message = "Table not found." });
        await ScopeAsync(existing.BusinessUnitId);
        var table = await _mediator.Send(new UpdateVenueTableCommand(id, request.Label, request.Capacity, request.IsActive), ct);
        return Ok(table);
    }

    [HttpPost("tables/{id:guid}/clear-status")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(VenueTableDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ClearTableStatus(Guid id, [FromBody] ClearTableStatusRequest request)
    {
        var table = await _mediator.Send(new UpdateTableFloorStateCommand(id, request.Action));
        return Ok(table);
    }

    [HttpPost("tables/{id:guid}/ping")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(VenueTableDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> RaiseTablePing(Guid id, [FromBody] RaiseTablePingRequest request)
    {
        var table = await _mediator.Send(new RaiseTableServicePingCommand(id, request.PingType));
        return Ok(table);
    }

    [HttpPost("products/{id:guid}/receive")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarProductDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReceiveStock(Guid id, [FromBody] ReceiveBarStockRequest request)
    {
        var product = await _db.BarProducts.AsNoTracking().SingleOrDefaultAsync(p => p.Id == id);
        if (product == null) return NotFound();
        await RequireDuty(product.BusinessUnitId);
        await ConfirmAsync(product.BusinessUnitId, request.Pin, "BAR_STOCK_RECEIVE", id,
            UserRole.MainStoreManager, UserRole.BarOperationsManager,
            UserRole.GroupBarManager, UserRole.DirectorOfOperations,
            UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        var updated = await _mediator.Send(new ReceiveBarStockCommand(id, request.Units, request.GrnReference, GetCurrentUserId(), request.Pin));
        return Ok(updated);
    }

    [HttpPost("products/{id:guid}/transfer")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarProductDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> TransferToFrontBar(Guid id, [FromBody] TransferBarStockRequest request)
    {
        var product = await _db.BarProducts.AsNoTracking().SingleOrDefaultAsync(p => p.Id == id);
        if (product == null) return NotFound();
        await RequireDuty(product.BusinessUnitId);
        await ConfirmAsync(product.BusinessUnitId, request.Pin, "BAR_STOCK_TRANSFER", id,
            UserRole.MainStoreManager, UserRole.BarOperationsManager,
            UserRole.GroupBarManager, UserRole.DirectorOfOperations,
            UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        var updated = await _mediator.Send(new TransferToFrontBarCommand(id, request.Units, GetCurrentUserId(), request.Pin));
        return Ok(updated);
    }

    [HttpGet("recipes")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(List<DrinkRecipeDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetRecipes([FromQuery] Guid? businessUnitId)
    {
        var recipes = await _mediator.Send(new GetDrinkRecipesQuery(await ScopeAsync(businessUnitId)));
        return Ok(recipes);
    }

    [HttpPost("dispense")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(DispenseResultDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> DispenseRecipe([FromBody] DispenseRecipeRequest request)
    {
        return Conflict(new { error = "Use a station ticket to dispense a recipe." });
    }

    [HttpPost("blind-audit")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BlindAuditVarianceDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> SubmitBlindAudit([FromBody] BlindAuditRequest request)
    {
        var result = await _mediator.Send(new SubmitBlindShiftAuditCommand(request.BarProductId, request.PhysicalCountUnits, GetCurrentUserId(), request.Pin));
        return Ok(result);
    }

    // ─── MULTI-COUNTER HOSPITALITY OS ENDPOINTS ──────────────────────────────

    [HttpGet("workspace")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(BarWorkspaceSnapshotDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetWorkspace([FromQuery] Guid? businessUnitId)
    {
        var snapshot = await _mediator.Send(new GetBarWorkspaceQuery(await ScopeAsync(businessUnitId)));
        return Ok(CanReviewStock() ? snapshot : snapshot with { RecentShifts = new() });
    }

    [HttpPost("grn")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarGrnDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> SubmitGrn([FromBody] SubmitBarGrnRequest request)
    {
        var product = await _db.BarProducts.AsNoTracking().SingleOrDefaultAsync(p => p.Id == request.BarProductId);
        if (product == null) return NotFound();
        await ScopeAsync(product.BusinessUnitId);
        if (request.UnitCostTzs < 0 || request.UnitCostTzs > 999999999)
            return BadRequest(new { message = "Invalid purchase price per unit." });
        var grn = await _mediator.Send(new SubmitBarGrnCommand(
            request.BarProductId, request.SupplierName, request.SupplierInvoiceRef,
            request.CratesReceived, request.LooseUnitsReceived, request.UnitCostTzs,
            request.Notes, GetCurrentUserId(),
            request.InvoiceAttachmentName, request.InvoiceAttachmentDataUrl));
        if (User.IsInRole(nameof(UserRole.MainStoreManager)))
            grn = await _mediator.Send(new ApproveBarGrnCommand(grn.Id, true, request.Pin, GetCurrentUserId(), request.UnitCostTzs > 0 ? request.UnitCostTzs : null));
        return StatusCode(StatusCodes.Status201Created, grn);
    }

    [HttpPost("grn/batch")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SubmitGrnBatch([FromBody] SubmitBarGrnRequest[] lines, CancellationToken ct)
    {
        if (lines.Length is < 1 or > 500 || lines.Select(x => x.BarProductId).Distinct().Count() != lines.Length)
            return BadRequest();
        await using var transaction = await ((DbContext)_db).Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable, ct);
        foreach (var line in lines)
        {
            var result = await SubmitGrn(line);
            if (result is not ObjectResult { StatusCode: StatusCodes.Status201Created }) return result;
        }
        await transaction.CommitAsync(ct);
        return Ok(new { success = true });
    }

    [HttpPost("grn/{id:guid}/review")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarGrnDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReviewGrn(Guid id, [FromBody] ReviewBarGrnRequest request)
    {
        var receipt = await _db.BarGrnReceipts.AsNoTracking().SingleOrDefaultAsync(g => g.Id == id);
        if (receipt == null) return NotFound();
        await ScopeAsync(receipt.BusinessUnitId);
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId());
        var roles = actor.GetAllAssignedRoles();
        if (!roles.Any(r => r is UserRole.BarOperationsManager or UserRole.GroupBarManager
            or UserRole.ManagingDirector or UserRole.DirectorOfOperations or UserRole.ExecutiveOwner) ||
            receipt.SubmittedByUserId == actor.Id)
            throw new UnauthorizedAccessException("A separate authorized manager must review this delivery.");
        var grn = await _mediator.Send(new ApproveBarGrnCommand(id, request.Approve, request.Pin,
            actor.Id, request.UnitCostTzs));
        return Ok(grn);
    }

    [HttpPost("restock-requests")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(BarRestockDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateRestockRequest([FromBody] CreateBarRestockRequest request)
    {
        var transfer = await _mediator.Send(new CreateBarRestockCommand(
            request.BarStationId, request.BarProductId, request.RequestedUnits, request.Notes, GetCurrentUserId()));
        return StatusCode(StatusCodes.Status201Created, transfer);
    }

    [HttpPost("restock-requests/{id:guid}/fulfill")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarRestockDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> FulfillRestock(Guid id, [FromBody] FulfillBarRestockRequest request)
    {
        var transfer = await _mediator.Send(new FulfillBarRestockCommand(
            id, request.IssuedUnits, request.EmptyBottlesReturned, request.Pin, GetCurrentUserId(), request.ReceiverPin,
            request.AllocationDeviceId, request.AllocationUnits));
        return Ok(transfer);
    }

    [HttpPost("restock-requests/{id:guid}/receive")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(BarRestockDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ConfirmRestockReceipt(Guid id, [FromBody] ConfirmBarRestockReceiptRequest request)
    {
        var transfer = await _mediator.Send(new ConfirmBarRestockReceiptCommand(
            id, request.Pin, GetCurrentUserId(), request.Notes));
        return Ok(transfer);
    }

    [HttpPost("zones/{id:guid}/number/{number:int}")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> OpenNumber(Guid id, int number, CancellationToken ct)
    {
        if (number is < 1 or > 999999999) return BadRequest();
        var zone = await _db.VenueZones.AsNoTracking().SingleOrDefaultAsync(z => z.Id == id && z.IsActive, ct);
        if (zone == null || zone.ZoneMode == VenueZoneMode.TableFree) return NotFound();
        var actor = await Staff(zone.BusinessUnitId);
        if (!actor.GetAllAssignedRoles().Any(r => r is UserRole.WaiterFloorStaff or UserRole.FrontBarBartender))
            return Forbid();
        await RequireDuty(zone.BusinessUnitId);

        var suffix = $"-{number:00}";
        var tables = _db.VenueTables.Where(t => t.BusinessUnitId == zone.BusinessUnitId);
        var matches = await tables.Where(t => t.VenueZoneId == id &&
            (t.Label.EndsWith(suffix) || t.Label == number.ToString())).Take(2).ToListAsync(ct);
        if (matches.Count > 1 || matches.Any(t => !t.IsActive))
            return Conflict(new { error = "Chagua meza kwenye orodha." });
        var table = matches.SingleOrDefault();
        if (table == null)
        {
            var label = zone.Code[..Math.Min(zone.Code.Length, 40 - suffix.Length)] + suffix;
            if (await tables.AnyAsync(t => t.Label == label, ct))
                return Conflict(new { error = "Namba inatumika." });
            table = new Magique.Domain.Entities.VenueTable
            {
                BusinessUnitId = zone.BusinessUnitId, VenueZoneId = id,
                Label = label, Capacity = 4, IsActive = true
            };
            await _db.VenueTables.AddAsync(table, ct);
            try { await _db.SaveChangesAsync(ct); }
            catch (DbUpdateException) { return Conflict(new { error = "Sasisha orodha." }); }
        }
        if (await _db.BarOrders.AnyAsync(o => o.VenueTableId == table.Id &&
            o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid, ct))
            return Conflict(new { error = "Meza ina bili. Sasisha orodha." });
        return Ok(new { table.Id, table.VenueZoneId, table.Label, table.Capacity });
    }

    [HttpPost("orders")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateOrder([FromBody] CreateBarOrderRequest request)
    {
        if (request.BusinessUnitId is not Guid unit) return BadRequest(new { error = "Select a venue." });
        var actor = await Staff(unit);
        if (!actor.GetAllAssignedRoles().Any(r => r is UserRole.WaiterFloorStaff or UserRole.FrontBarBartender))
            return StatusCode(403, new { message = "Oda zinahitaji mhudumu au mhudumu wa baa. / Sign in as waiter or bartender." });
        await RequireDuty(unit);
        // Serialize competing first orders for one table across API instances.
        var db = _db as DbContext;
        await using var tx = request.VenueTableId.HasValue && db?.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL"
            ? await db.Database.BeginTransactionAsync() : null;
        if (tx != null)
        {
            var key = BitConverter.ToInt64(request.VenueTableId!.Value.ToByteArray(), 0);
            await db!.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})");
        }
        var order = await _mediator.Send(new CreateBarOrderCommand(
            request.BusinessUnitId, request.VenueTableId, request.TableOrTabLabel,
            request.PaymentModeOverride, request.Items, GetCurrentUserId(),
            request.ActiveOrderId, request.BarGuestProfileId));
        if (tx != null) await tx.CommitAsync();
        return StatusCode(StatusCodes.Status201Created, order);
    }

    [HttpPost("orders/{id:guid}/append")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> AppendToOrder(Guid id, [FromBody] AppendBarOrderRequest request)
    {
        var bill = await _db.BarOrders.AsNoTracking().SingleOrDefaultAsync(o => o.Id == id);
        if (bill == null || bill.WaiterUserId != GetCurrentUserId()) return Forbid();
        await Staff(bill.BusinessUnitId);
        await RequireDuty(bill.BusinessUnitId);
        var order = await _mediator.Send(new CreateBarOrderCommand(
            null, null, null, null, request.Items, GetCurrentUserId(),
            ActiveOrderId: id, BarGuestProfileId: request.BarGuestProfileId));
        return Ok(order);
    }

    [HttpPost("orders/{id:guid}/move-table")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> MoveOrderTable(Guid id, [FromBody] MoveBarOrderTableRequest request)
    {
        var order = await _mediator.Send(new MoveBarOrderTableCommand(
            id, request.TargetVenueTableId, request.TargetTabLabel, GetCurrentUserId()));
        return Ok(order);
    }

    [HttpPost("orders/quick-sale")]
    [HasPermission(Permissions.BarOrderCreate)]
    public IActionResult QuickCounterSale([FromBody] QuickCounterSaleRequest request) =>
        Conflict(new { error = "Send the order to the cashier. Drinks must be issued separately." });

    [HttpPost("orders/{id:guid}/payments")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> RecordOrderPayment(Guid id, [FromBody] RecordBarOrderPaymentRequest request)
    {
        var database = (DbContext)_db;
        await using var paymentTransaction = await database.Database.BeginTransactionAsync();
        if (database.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
            await database.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_orders WHERE \"Id\" = {id} FOR UPDATE");
        var bill = await _db.BarOrders.AsNoTracking().SingleOrDefaultAsync(o => o.Id == id);
        if (bill == null) return NotFound();
        await RequireDuty(bill.BusinessUnitId);
        if (string.IsNullOrWhiteSpace(request.PaymentMethod)) return BadRequest();
        await ConfirmAsync(bill.BusinessUnitId, request.Pin, "BAR_PAYMENT_CONFIRM", id,
            UserRole.BarCashier, UserRole.BarOperationsManager, UserRole.BarSupervisor,
            UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        if (!string.IsNullOrWhiteSpace(request.ClientRequestId))
        {
            var alreadyPaid = await _db.BarOrderPayments.AsNoTracking()
                .AnyAsync(p => p.BarOrderId == id && p.ClientRequestId == request.ClientRequestId && !p.IsReversed);
            if (alreadyPaid)
            {
                return Conflict(new { error = "Duplicate payment request already processed." });
            }
        }
        var order = await _mediator.Send(new RecordBarOrderPaymentCommand(
            id, request.AmountTzs, request.PaymentMethod, request.ReferenceCode, GetCurrentUserId(),
            request.ClientRequestId));
        await paymentTransaction.CommitAsync();
        return Ok(order);
    }

    [HttpPost("orders/{orderId:guid}/items/{itemId:guid}/void")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> VoidOrderItem(Guid orderId, Guid itemId, [FromBody] VoidBarOrderItemRequest request)
    {
        var bill = await _db.BarOrders.AsNoTracking().SingleOrDefaultAsync(o => o.Id == orderId);
        if (bill == null) return NotFound();
        var approver = await Staff(bill.BusinessUnitId);
        if (bill.WaiterUserId == approver.Id || !approver.GetAllAssignedRoles().Any(r =>
            r is UserRole.BarCashier or UserRole.BarSupervisor or UserRole.BarOperationsManager or UserRole.ManagingDirector or UserRole.ExecutiveOwner)) return Forbid();
        await RequireDuty(bill.BusinessUnitId);
        var order = await _mediator.Send(new VoidBarOrderItemCommand(
            orderId, itemId, request.Reason, request.ManagerPin, GetCurrentUserId()));
        return Ok(order);
    }

    [HttpPost("orders/{orderId:guid}/items/{itemId:guid}/replace")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReplaceOrderItem(
        Guid orderId, Guid itemId, [FromBody] ReplaceBarOrderItemRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Reason) || request.Replacement == null)
            return BadRequest(new { error = "Choose a replacement and provide a short reason." });

        var bill = await _db.BarOrders.AsNoTracking().SingleOrDefaultAsync(o => o.Id == orderId, ct);
        if (bill == null) return NotFound();
        if (bill.Status is not (BarOrderStatus.Open or BarOrderStatus.Completed) || bill.PaymentStatus == BarPaymentStatus.Paid)
            return Conflict(new { error = "A settled or voided order needs a manager adjustment. This order was not changed." });

        var approver = await Staff(bill.BusinessUnitId);
        if (bill.WaiterUserId == approver.Id || !approver.GetAllAssignedRoles().Any(r => r is UserRole.BarCashier or UserRole.BarSupervisor or UserRole.BarOperationsManager or UserRole.ManagingDirector or UserRole.ExecutiveOwner))
            return Forbid();
        await RequireDuty(bill.BusinessUnitId);

        var db = _db as DbContext;
        if (db?.Database.ProviderName != "Npgsql.EntityFrameworkCore.PostgreSQL")
            return StatusCode(StatusCodes.Status503ServiceUnavailable, new { error = "Safe order amendment is unavailable." });
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        await db.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_orders WHERE \"Id\" = {orderId} FOR UPDATE");

        var orderToAmend = await _db.BarOrders.FirstAsync(o => o.Id == orderId, ct);
        orderToAmend.Status = BarOrderStatus.Open;
        await db.SaveChangesAsync(ct);

        await _mediator.Send(new VoidBarOrderItemCommand(
            orderId, itemId, request.Reason, request.ManagerPin, GetCurrentUserId(), PreserveOrderOpen: true), ct);
        var order = await _mediator.Send(new CreateBarOrderCommand(
            bill.BusinessUnitId, bill.VenueTableId, bill.TableOrTabLabel, null,
            new List<CreateBarOrderItemInput> { request.Replacement }, GetCurrentUserId(),
            ActiveOrderId: orderId, ManagerAmendment: true), ct);

        var oldItem = await _db.BarOrderItems.FirstAsync(i => i.Id == itemId, ct);
        var replacement = order.Items.LastOrDefault(i => !i.IsVoided);
        if (replacement == null) throw new InvalidOperationException("Replacement item was not created.");
        oldItem.ReplacedByItemId = replacement.Id;
        oldItem.AmendmentReason = request.Reason.Trim();
        await db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(order);
    }

    [HttpPost("tickets/{id:guid}/issue")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(BarStationTicketDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> IssueStationTicket(Guid id, [FromBody] BarPinRequest request)
    {
        var entry = await _db.BarStationTickets.AsNoTracking().SingleOrDefaultAsync(t => t.Id == id);
        if (entry == null) return NotFound();
        await RequireDuty(entry.BusinessUnitId, entry.BarStationId);
        var stationType = await _db.BarStations.Where(s => s.Id == entry.BarStationId).Select(s => s.StationType).SingleAsync();
        var dispatcher = await Staff(entry.BusinessUnitId);
        var requiredRole = stationType is BarStationType.Kitchen or BarStationType.Chipsi ? UserRole.KitchenChef : UserRole.FrontBarBartender;
        if (!dispatcher.GetAllAssignedRoles().Contains(requiredRole)) return Forbid();
        await ConfirmAsync(entry.BusinessUnitId, request.Pin, "BAR_TICKET_ISSUE", id,
            UserRole.FrontBarBartender, UserRole.KitchenChef);
        var db = _db as DbContext;
        await using var tx = db?.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL"
            ? await db.Database.BeginTransactionAsync() : null;
        if (tx != null)
            await db!.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_orders WHERE \"Id\" = {entry.BarOrderId} FOR UPDATE");
        var ticket = await _mediator.Send(new IssueStationTicketCommand(id, GetCurrentUserId()));
        if (tx != null) await tx.CommitAsync();
        return Ok(ticket);
    }

    [HttpPost("breakages")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(BarBreakageDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> ReportBreakage([FromBody] ReportBarBreakageRequest request)
    {
        var station = await _db.BarStations.AsNoTracking().SingleOrDefaultAsync(s => s.Id == request.BarStationId);
        if (station == null) return NotFound();
        var actor = await Staff(station.BusinessUnitId);
        if (!actor.GetAllAssignedRoles().Any(r => r is UserRole.FrontBarBartender or UserRole.KitchenChef
            or UserRole.MainStoreManager or UserRole.BarOperationsManager or UserRole.BarSupervisor
            or UserRole.GroupBarManager or UserRole.ManagingDirector or UserRole.ExecutiveOwner))
            return Forbid();
        var rec = await _mediator.Send(new ReportBarBreakageCommand(
            request.BarStationId, request.BarProductId, request.Quantity, request.Reason, request.PhotoUrl, GetCurrentUserId()));
        return StatusCode(StatusCodes.Status201Created, rec);
    }

    [HttpPost("breakages/{id:guid}/review")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BarBreakageDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReviewBreakage(Guid id, [FromBody] ReviewBarBreakageRequest request)
    {
        var rec = await _mediator.Send(new ApproveBarBreakageCommand(id, request.Approve, request.Pin, GetCurrentUserId()));
        return Ok(rec);
    }

    [HttpGet("stations/{stationId:guid}/blind-sheet")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(List<BlindShiftSheetItemDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetBlindShiftSheet(Guid stationId)
    {
        var sheet = await _mediator.Send(new GetBlindShiftSheetQuery(stationId));
        return Ok(sheet);
    }

    [HttpPost("shifts/open")]
    [HasPermission(Permissions.BarShiftOperate)]
    [ProducesResponseType(typeof(BarShiftSummaryDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> OpenShift([FromBody] OpenShiftRequest request)
    {
        var database = (DbContext)_db;
        await using var transaction = await database.Database.BeginTransactionAsync();
        if (database.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
            await database.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_stations WHERE \"Id\" = {request.BarStationId} FOR UPDATE");
        var result = await _mediator.Send(new OpenBarShiftCommand(
            request.BarStationId, request.OpeningCashFloatTzs, request.Lines, request.Notes, request.Pin, GetCurrentUserId()));
        await transaction.CommitAsync();
        return CanReviewStock() ? Ok(result) : Ok(new { success = true, submitted = true });
    }

    [HttpPost("shifts/handover")]
    [HasPermission(Permissions.BarShiftOperate)]
    [ProducesResponseType(typeof(BarShiftSummaryDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> CompleteShiftHandover([FromBody] CompleteShiftHandoverRequest request)
    {
        var database = (DbContext)_db;
        await using var transaction = await database.Database.BeginTransactionAsync();
        if (database.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
            await database.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_stations WHERE \"Id\" = {request.BarStationId} FOR UPDATE");
        var result = await _mediator.Send(new CompleteBlindShiftHandoverCommand(
            request.BarStationId, request.Lines, request.IncomingStaffName, request.Pin, request.Notes, GetCurrentUserId()));
        await transaction.CommitAsync();
        return CanReviewStock() ? Ok(result) : Ok(new { success = true, submitted = true });
    }

    [HttpGet("reports")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BarReportsDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetReports([FromQuery] Guid? businessUnitId, [FromQuery] DateTime? fromUtc, [FromQuery] DateTime? toUtc)
    {
        var report = await _mediator.Send(new GetBarReportsQuery(await ScopeAsync(businessUnitId, true), fromUtc, toUtc));
        return Ok(report);
    }

    // ─── STANDALONE BAR GUEST CRM, FEEDBACK & OFFERS (ZERO INVOICE COUPLING) ──

    [HttpGet("guest-config")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(BarVenueGuestConfigDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetGuestConfig([FromQuery] Guid businessUnitId)
    {
        var cfg = await _mediator.Send(new GetBarVenueGuestConfigQuery(businessUnitId));
        return Ok(cfg);
    }

    [HttpPut("guest-config")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarVenueGuestConfigDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpsertGuestConfig([FromBody] UpsertBarVenueGuestConfigRequest request)
    {
        var cfg = await _mediator.Send(new UpsertBarVenueGuestConfigCommand(
            request.BusinessUnitId, request.VenueDisplayName, request.WifiSsid, request.WifiPassword,
            request.LipaNambaCode, request.LipaNambaName, request.GoogleReviewUrl,
            request.LoyaltyTargetStamps, request.LoyaltyRewardTitle, request.AllowGuestOrdering));
        return Ok(cfg);
    }

    [HttpGet("guests")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(List<BarGuestProfileDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetGuests(
        [FromQuery] Guid businessUnitId,
        [FromQuery] string? search = null,
        [FromQuery] int? birthdayMonth = null,
        [FromQuery] int? inactiveDays = null,
        [FromQuery] string? favoriteCategory = null,
        [FromQuery] bool optInOnly = false)
    {
        var guests = await _mediator.Send(new GetBarGuestsQuery(
            businessUnitId, search, birthdayMonth, inactiveDays, favoriteCategory, optInOnly));
        return Ok(guests);
    }

    [HttpPost("guests")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarGuestProfileDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> UpsertGuest([FromBody] UpsertBarGuestRequest request)
    {
        var guest = await _mediator.Send(new UpsertBarGuestCommand(
            request.BusinessUnitId, request.FullName, request.PhoneNumber, request.Email,
            request.BirthdayMonth, request.BirthdayDay, request.MarketingOptIn,
            request.Notes, request.AttachToOrderId));
        return Ok(guest);
    }

    [HttpPost("feedback/{id:guid}/acknowledge")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarGuestFeedbackDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> AcknowledgeFeedback(Guid id)
    {
        var fb = await _mediator.Send(new AcknowledgeBarGuestFeedbackCommand(id));
        return Ok(fb);
    }

    [HttpGet("vouchers")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(List<BarOfferVoucherDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetVouchers([FromQuery] Guid businessUnitId)
    {
        var list = await _mediator.Send(new GetBarOfferVouchersQuery(businessUnitId));
        return Ok(list);
    }

    [HttpPost("vouchers")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarOfferVoucherDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateVoucher([FromBody] CreateBarOfferVoucherRequest request)
    {
        var voucher = await _mediator.Send(new CreateBarOfferVoucherCommand(
            request.BusinessUnitId, request.BarGuestProfileId, request.VoucherCode,
            request.Title, request.DiscountType, request.DiscountValue, request.ValidDays));
        return StatusCode(StatusCodes.Status201Created, voucher);
    }

    [HttpPost("orders/{orderId:guid}/redeem-voucher")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> RedeemVoucher(Guid orderId, [FromBody] RedeemBarVoucherRequest request)
    {
        var order = await _mediator.Send(new RedeemBarOfferVoucherCommand(orderId, request.VoucherCode));
        return Ok(order);
    }
}

public record SetBarProductPosVisibilityRequest(bool IsActive);

public record CreateBarProductRequest(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string Category,
    string UnitType,
    int VolumeMl,
    decimal PriceTzs,
    int InitialMainStoreUnits = 0,
    int InitialFrontBarUnits = 0,
    int MinReorderPoint = 12,
    Guid? DefaultStationId = null,
    string? TrackingMode = null,
    int UnitsPerCrate = 24,
    int TotsPerBottle = 25,
    bool AllowWholeBottleSale = true,
    bool AllowTotSale = false,
    bool RequiresEmptyBottleReturn = true,
    decimal CostPriceTzs = 0m,
    decimal TotSellingPriceTzs = 0m,
    string? ImageUrl = null,
    string? AllergenTags = null,
    bool IsPopularQuickPick = false
);

public record CreateBarStationRequest(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string StationType = "LocalBeerAndSoda",
    string DefaultPaymentMode = "OpenTab",
    bool IsIndependentSettlement = false,
    string? OperatorOrVendorName = null,
    bool TracksStock = true
);

public record CreateVenueZoneRequest(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string PaymentMode = "OpenTab",
    decimal? MaxTabLimitTzs = null,
    int TableCount = 4,
    string? TablePrefix = null,
    string ZoneMode = "TableTracked",
    bool AllowGuestSelfOrder = false
);

public record AddSingleVenueTableRequest(Guid VenueZoneId, string? Label = null, int Capacity = 4);
public record AddBatchVenueTablesRequest(Guid VenueZoneId, int Count = 1, string? Prefix = null, int Capacity = 4);
public record ReduceVenueTablesRequest(Guid VenueZoneId, int? RemoveCount = null, List<Guid>? TableIds = null);
public record UpdateVenueZoneRequest(bool? AllowGuestSelfOrder = null);
public record UpdateVenueTableRequest(string? Label = null, int? Capacity = null, bool? IsActive = null);
public record ClearTableStatusRequest(string Action = "MarkClean");
public record RaiseTablePingRequest(string PingType = "CallWaiter");

public record ReceiveBarStockRequest(int Units, string? GrnReference = null, string? Pin = null);
public record TransferBarStockRequest(int Units, string? Pin = null);
public record DispenseRecipeRequest(Guid DrinkRecipeId, int Quantity = 1);
public record BlindAuditRequest(Guid BarProductId, int PhysicalCountUnits, string? Pin = null);

public record SubmitBarGrnRequest(
    Guid BarProductId,
    string SupplierName,
    string? SupplierInvoiceRef,
    int CratesReceived,
    int LooseUnitsReceived,
    decimal UnitCostTzs = 0m,
    string? Notes = null,
    string? InvoiceAttachmentName = null,
    string? InvoiceAttachmentDataUrl = null,
    string? Pin = null
);
public record ReviewBarGrnRequest(bool Approve, string? Pin = null, decimal? UnitCostTzs = null);
public record CreateBarRestockRequest(Guid BarStationId, Guid BarProductId, int RequestedUnits, string? Notes = null);
public record FulfillBarRestockRequest(int IssuedUnits, int EmptyBottlesReturned = 0, string? Pin = null, string? ReceiverPin = null,
    string? AllocationDeviceId = null, int AllocationUnits = 0);
public record ConfirmBarRestockReceiptRequest(string? Pin = null, string? Notes = null);
public record CreateBarOrderRequest(
    Guid? BusinessUnitId,
    Guid? VenueTableId,
    string? TableOrTabLabel,
    string? PaymentModeOverride,
    List<CreateBarOrderItemInput> Items,
    Guid? ActiveOrderId = null,
    Guid? BarGuestProfileId = null
);
public record AppendBarOrderRequest(List<CreateBarOrderItemInput> Items, Guid? BarGuestProfileId = null);
public record MoveBarOrderTableRequest(Guid? TargetVenueTableId, string? TargetTabLabel = null);
public record QuickCounterSaleRequest(
    Guid BarStationId,
    Guid? VenueTableId,
    string? TableOrTabLabel,
    List<CreateBarOrderItemInput> Items,
    string PaymentMethod = "Cash",
    string? ReferenceCode = null,
    Guid? BarGuestProfileId = null
);
public record RecordBarOrderPaymentRequest(decimal AmountTzs, string PaymentMethod, string? ReferenceCode = null, string? Pin = null, string? ClientRequestId = null);
public record VoidBarOrderItemRequest(string Reason, string? ManagerPin = null);
public record ReplaceBarOrderItemRequest(CreateBarOrderItemInput Replacement, string Reason, string? ManagerPin = null);
public record ReportBarBreakageRequest(Guid BarStationId, Guid BarProductId, int Quantity, string Reason, string? PhotoUrl = null);
public record ReviewBarBreakageRequest(bool Approve, string? Pin = null);
public record OpenShiftRequest(
    Guid BarStationId,
    decimal OpeningCashFloatTzs,
    List<ShiftOpeningLineInput> Lines,
    string? Notes = null,
    string? Pin = null
);
public record CompleteShiftHandoverRequest(
    Guid BarStationId,
    List<BlindShiftLineInput> Lines,
    string? IncomingStaffName = null,
    string? Pin = null,
    string? Notes = null
);

public record UpsertBarVenueGuestConfigRequest(
    Guid BusinessUnitId,
    string VenueDisplayName,
    string? WifiSsid = null,
    string? WifiPassword = null,
    string? LipaNambaCode = null,
    string? LipaNambaName = null,
    string? GoogleReviewUrl = null,
    int LoyaltyTargetStamps = 9,
    string LoyaltyRewardTitle = "Free House Drink",
    bool AllowGuestOrdering = false
);

public record UpsertBarGuestRequest(
    Guid BusinessUnitId,
    string FullName,
    string PhoneNumber,
    string? Email = null,
    int? BirthdayMonth = null,
    int? BirthdayDay = null,
    bool MarketingOptIn = true,
    string? Notes = null,
    Guid? AttachToOrderId = null
);

public record CreateBarOfferVoucherRequest(
    Guid BusinessUnitId,
    Guid? BarGuestProfileId,
    string? VoucherCode,
    string Title,
    string DiscountType = "FixedTzs",
    decimal DiscountValue = 0m,
    int ValidDays = 30
);

public record RedeemBarVoucherRequest(string VoucherCode);

public record BarPinRequest(string? Pin);

public record SetZoneDefaultStationRequest(Guid? DefaultBarStationId);
