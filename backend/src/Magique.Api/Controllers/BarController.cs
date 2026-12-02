using System.Security.Claims;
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
public class BarController : ControllerBase
{
    private readonly IMediator _mediator;

    public BarController(IMediator mediator)
    {
        _mediator = mediator;
    }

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
        var products = await _mediator.Send(new GetBarProductsQuery(businessUnitId, category));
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
            request.TotSellingPriceTzs
        ));
        return CreatedAtAction(nameof(GetProducts), new { businessUnitId = product.BusinessUnitId }, product);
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
            GetCurrentUserId()
        ));
        return StatusCode(StatusCodes.Status201Created, zone);
    }

    [HttpPost("products/{id:guid}/receive")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarProductDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReceiveStock(Guid id, [FromBody] ReceiveBarStockRequest request)
    {
        var updated = await _mediator.Send(new ReceiveBarStockCommand(id, request.Units, request.GrnReference, GetCurrentUserId(), request.Pin));
        return Ok(updated);
    }

    [HttpPost("products/{id:guid}/transfer")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarProductDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> TransferToFrontBar(Guid id, [FromBody] TransferBarStockRequest request)
    {
        var updated = await _mediator.Send(new TransferToFrontBarCommand(id, request.Units, GetCurrentUserId(), request.Pin));
        return Ok(updated);
    }

    [HttpGet("recipes")]
    [HasPermission(Permissions.BarRead)]
    [ProducesResponseType(typeof(List<DrinkRecipeDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetRecipes([FromQuery] Guid? businessUnitId)
    {
        var recipes = await _mediator.Send(new GetDrinkRecipesQuery(businessUnitId));
        return Ok(recipes);
    }

    [HttpPost("dispense")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(DispenseResultDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> DispenseRecipe([FromBody] DispenseRecipeRequest request)
    {
        var result = await _mediator.Send(new DispenseRecipeOrderCommand(request.DrinkRecipeId, request.Quantity, GetCurrentUserId()));
        return Ok(result);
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
        var snapshot = await _mediator.Send(new GetBarWorkspaceQuery(businessUnitId));
        return Ok(snapshot);
    }

    [HttpPost("grn")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarGrnDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> SubmitGrn([FromBody] SubmitBarGrnRequest request)
    {
        var grn = await _mediator.Send(new SubmitBarGrnCommand(
            request.BarProductId, request.SupplierName, request.SupplierInvoiceRef,
            request.CratesReceived, request.LooseUnitsReceived, request.UnitCostTzs,
            request.Notes, GetCurrentUserId()));
        return StatusCode(StatusCodes.Status201Created, grn);
    }

    [HttpPost("grn/{id:guid}/review")]
    [HasPermission(Permissions.BarGrnManage)]
    [ProducesResponseType(typeof(BarGrnDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> ReviewGrn(Guid id, [FromBody] ReviewBarGrnRequest request)
    {
        var grn = await _mediator.Send(new ApproveBarGrnCommand(id, request.Approve, request.Pin, GetCurrentUserId()));
        return Ok(grn);
    }

    [HttpPost("restock-requests")]
    [HasPermission(Permissions.BarRead)]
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
            id, request.IssuedUnits, request.EmptyBottlesReturned, request.Pin, GetCurrentUserId(), request.ReceiverPin));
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

    [HttpPost("orders")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateOrder([FromBody] CreateBarOrderRequest request)
    {
        var order = await _mediator.Send(new CreateBarOrderCommand(
            request.BusinessUnitId, request.VenueTableId, request.TableOrTabLabel,
            request.PaymentModeOverride, request.Items, GetCurrentUserId()));
        return StatusCode(StatusCodes.Status201Created, order);
    }

    [HttpPost("orders/quick-sale")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> QuickCounterSale([FromBody] QuickCounterSaleRequest request)
    {
        var order = await _mediator.Send(new QuickCounterSaleCommand(
            request.BarStationId, request.VenueTableId, request.TableOrTabLabel,
            request.Items, request.PaymentMethod, request.ReferenceCode, GetCurrentUserId()));
        return Ok(order);
    }

    [HttpPost("orders/{id:guid}/payments")]
    [HasPermission(Permissions.BarOrderCreate)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> RecordOrderPayment(Guid id, [FromBody] RecordBarOrderPaymentRequest request)
    {
        var order = await _mediator.Send(new RecordBarOrderPaymentCommand(
            id, request.AmountTzs, request.PaymentMethod, request.ReferenceCode, GetCurrentUserId()));
        return Ok(order);
    }

    [HttpPost("orders/{orderId:guid}/items/{itemId:guid}/void")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BarOrderDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> VoidOrderItem(Guid orderId, Guid itemId, [FromBody] VoidBarOrderItemRequest request)
    {
        var order = await _mediator.Send(new VoidBarOrderItemCommand(
            orderId, itemId, request.Reason, request.ManagerPin, GetCurrentUserId()));
        return Ok(order);
    }

    [HttpPost("tickets/{id:guid}/issue")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(BarStationTicketDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> IssueStationTicket(Guid id)
    {
        var ticket = await _mediator.Send(new IssueStationTicketCommand(id, GetCurrentUserId()));
        return Ok(ticket);
    }

    [HttpPost("breakages")]
    [HasPermission(Permissions.BarDispense)]
    [ProducesResponseType(typeof(BarBreakageDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> ReportBreakage([FromBody] ReportBarBreakageRequest request)
    {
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
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BarShiftSummaryDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> OpenShift([FromBody] OpenShiftRequest request)
    {
        var result = await _mediator.Send(new OpenBarShiftCommand(
            request.BarStationId, request.OpeningCashFloatTzs, request.Lines, request.Notes, request.Pin, GetCurrentUserId()));
        return Ok(result);
    }

    [HttpPost("shifts/handover")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BarShiftSummaryDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> CompleteShiftHandover([FromBody] CompleteShiftHandoverRequest request)
    {
        var result = await _mediator.Send(new CompleteBlindShiftHandoverCommand(
            request.BarStationId, request.Lines, request.IncomingStaffName, request.Pin, request.Notes, GetCurrentUserId()));
        return Ok(result);
    }

    [HttpGet("reports")]
    [HasPermission(Permissions.BarAudit)]
    [ProducesResponseType(typeof(BarReportsDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetReports([FromQuery] Guid? businessUnitId, [FromQuery] DateTime? fromUtc, [FromQuery] DateTime? toUtc)
    {
        var report = await _mediator.Send(new GetBarReportsQuery(businessUnitId, fromUtc, toUtc));
        return Ok(report);
    }
}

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
    decimal TotSellingPriceTzs = 0m
);

public record CreateBarStationRequest(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string StationType = "LocalBeerAndSoda",
    string DefaultPaymentMode = "PayFirst",
    bool IsIndependentSettlement = false,
    string? OperatorOrVendorName = null,
    bool TracksStock = true
);

public record CreateVenueZoneRequest(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string PaymentMode = "PayFirst",
    decimal? MaxTabLimitTzs = null,
    int TableCount = 4,
    string? TablePrefix = null
);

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
    string? Notes = null
);
public record ReviewBarGrnRequest(bool Approve, string? Pin = null);
public record CreateBarRestockRequest(Guid BarStationId, Guid BarProductId, int RequestedUnits, string? Notes = null);
public record FulfillBarRestockRequest(int IssuedUnits, int EmptyBottlesReturned = 0, string? Pin = null, string? ReceiverPin = null);
public record ConfirmBarRestockReceiptRequest(string? Pin = null, string? Notes = null);
public record CreateBarOrderRequest(
    Guid? BusinessUnitId,
    Guid? VenueTableId,
    string? TableOrTabLabel,
    string? PaymentModeOverride,
    List<CreateBarOrderItemInput> Items
);
public record QuickCounterSaleRequest(
    Guid BarStationId,
    Guid? VenueTableId,
    string? TableOrTabLabel,
    List<CreateBarOrderItemInput> Items,
    string PaymentMethod = "Cash",
    string? ReferenceCode = null
);
public record RecordBarOrderPaymentRequest(decimal AmountTzs, string PaymentMethod, string? ReferenceCode = null);
public record VoidBarOrderItemRequest(string Reason, string? ManagerPin = null);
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
