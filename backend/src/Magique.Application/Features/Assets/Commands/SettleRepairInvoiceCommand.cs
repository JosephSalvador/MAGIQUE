using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record SettleRepairInvoiceCommand(
    string AssetTagOrCode,
    decimal ActualRepairCostTzs,
    string InvoiceRef,
    string? Notes = null,
    Guid? SettledByUserId = null,
    string? SettledByName = null,
    string? Pin = null
) : IRequest<SettleRepairInvoiceResponse>;

public class SettleRepairInvoiceCommandHandler : IRequestHandler<SettleRepairInvoiceCommand, SettleRepairInvoiceResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public SettleRepairInvoiceCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IStepUpPinVerifier? pinVerifier = null,
        IGeneralLedgerService? glService = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
        _glService = glService;
    }

    public async Task<SettleRepairInvoiceResponse> Handle(SettleRepairInvoiceCommand request, CancellationToken cancellationToken)
    {
        var cleanQuery = request.AssetTagOrCode.Trim().ToUpperInvariant();
        var asset = await _dbContext.Assets
            .FirstOrDefaultAsync(a => a.ShortTag.ToUpper() == cleanQuery || a.Code.ToUpper() == cleanQuery, cancellationToken);

        if (asset == null)
        {
            return new SettleRepairInvoiceResponse(
                IsSuccess: false,
                Message: $"Asset '{request.AssetTagOrCode}' not found.",
                ShortTag: request.AssetTagOrCode,
                AssetName: string.Empty,
                RepairCostTzs: request.ActualRepairCostTzs,
                InvoiceRef: request.InvoiceRef,
                FinalStatus: AssetStatus.Available
            );
        }

        if (_pinVerifier != null && request.SettledByUserId.HasValue && !string.IsNullOrWhiteSpace(request.Pin))
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.SettledByUserId.Value,
                pin: request.Pin,
                actionName: "SETTLE_REPAIR_INVOICE",
                category: "ASSETS",
                resource: "AssetItem",
                resourceId: asset.Code,
                notes: $"Settled repair invoice {request.InvoiceRef} ({request.ActualRepairCostTzs:N0} TZS)",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["AssetCode"] = asset.Code,
                    ["ActualRepairCostTzs"] = request.ActualRepairCostTzs,
                    ["InvoiceRef"] = request.InvoiceRef
                },
                cancellationToken: cancellationToken);
        }

        asset.SettleRepair(request.ActualRepairCostTzs, request.InvoiceRef, request.Notes);

        // Update the most recent damaged checkout log for this asset if still unsettled
        var damagedLog = await _dbContext.AssetCheckoutLogs
            .Where(l => l.AssetId == asset.Id && l.IsDamagedReturn && l.RepairSettledAt == null)
            .OrderByDescending(l => l.CheckedOutAt)
            .FirstOrDefaultAsync(cancellationToken);

        if (damagedLog != null)
        {
            damagedLog.SettleRepairInvoice(request.ActualRepairCostTzs, request.InvoiceRef);
        }

        // Settle the latest open maintenance incident in assets.asset_maintenance_incidents
        var openIncident = await _dbContext.AssetMaintenanceIncidents
            .Where(m => m.AssetItemId == asset.Id && m.Status != MaintenanceIncidentStatus.Repaired && m.Status != MaintenanceIncidentStatus.WrittenOff)
            .OrderByDescending(m => m.ReportedAt)
            .FirstOrDefaultAsync(cancellationToken);

        if (openIncident != null)
        {
            openIncident.Settle(request.ActualRepairCostTzs, request.InvoiceRef, request.SettledByUserId, request.Notes);
        }

        if (_glService != null && request.ActualRepairCostTzs > 0)
        {
            await _glService.PostAssetRepairExpenseAsync(
                asset.BusinessUnitId,
                $"{asset.Code}/{request.InvoiceRef}",
                request.ActualRepairCostTzs,
                request.SettledByUserId ?? Guid.Empty,
                cancellationToken);
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        // Audit Trail
        await _auditService.LogAsync(
            action: "REPAIR_INVOICE_SETTLED",
            category: "ASSETS",
            resource: "AssetItem",
            resourceId: asset.Id.ToString(),
            actorUserId: request.SettledByUserId,
            actorName: request.SettledByName ?? "Accountant/StoreKeeper",
            businessUnitId: asset.BusinessUnitId,
            businessUnitName: asset.BusinessUnitName,
            metadataJson: $"{{\"shortTag\":\"{asset.ShortTag}\",\"costTzs\":{request.ActualRepairCostTzs},\"invoiceRef\":\"{request.InvoiceRef}\"}}",
            cancellationToken: cancellationToken);

        return new SettleRepairInvoiceResponse(
            IsSuccess: true,
            Message: $"Repair of {asset.Name} ({asset.ShortTag}) settled at TZS {request.ActualRepairCostTzs:N0} (Inv #{request.InvoiceRef}). Asset restored to Available status.",
            ShortTag: asset.ShortTag,
            AssetName: asset.Name,
            RepairCostTzs: request.ActualRepairCostTzs,
            InvoiceRef: request.InvoiceRef,
            FinalStatus: asset.Status
        );
    }
}
