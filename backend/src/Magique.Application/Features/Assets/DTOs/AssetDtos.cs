using Magique.Domain.Entities;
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
    decimal TotalAssetValueTzs,
    string? TaxIdentificationNumber = null,
    string? VrnNumber = null,
    string Category = "Corporate",
    List<string>? EnabledModules = null,
    List<string>? Departments = null
);

public record CreateBusinessUnitRequest(
    string Code,
    string Name,
    string BusinessType,
    string OfficeLocation,
    string? TaxIdentificationNumber = null,
    string Currency = "TZS",
    string? VrnNumber = null,
    string? Category = null,
    List<string>? EnabledModules = null,
    List<string>? Departments = null,
    bool AutoCreateStarterBarSetup = true,
    string? ManagerFullName = null,
    string? ManagerEmail = null
);

public record AssetItemDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    string OfficeLocation,
    string Code,
    string ShortTag,
    AssetTrackingType TrackingType,
    string TrackingTypeName,
    string Name,
    string SerialNumber,
    string Category,
    AssetStatus Status,
    string StatusName,
    decimal ValueTzs,
    int TotalQuantity,
    int AvailableQuantity,
    string? MasterPhotoUrl,
    string? MasterPhotoSha256,
    string? StorageLocationNote,
    Guid? CurrentAssignedUserId,
    string? CurrentAssignedUserName,
    CheckoutPurposeType? CurrentPurpose,
    string? CurrentProjectName,
    string? ConditionNotes,
    bool DamagePendingAssessment,
    string? PendingRepairNotes,
    string? PendingRepairPhotoUrl,
    decimal? LastRepairCostTzs,
    string? LastRepairInvoiceRef,
    DateTime CreatedAt,
    AssetClass AssetClass = AssetClass.MediaAndProduction,
    DepreciationMethod DepreciationMethod = DepreciationMethod.StraightLine,
    int UsefulLifeMonths = 36,
    decimal SalvageValueTzs = 0.0m,
    decimal CurrentBookValueTzs = 0.0m,
    string? ClassAttributesJson = null,
    DateTime? CurrentDueReturnAtUtc = null,
    bool IsLongTermCustody = false
);

public record QuickRegisterAssetRequest(
    Guid BusinessUnitId,
    string Name,
    string? SerialNumber,
    string Category,
    decimal ValueTzs,
    string OfficeLocation,
    AssetTrackingType TrackingType = AssetTrackingType.Serialized,
    int TotalQuantity = 1,
    string? StorageLocationNote = null,
    string? CustomShortTag = null,
    string? ConditionNotes = null,
    string? MasterPhotoUrl = null,
    string? MasterPhotoSha256 = null,
    AssetClass AssetClass = AssetClass.MediaAndProduction,
    DepreciationMethod DepreciationMethod = DepreciationMethod.StraightLine,
    int UsefulLifeMonths = 36,
    decimal SalvageValueTzs = 0.0m,
    string? ClassAttributesJson = null
);

public record UpdateAssetRequest(
    string Name,
    string? SerialNumber,
    string Category,
    decimal ValueTzs,
    string? StorageLocationNote = null,
    AssetTrackingType? TrackingType = null,
    AssetClass? AssetClass = null,
    string? ClassAttributesJson = null,
    int? TotalQuantity = null,
    decimal? SalvageValueTzs = null,
    int? UsefulLifeMonths = null
);

public record LogAssetMaintenanceRequest(
    string TaskDescription,
    string TechnicianName,
    decimal CostTzs,
    DateTime? NextServiceDueDate = null,
    string? InvoiceRef = null
);

public record DispatchAssetRequest(
    string AssetTagOrCode,
    Guid CustodianUserId,
    CheckoutPurposeType Purpose,
    string? ProjectName = null,
    int Quantity = 1,
    string? DispatchNotes = null,
    DateTime? ExpectedReturnAtUtc = null,
    string? DurationLabel = null
);

public record DispatchAssetResponse(
    bool IsSuccess,
    string Message,
    Guid? CheckoutLogId,
    string ShortTag,
    string AssetName,
    int QuantityDispatched,
    int RemainingAvailable,
    string CustodianName,
    string? ProjectName
);

public record PragmaticCheckInRequest(
    string AssetTagOrCode,
    Guid StoreKeeperUserId,
    int QuantityReturned = 1,
    bool IsDamaged = false,
    string? DamageNotes = null,
    string? DamagePhotoUrl = null,
    decimal? EstimatedCostTzs = null,
    bool BillToCustodian = false
);

public record PragmaticCheckInResponse(
    bool IsSuccess,
    string Message,
    string ShortTag,
    string AssetName,
    int AvailableQuantity,
    AssetStatus FinalStatus,
    bool DamagePendingAssessment
);

public record SettleRepairInvoiceRequest(
    decimal ActualRepairCostTzs,
    string InvoiceRef,
    string? Notes = null,
    string? Pin = null
);

public record SettleRepairInvoiceResponse(
    bool IsSuccess,
    string Message,
    string ShortTag,
    string AssetName,
    decimal RepairCostTzs,
    string InvoiceRef,
    AssetStatus FinalStatus
);

public record LookupAssetResultDto(
    AssetItemDto Asset,
    List<AssetCheckoutLogDto> RecentHistory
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
    string? Notes = null,
    string? Pin = null
);

public record RejectAssetBookingRequest(
    Guid ReviewerUserId,
    string Reason,
    string? Pin = null
);

public record CheckoutAssetBookingRequest(
    string? WaybillNumber = null,
    string? Notes = null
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
    string ShortTag,
    string AssetName,
    int QuantityCheckedOut,
    int? QuantityReturned,
    CheckoutPurposeType PurposeType,
    string? ProjectOrGigName,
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
    bool ClaimBilledToBorrower,
    decimal? ActualRepairCostTzs,
    string? RepairInvoiceRef,
    DateTime? RepairSettledAt,
    DateTime? ExpectedReturnAtUtc = null,
    bool IsLongTermCustody = false,
    string? DurationLabel = null
);

// The Consolidated Owner Overview
public record OwnerConsolidatedAssetsSummaryDto(
    int TotalBusinessesCount,
    int TotalAssetsCount,
    decimal TotalGroupAssetValueTzs,
    List<BusinessUnitDto> BusinessBreakdown
);

public static class AssetMappingExtensions
{
    public static AssetItemDto ToDto(this AssetItem a) => new(
        a.Id,
        a.BusinessUnitId,
        a.BusinessUnitName,
        a.OfficeLocation,
        a.Code,
        string.IsNullOrEmpty(a.ShortTag) ? a.Code : a.ShortTag,
        a.TrackingType,
        a.TrackingType.ToString(),
        a.Name,
        a.SerialNumber,
        a.Category,
        a.Status,
        a.Status.ToString(),
        a.ValueTzs,
        a.TotalQuantity,
        (a.TrackingType == AssetTrackingType.Serialized && (a.Status != AssetStatus.Available || a.CurrentAssignedUserId != null || !string.IsNullOrWhiteSpace(a.CurrentAssignedUserName))) ? 0 : a.AvailableQuantity,
        a.MasterPhotoUrl,
        a.MasterPhotoSha256,
        a.StorageLocationNote,
        a.CurrentAssignedUserId,
        a.CurrentAssignedUserName,
        a.CurrentPurpose,
        a.CurrentProjectName,
        a.ConditionNotes,
        a.DamagePendingAssessment,
        a.PendingRepairNotes,
        a.PendingRepairPhotoUrl,
        a.LastRepairCostTzs,
        a.LastRepairInvoiceRef,
        a.CreatedAt,
        a.AssetClass,
        a.DepreciationMethod,
        a.UsefulLifeMonths,
        a.SalvageValueTzs,
        a.CurrentBookValueTzs > 0 ? a.CurrentBookValueTzs : Math.Clamp(a.ValueTzs - a.AccumulatedDepreciationTzs, 0, a.ValueTzs),
        a.ClassAttributesJson,
        a.CurrentDueReturnAtUtc,
        a.IsLongTermCustody
    );

    public static AssetCheckoutLogDto ToDto(this AssetCheckoutLog l) => new(
        l.Id,
        l.BusinessUnitId,
        l.BusinessUnitName,
        l.OfficeLocation,
        l.AssetId,
        l.AssetCode,
        string.IsNullOrEmpty(l.ShortTag) ? l.AssetCode : l.ShortTag,
        l.AssetName,
        l.QuantityCheckedOut,
        l.QuantityReturned,
        l.PurposeType,
        l.ProjectOrGigName,
        l.BorrowerUserId,
        l.BorrowerName,
        l.StoreKeeperUserId,
        l.StoreKeeperName,
        l.CheckedOutAt,
        l.PinVerified,
        l.ReturnedAt,
        l.ReturnStoreKeeperName,
        l.IsDamagedReturn,
        l.DamagePhotoUrl,
        l.DamageDescription,
        l.EstimatedRepairCostTzs,
        l.ClaimBilledToBorrower,
        l.ActualRepairCostTzs,
        l.RepairInvoiceRef,
        l.RepairSettledAt,
        l.ExpectedReturnAtUtc,
        l.IsLongTermCustody,
        l.DurationLabel
    );
}
