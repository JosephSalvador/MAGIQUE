using System.Security.Claims;
using Magique.Api.Security;
using Microsoft.EntityFrameworkCore;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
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
    private readonly PrivateFileStore _fileStorage;
    private readonly IMagiqueDbContext _db;

    public AssetsController(IMediator mediator, PrivateFileStore fileStorage, IMagiqueDbContext db)
    {
        _mediator = mediator;
        _fileStorage = fileStorage;
        _db = db;
    }

    /// <summary>
    /// Owner Executive Summary: Consolidated breakdown of assets, values, and counts across all business units / offices.
    /// Accessible by ManagingDirector (Owner), SystemAdministrator, and InventoryAuditor.
    /// </summary>
    [HttpGet("owner-summary")]
    [HasPermission(Permissions.AssetsReadAll)]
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
    [HasPermission(Permissions.AssetsRead)]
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

    [HttpGet("paged")]
    [HasPermission(Permissions.AssetsRead)]
    [ProducesResponseType(typeof(PagedResult<AssetItemDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetPagedAssets(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] Guid? businessUnitId = null,
        [FromQuery] string? category = null,
        [FromQuery] AssetStatus? status = null,
        [FromQuery] string? search = null,
        [FromQuery] string? sortBy = null,
        [FromQuery] string? sortDir = "asc")
    {
        var result = await _mediator.Send(new GetPagedAssetsQuery(
            page, pageSize, businessUnitId, category, status, search, sortBy, sortDir));
        return Ok(result);
    }

    /// <summary>
    /// Looks up an asset by its 2D barcode / QR code (e.g. "AST-CAM-0048"). Used by Store Keeper scanner terminals.
    /// </summary>
    [HttpGet("{code}")]
    [HasPermission(Permissions.AssetsRead)]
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
    [HasPermission(Permissions.AssetsCreate)]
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

    private static readonly HashSet<string> AllowedPhotoFolders = new(StringComparer.OrdinalIgnoreCase)
    {
        "master-photos",
        "damage-photos",
        "repair-invoices",
        "receipts"
    };

    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".jpg", ".jpeg", ".png", ".webp", ".pdf"
    };

    private const long MaxUploadSizeBytes = 10 * 1024 * 1024; // 10 MB

    /// <summary>
    /// Uploads a high-resolution Master Photo or Incident Damage Photo, storing it and returning its URL and SHA-256 hash.
    /// Validates subfolder allowlist, file size (<= 10 MB), extension, and binary magic bytes.
    /// </summary>
    [HttpPost("upload-photo")]
    [HasPermission(Permissions.AssetsCreate)]
    [RequestSizeLimit(MaxUploadSizeBytes + 65536)]
    [ProducesResponseType(typeof(object), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> UploadPhoto(IFormFile file, [FromQuery] Guid? businessUnitId = null, [FromQuery] string subFolder = "master-photos", CancellationToken ct = default)
    {
        if (file == null || file.Length == 0)
        {
            return BadRequest(new { message = "No image file provided." });
        }

        if (file.Length > MaxUploadSizeBytes)
        {
            return BadRequest(new { message = "File exceeds maximum allowed size of 10 MB." });
        }

        var normalizedFolder = (subFolder ?? "master-photos").Trim().ToLowerInvariant();
        if (!AllowedPhotoFolders.Contains(normalizedFolder))
        {
            return BadRequest(new { message = "Invalid upload folder. Allowed folders: master-photos, damage-photos, repair-invoices, receipts." });
        }

        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (!AllowedExtensions.Contains(extension))
        {
            return BadRequest(new { message = "Unsupported file type. Allowed formats: JPG, PNG, WEBP, PDF." });
        }

        using var memoryStream = new MemoryStream();
        await file.CopyToAsync(memoryStream);
        var header = memoryStream.ToArray();
        if (!IsValidFileSignature(extension, header))
        {
            return BadRequest(new { message = "File content does not match its declared image or PDF format." });
        }

        memoryStream.Position = 0;
        if (!Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var userId)) return Unauthorized();
        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId, ct);
        if (actor == null || actor.IsLocked || actor.AccountStatus != AccountStatus.Active) return Forbid();
        var unit = businessUnitId ?? actor.BusinessUnitId;
        if (unit == null || unit == Guid.Empty) return BadRequest(new { message = "Select a business unit." });
        if (actor.Scope != UserScope.Global && !actor.GetAllBusinessUnitIds().Contains(unit.Value)) return Forbid();
        if (!await _db.BusinessUnits.AnyAsync(b => b.Id == unit.Value, ct)) return BadRequest(new { message = "Unknown business unit." });
        var (reference, sha256) = await _fileStorage.SaveAsync(unit.Value, extension, header, ct);
        var fileUrl = Url.ActionLink("Download", "PrivateFiles", new { reference });

        return Ok(new
        {
            fileUrl,
            sha256Hash = sha256,
            originalFileName = Path.GetFileName(file.FileName),
            sizeBytes = file.Length
        });
    }

    private static bool IsValidFileSignature(string extension, byte[] bytes)
    {
        if (bytes.Length < 4) return false;

        return extension switch
        {
            ".jpg" or ".jpeg" => bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF,
            ".png" => bytes.Length >= 8 && bytes.AsSpan(0, 8).SequenceEqual(new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A }),
            ".webp" => bytes.Length >= 12 && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 &&
                       bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50,
            ".pdf" => bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46,
            _ => false
        };
    }

    /// <summary>
    /// Executes the "Digital Handshake" checkout:
    /// Borrower inspects the hardware against the Master Photo and enters their secret 4-digit PIN.
    /// Validates PIN with Argon2id, verifies company isolation, establishes legal liability, and changes asset status to InUse.
    /// </summary>
    [HttpPost("checkout")]
    [HasPermission(Permissions.AssetsCheckout)]
    [ProducesResponseType(typeof(CheckoutHandshakeResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Checkout([FromBody] CheckoutHandshakeRequest request)
    {
        var storeKeeperId = GetCurrentUserId() ?? request.StoreKeeperUserId;
        var response = await _mediator.Send(new CheckoutHandshakeCommand(
            request.AssetCode,
            request.BorrowerUserId,
            storeKeeperId,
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
    [HasPermission(Permissions.AssetsCheckin)]
    [ProducesResponseType(typeof(CheckinAssetResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Checkin([FromBody] CheckinAssetRequest request)
    {
        var storeKeeperId = GetCurrentUserId() ?? request.StoreKeeperUserId;
        var response = await _mediator.Send(new CheckinAssetCommand(
            request.AssetCode,
            storeKeeperId,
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
    [HasPermission(Permissions.AssetsRead)]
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
    [HasPermission(Permissions.AssetsRequest)]
    [ProducesResponseType(typeof(AssetRequestDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateRequest([FromBody] CreateAssetBookingRequest request)
    {
        var requesterId = GetCurrentUserId() ?? request.RequesterUserId;
        var result = await _mediator.Send(new CreateAssetRequestCommand(
            request.AssetId,
            requesterId,
            request.StartDate,
            request.EndDate,
            request.BusinessPurpose
        ));
        return Ok(result);
    }

    /// <summary>
    /// Approves a pending asset booking request (Department Head / Managing Director / Store Keeper).
    /// Supports both Guid Id and human-readable RequestCode (e.g. AR-2026-041).
    /// </summary>
    [HttpPost("requests/{id}/approve")]
    [HasPermission(Permissions.AssetsApprove)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> ApproveRequest(string id, [FromBody] ApproveAssetBookingRequest request)
    {
        var reviewerId = GetCurrentUserId() ?? request.ReviewerUserId;
        var success = await _mediator.Send(new ApproveAssetRequestCommand(id, reviewerId, request.Pin, request.Notes));
        if (!success)
        {
            return BadRequest(new { message = "Request not found or not in Pending status." });
        }
        return Ok(new { message = "Asset request approved successfully." });
    }

    /// <summary>
    /// Rejects a pending asset booking request.
    /// Supports both Guid Id and human-readable RequestCode (e.g. AR-2026-041).
    /// </summary>
    [HttpPost("requests/{id}/reject")]
    [HasPermission(Permissions.AssetsApprove)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> RejectRequest(string id, [FromBody] RejectAssetBookingRequest request)
    {
        var reviewerId = GetCurrentUserId() ?? request.ReviewerUserId;
        var success = await _mediator.Send(new RejectAssetRequestCommand(id, reviewerId, request.Reason, request.Pin));
        if (!success)
        {
            return BadRequest(new { message = "Request not found or not in Pending status." });
        }
        return Ok(new { message = "Asset request rejected." });
    }

    /// <summary>
    /// Updates an asset request status to CheckedOut when equipment is handed over and Gate Pass is issued.
    /// Supports both Guid Id and human-readable RequestCode (e.g. AR-2026-041).
    /// </summary>
    [HttpPost("requests/{id}/checkout")]
    [HasPermission(Permissions.AssetsCheckout)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CheckoutRequest(string id, [FromBody] CheckoutAssetBookingRequest? request)
    {
        var success = await _mediator.Send(new CheckoutAssetRequestCommand(id, request?.WaybillNumber, request?.Notes));
        if (!success)
        {
            return BadRequest(new { message = "Request not found." });
        }
        return Ok(new { message = "Asset request marked CheckedOut successfully." });
    }

    /// <summary>
    /// Updates an asset request status to Returned when equipment is checked back into store.
    /// Supports both Guid Id and human-readable RequestCode (e.g. AR-2026-041).
    /// </summary>
    [HttpPost("requests/{id}/checkin")]
    [HasPermission(Permissions.AssetsCheckin)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CheckinRequest(string id)
    {
        var success = await _mediator.Send(new CheckinAssetRequestStatusCommand(id));
        if (!success)
        {
            return BadRequest(new { message = "Request not found." });
        }
        return Ok(new { message = "Asset request marked Returned successfully." });
    }

    /// <summary>
    /// Retrieves historical custody and checkout logs for audit and dispute verification.
    /// </summary>
    [HttpGet("checkout-logs")]
    [HasPermission(Permissions.AssetsRead)]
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
                userName,
                request.AssetClass,
                request.DepreciationMethod,
                request.UsefulLifeMonths,
                request.SalvageValueTzs,
                request.ClassAttributesJson
            ));

            return CreatedAtAction(nameof(LookupAsset), new { query = asset.ShortTag }, asset);
        }
        catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Soft deletes or retires/decommissions an asset.
    /// Accessible by storekeeper, manager, and administrator.
    /// </summary>
    [HttpDelete("{id:guid}")]
    [HasPermission(Permissions.AssetsCreate)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> RetireAsset(Guid id, [FromQuery] string? reason = null)
    {
        try
        {
            var userId = GetCurrentUserId();
            var userName = User.Identity?.Name ?? "StoreManager";

            var success = await _mediator.Send(new RetireAssetCommand(id, reason, userId, userName));
            return Ok(new { message = "Asset retired successfully.", assetId = id });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Logs preventive maintenance or workshop service for an asset and updates next service due date.
    /// Accessible by storekeeper, manager, and technician.
    /// </summary>
    [HttpPost("{id:guid}/maintenance")]
    [HasPermission(Permissions.AssetsCreate)]
    [ProducesResponseType(typeof(AssetItemDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> LogMaintenance(Guid id, [FromBody] LogAssetMaintenanceRequest request)
    {
        try
        {
            var userId = GetCurrentUserId();
            var userName = User.Identity?.Name ?? "Technician";

            var asset = await _mediator.Send(new LogAssetMaintenanceCommand(
                id,
                request.TaskDescription,
                request.TechnicianName,
                request.CostTzs,
                request.NextServiceDueDate,
                request.InvoiceRef,
                userId,
                userName
            ));

            return Ok(asset);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
        catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Updates an existing asset's core specifications (name, serial, category, value, shelf, kit, etc.).
    /// Accessible by storekeeper, manager, and administrator.
    /// </summary>
    [HttpPut("{id:guid}")]
    [HasPermission(Permissions.AssetsCreate)]
    [ProducesResponseType(typeof(AssetItemDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> UpdateAsset(Guid id, [FromBody] UpdateAssetRequest request)
    {
        try
        {
            var userId = GetCurrentUserId();
            var userName = User.Identity?.Name ?? "StoreManager";

            var asset = await _mediator.Send(new UpdateAssetCommand(
                id,
                request.Name,
                request.SerialNumber,
                request.Category,
                request.ValueTzs,
                request.StorageLocationNote,
                request.TrackingType,
                request.AssetClass,
                request.ClassAttributesJson,
                request.TotalQuantity,
                request.SalvageValueTzs,
                request.UsefulLifeMonths,
                userId,
                userName
            ));

            return Ok(asset);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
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
            keeperName,
            request.ExpectedReturnAtUtc,
            request.DurationLabel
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
            userName,
            request.Pin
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
