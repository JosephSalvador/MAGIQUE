using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Assets.DTOs;
using Magique.Application.Features.Assets.Queries;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/assets")]
[Authorize]
public class AssetsController : ControllerBase
{
    private readonly IMediator _mediator;
    private readonly IFileStorageService _fileStorage;

    public AssetsController(IMediator mediator, IFileStorageService fileStorage)
    {
        _mediator = mediator;
        _fileStorage = fileStorage;
    }

    /// <summary>
    /// Owner Executive Summary: Consolidated breakdown of assets, values, and counts across all business units / offices.
    /// Accessible by ManagingDirector (Owner), SystemAdministrator, and InventoryAuditor.
    /// </summary>
    [HttpGet("owner-summary")]
    [Authorize(Roles = "ManagingDirector,SystemAdministrator,InventoryAuditor")]
    [ProducesResponseType(typeof(OwnerConsolidatedAssetsSummaryDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetOwnerSummary()
    {
        var summary = await _mediator.Send(new GetOwnerConsolidatedAssetsSummaryQuery());
        return Ok(summary);
    }

    /// <summary>
    /// Retrieves assets with optional filtering by business unit, category, status, or search term.
    /// </summary>
    [HttpGet]
    [ProducesResponseType(typeof(List<AssetItemDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetAssets(
        [FromQuery] Guid? businessUnitId,
        [FromQuery] string? category,
        [FromQuery] AssetStatus? status,
        [FromQuery] string? search)
    {
        var assets = await _mediator.Send(new GetAssetsQuery(businessUnitId, category, status, search));
        return Ok(assets);
    }

    /// <summary>
    /// Looks up an asset by its 2D barcode / QR code (e.g. "AST-CAM-0048"). Used by Store Keeper scanner terminals.
    /// </summary>
    [HttpGet("{code}")]
    [ProducesResponseType(typeof(AssetItemDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetAssetByCode(string code)
    {
        var asset = await _mediator.Send(new GetAssetByCodeQuery(code));
        if (asset == null)
        {
            return NotFound(new { message = $"Asset with barcode '{code}' not found." });
        }
        return Ok(asset);
    }

    /// <summary>
    /// Registers a new high-value asset into the inventory database scoped to a specific business unit.
    /// </summary>
    [HttpPost]
    [Authorize(Roles = "AssetStoreKeeper,SystemAdministrator,ManagingDirector")]
    [ProducesResponseType(typeof(AssetItemDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> RegisterAsset([FromBody] RegisterAssetRequest request)
    {
        try
        {
            var asset = await _mediator.Send(new RegisterAssetCommand(
                request.BusinessUnitId,
                request.Code,
                request.Name,
                request.SerialNumber,
                request.Category,
                request.ValueTzs,
                request.OfficeLocation,
                request.ConditionNotes
            ));
            return CreatedAtAction(nameof(GetAssetByCode), new { code = asset.Code }, asset);
        }
        catch (InvalidOperationException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Uploads a high-resolution Master Photo or Incident Damage Photo, storing it and returning its URL and SHA-256 hash.
    /// </summary>
    [HttpPost("upload-photo")]
    [ProducesResponseType(typeof(object), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> UploadPhoto(IFormFile file, [FromQuery] string subFolder = "master-photos")
    {
        if (file == null || file.Length == 0)
        {
            return BadRequest(new { message = "No image file provided." });
        }

        using var stream = file.OpenReadStream();
        var (fileUrl, sha256) = await _fileStorage.SaveFileAsync(stream, file.FileName, subFolder);

        return Ok(new
        {
            fileUrl,
            sha256Hash = sha256,
            originalFileName = file.FileName,
            sizeBytes = file.Length
        });
    }

    /// <summary>
    /// Executes the "Digital Handshake" checkout:
    /// Borrower inspects the hardware against the Master Photo and enters their secret 4-digit PIN.
    /// Validates PIN with Argon2id, verifies company isolation, establishes legal liability, and changes asset status to InUse.
    /// </summary>
    [HttpPost("checkout")]
    [ProducesResponseType(typeof(CheckoutHandshakeResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Checkout([FromBody] CheckoutHandshakeRequest request)
    {
        var response = await _mediator.Send(new CheckoutHandshakeCommand(
            request.AssetCode,
            request.BorrowerUserId,
            request.StoreKeeperUserId,
            request.BorrowerPin,
            request.RequestId
        ));

        if (!response.IsSuccess)
        {
            return BadRequest(response);
        }

        return Ok(response);
    }

    /// <summary>
    /// Executes Exception-Based Return:
    /// - Normal return: Custody cleared, asset status flips to Available.
    /// - Flagged Damage: Requires damage photo & description; automatically logs an incident claim and charges repair cost to borrower.
    /// </summary>
    [HttpPost("checkin")]
    [ProducesResponseType(typeof(CheckinAssetResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Checkin([FromBody] CheckinAssetRequest request)
    {
        var response = await _mediator.Send(new CheckinAssetCommand(
            request.AssetCode,
            request.StoreKeeperUserId,
            request.IsDamaged,
            request.DamageDescription,
            request.EstimatedRepairCostTzs
        ));

        if (!response.IsSuccess)
        {
            return BadRequest(response);
        }

        return Ok(response);
    }

    /// <summary>
    /// Lists booking requisitions submitted by employees.
    /// </summary>
    [HttpGet("requests")]
    [ProducesResponseType(typeof(List<AssetRequestDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetRequests([FromQuery] AssetRequestStatus? status)
    {
        var requests = await _mediator.Send(new GetAssetRequestsQuery(status));
        return Ok(requests);
    }

    /// <summary>
    /// Submits a new booking request for an asset.
    /// </summary>
    [HttpPost("requests")]
    [ProducesResponseType(typeof(AssetRequestDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateRequest([FromBody] CreateAssetBookingRequest request)
    {
        var result = await _mediator.Send(new CreateAssetRequestCommand(
            request.AssetId,
            request.RequesterUserId,
            request.StartDate,
            request.EndDate,
            request.BusinessPurpose
        ));
        return Ok(result);
    }

    /// <summary>
    /// Approves a pending asset booking request (Department Head / Managing Director).
    /// </summary>
    [HttpPost("requests/{id:guid}/approve")]
    [Authorize(Roles = "DepartmentHead,ManagingDirector,SystemAdministrator")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> ApproveRequest(Guid id, [FromBody] ApproveAssetBookingRequest request)
    {
        var success = await _mediator.Send(new ApproveAssetRequestCommand(id, request.ReviewerUserId, request.Notes));
        if (!success)
        {
            return BadRequest(new { message = "Request not found or not in Pending status." });
        }
        return Ok(new { message = "Asset request approved successfully." });
    }

    /// <summary>
    /// Rejects a pending asset booking request.
    /// </summary>
    [HttpPost("requests/{id:guid}/reject")]
    [Authorize(Roles = "DepartmentHead,ManagingDirector,SystemAdministrator")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> RejectRequest(Guid id, [FromBody] RejectAssetBookingRequest request)
    {
        var success = await _mediator.Send(new RejectAssetRequestCommand(id, request.ReviewerUserId, request.Reason));
        if (!success)
        {
            return BadRequest(new { message = "Request not found or not in Pending status." });
        }
        return Ok(new { message = "Asset request rejected." });
    }

    /// <summary>
    /// Retrieves historical custody and checkout logs for audit and dispute verification.
    /// </summary>
    [HttpGet("checkout-logs")]
    [ProducesResponseType(typeof(List<AssetCheckoutLogDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetCheckoutLogs([FromQuery] Guid? assetId)
    {
        var logs = await _mediator.Send(new GetAssetCheckoutLogsQuery(assetId));
        return Ok(logs);
    }

    /// <summary>
    /// Fast 30-Second Asset Registration:
    /// Supports Serialized items (cameras, audio gear, MacBooks) or Bulk Quantity items (cables, stands, reels).
    /// Automatically generates compact short tags (e.g. MQ-0042, MQ-CBL-01) for small labels and merges 1D/2D QR barcodes.
    /// </summary>
    [HttpPost("quick-register")]
    [HasPermission(Permissions.AssetsCreate)]
    [ProducesResponseType(typeof(AssetItemDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> QuickRegister([FromBody] QuickRegisterAssetRequest request)
    {
        try
        {
            var userId = GetCurrentUserId();
            var userName = User.Identity?.Name ?? "StoreKeeper";

            var asset = await _mediator.Send(new QuickRegisterAssetCommand(
                request.BusinessUnitId,
                request.Name,
                request.SerialNumber,
                request.Category,
                request.ValueTzs,
                request.OfficeLocation,
                request.TrackingType,
                request.TotalQuantity,
                request.StorageLocationNote,
                request.CustomShortTag,
                request.ConditionNotes,
                request.MasterPhotoUrl,
                request.MasterPhotoSha256,
                userId,
                userName
            ));

            return CreatedAtAction(nameof(LookupAsset), new { query = asset.ShortTag }, asset);
        }
        catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Fast Equipment Dispatch:
    /// Supports Concert & Live Gig packing lists (flexible project name, e.g. "Mlimani City Concert"),
    /// or Personal Staff Custody ("My In-Hand Gear" e.g. Editor MacBook Pro M3),
    /// or Venue/Facility mounting. Handles both serialized and bulk quantity gear.
    /// </summary>
    [HttpPost("dispatch")]
    [HasPermission(Permissions.AssetsCheckout)]
    [ProducesResponseType(typeof(DispatchAssetResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Dispatch([FromBody] DispatchAssetRequest request)
    {
        var keeperId = GetCurrentUserId();
        var keeperName = User.Identity?.Name ?? "Store Dispatch";

        var response = await _mediator.Send(new DispatchAssetCommand(
            request.AssetTagOrCode,
            request.CustodianUserId,
            request.Purpose,
            request.ProjectName,
            request.Quantity,
            request.DispatchNotes,
            keeperId,
            keeperName
        ));

        if (!response.IsSuccess)
        {
            return BadRequest(response);
        }

        return Ok(response);
    }

    /// <summary>
    /// Pragmatic Equipment Return & Exception Check-In:
    /// Restores available quantities (detecting any missing bulk items).
    /// If equipment is returned damaged, sets status to 'AtWorkshopRepair' with 'DamagePendingAssessment = true',
    /// deferring repair cost entry until the fundi/workshop provides a physical receipt or invoice.
    /// </summary>
    [HttpPost("pragmatic-checkin")]
    [HasPermission(Permissions.AssetsCheckin)]
    [ProducesResponseType(typeof(PragmaticCheckInResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> PragmaticCheckIn([FromBody] PragmaticCheckInRequest request)
    {
        var keeperId = GetCurrentUserId() ?? request.StoreKeeperUserId;
        var keeperName = User.Identity?.Name ?? "Store Check-in";

        var response = await _mediator.Send(new PragmaticCheckInCommand(
            request.AssetTagOrCode,
            keeperId,
            keeperName,
            request.QuantityReturned,
            request.IsDamaged,
            request.DamageNotes,
            request.DamagePhotoUrl,
            request.EstimatedCostTzs,
            request.BillToCustodian
        ));

        if (!response.IsSuccess)
        {
            return BadRequest(response);
        }

        return Ok(response);
    }

    /// <summary>
    /// Deferred Workshop Repair Cost Settlement:
    /// Records the actual repair quote or fundi receipt (TZS) for damaged gear,
    /// attaches the invoice reference, and restores the asset to 'Available' status.
    /// </summary>
    [HttpPost("{tagOrCode}/settle-repair")]
    [HasPermission(Permissions.AssetsCreate)]
    [ProducesResponseType(typeof(SettleRepairInvoiceResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> SettleRepair(string tagOrCode, [FromBody] SettleRepairInvoiceRequest request)
    {
        var userId = GetCurrentUserId();
        var userName = User.Identity?.Name ?? "Store Manager";

        var response = await _mediator.Send(new SettleRepairInvoiceCommand(
            tagOrCode,
            request.ActualRepairCostTzs,
            request.InvoiceRef,
            request.Notes,
            userId,
            userName
        ));

        if (!response.IsSuccess)
        {
            return BadRequest(response);
        }

        return Ok(response);
    }

    /// <summary>
    /// Universal Asset Scanner Lookup:
    /// Instant lookup by compact ShortTag (MQ-0042, MQ-CBL-01), full Code (AST-MQ-0042), or serial number.
    /// Scannable via cheap USB laser barcode guns or mobile camera QR scanner.
    /// </summary>
    [HttpGet("lookup/{query}")]
    [HasPermission(Permissions.AssetsRead)]
    [ProducesResponseType(typeof(LookupAssetResultDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> LookupAsset(string query)
    {
        var result = await _mediator.Send(new LookupAssetByTagQuery(query));
        if (result == null)
        {
            return NotFound(new { message = $"No asset found matching '{query}' (searched short tag, barcode, and serial number)." });
        }

        return Ok(result);
    }

    private Guid? GetCurrentUserId()
    {
        var claim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return Guid.TryParse(claim, out var id) ? id : null;
    }
}
