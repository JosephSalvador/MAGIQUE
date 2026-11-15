using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.DTOs;

public record BusinessUnitDto(
    Guid Id,
    string Code,
    string Name,
    string BusinessType,
    string OfficeLocation,
    string Currency,
    bool IsActive,
    int TotalAssetsCount,
    decimal TotalAssetValueTzs
);

public record CreateBusinessUnitRequest(
    string Code,
    string Name,
    string BusinessType,
    string OfficeLocation,
    string? TaxIdentificationNumber = null,
    string Currency = "TZS"
);

public record AssetItemDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    string OfficeLocation,
    string Code,
    string Name,
    string SerialNumber,
    string Category,
    AssetStatus Status,
    string StatusName,
    decimal ValueTzs,
    string? MasterPhotoUrl,
    string? MasterPhotoSha256,
    Guid? CurrentAssignedUserId,
    string? CurrentAssignedUserName,
    string? ConditionNotes,
    DateTime CreatedAt
);

public record RegisterAssetRequest(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string SerialNumber,
    string Category,
    decimal ValueTzs,
    string OfficeLocation,
    string? ConditionNotes = null
);

public record AssetRequestDto(
    Guid Id,
    string RequestCode,
    Guid BusinessUnitId,
    string BusinessUnitName,
    string OfficeLocation,
    Guid AssetId,
    string AssetName,
    decimal AssetValueTzs,
    Guid RequesterUserId,
    string RequesterName,
    string RequesterInitials,
    string Department,
    string DateRangeText,
    DateTime StartDate,
    DateTime EndDate,
    string BusinessPurpose,
    string ValueTier,
    AssetRequestStatus Status,
    string StatusName,
    DateTime CreatedAt
);

public record CreateAssetBookingRequest(
    Guid AssetId,
    Guid RequesterUserId,
    DateTime StartDate,
    DateTime EndDate,
    string BusinessPurpose
);

public record ApproveAssetBookingRequest(
    Guid ReviewerUserId,
    string? Notes
);

public record RejectAssetBookingRequest(
    Guid ReviewerUserId,
    string Reason
);

public record CheckoutHandshakeRequest(
    string AssetCode,
    Guid BorrowerUserId,
    Guid StoreKeeperUserId,
    string BorrowerPin,
    Guid? RequestId
);

public record CheckoutHandshakeResponse(
    bool IsSuccess,
    string Message,
    Guid? CheckoutLogId,
    string? AssetCode,
    string? BorrowerName,
    DateTime? CheckedOutAt
);

public record CheckinAssetRequest(
    string AssetCode,
    Guid StoreKeeperUserId,
    bool IsDamaged,
    string? DamageDescription,
    decimal? EstimatedRepairCostTzs
);

public record CheckinAssetResponse(
    bool IsSuccess,
    string Message,
    string AssetCode,
    AssetStatus FinalStatus,
    bool ClaimBilledToBorrower,
    decimal? EstimatedRepairCostTzs
);

public record AssetCheckoutLogDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    string OfficeLocation,
    Guid AssetId,
    string AssetCode,
    string AssetName,
    Guid BorrowerUserId,
    string BorrowerName,
    Guid StoreKeeperUserId,
    string StoreKeeperName,
    DateTime CheckedOutAt,
    bool PinVerified,
    DateTime? ReturnedAt,
    string? ReturnStoreKeeperName,
    bool IsDamagedReturn,
    string? DamagePhotoUrl,
    string? DamageDescription,
    decimal? EstimatedRepairCostTzs,
    bool ClaimBilledToBorrower
);

// The Consolidated Owner Overview
public record OwnerConsolidatedAssetsSummaryDto(
    int TotalBusinessesCount,
    int TotalAssetsCount,
    decimal TotalGroupAssetValueTzs,
    List<BusinessUnitDto> BusinessBreakdown
);
