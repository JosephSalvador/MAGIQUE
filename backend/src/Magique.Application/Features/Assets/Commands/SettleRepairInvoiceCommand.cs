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
    string? SettledByName = null
) : IRequest<SettleRepairInvoiceResponse>;

public class SettleRepairInvoiceCommandHandler : IRequestHandler<SettleRepairInvoiceCommand, SettleRepairInvoiceResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public SettleRepairInvoiceCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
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
