using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Commands;

// ── Treasury: Internal Cash Transfer & Bank Reconciliation ─────────────────────

public record CreateCashTransferCommand(
    Guid ActorUserId,
    Guid BusinessUnitId,
    Guid FromFinancialAccountId,
    Guid ToFinancialAccountId,
    decimal AmountTzs,
    string? ReferenceNote = null,
    string? Pin = null
) : IRequest<Guid>;

public class CreateCashTransferCommandHandler : IRequestHandler<CreateCashTransferCommand, Guid>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService _glService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public CreateCashTransferCommandHandler(IMagiqueDbContext context, IGeneralLedgerService glService, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _glService = glService;
        _pinVerifier = pinVerifier;
    }

    public async Task<Guid> Handle(CreateCashTransferCommand request, CancellationToken cancellationToken)
    {
        if (request.AmountTzs <= 0) throw new ArgumentException("Transfer amount must be positive.");
        if (request.FromFinancialAccountId == request.ToFinancialAccountId) throw new ArgumentException("Source and destination accounts must differ.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(request.ActorUserId, request.Pin, "CASH_TRANSFER", "FINANCE", "CashTransfer", "",
                $"Internal transfer {request.AmountTzs:N2} TZS", cancellationToken: cancellationToken);
        }

        var count = await _context.CashTransfers.CountAsync(t => t.BusinessUnitId == request.BusinessUnitId, cancellationToken) + 1;
        var transfer = new CashTransfer
        {
            BusinessUnitId = request.BusinessUnitId,
            TransferNumber = $"TRF-{DateTime.UtcNow:yyMM}-{count:D4}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
            FromFinancialAccountId = request.FromFinancialAccountId,
            ToFinancialAccountId = request.ToFinancialAccountId,
            AmountTzs = request.AmountTzs,
            ReferenceNote = request.ReferenceNote,
            CreatedByUserId = request.ActorUserId
        };

        _context.CashTransfers.Add(transfer);
        await _glService.PostCashTransferAsync(transfer, request.ActorUserId, cancellationToken);
        await _context.SaveChangesAsync(cancellationToken);
        return transfer.Id;
    }
}

public record BankReconciliationLineInput(DateTime TransactionDate, string Description, decimal AmountTzs, string? Reference = null);

public record CreateBankReconciliationCommand(
    Guid ActorUserId,
    Guid BusinessUnitId,
    Guid FinancialAccountId,
    decimal StatementClosingBalanceTzs,
    List<BankReconciliationLineInput> Lines,
    string? Notes = null
) : IRequest<Guid>;

public class CreateBankReconciliationCommandHandler : IRequestHandler<CreateBankReconciliationCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public CreateBankReconciliationCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(CreateBankReconciliationCommand request, CancellationToken cancellationToken)
    {
        var account = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == request.FinancialAccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Financial account not found.");

        var variance = request.StatementClosingBalanceTzs - account.CurrentBalanceTzs;
        var rec = new BankReconciliation
        {
            BusinessUnitId = request.BusinessUnitId,
            FinancialAccountId = request.FinancialAccountId,
            StatementClosingBalanceTzs = request.StatementClosingBalanceTzs,
            BookBalanceTzs = account.CurrentBalanceTzs,
            VarianceTzs = variance,
            Status = Math.Abs(variance) < 0.01m ? ReconciliationStatus.Reconciled : ReconciliationStatus.InProgress,
            ReconciledByUserId = Math.Abs(variance) < 0.01m ? request.ActorUserId : null,
            ReconciledAt = Math.Abs(variance) < 0.01m ? DateTime.UtcNow : null,
            Notes = request.Notes
        };

        foreach (var l in request.Lines)
        {
            var matchedPayment = await _context.PaymentRecords.FirstOrDefaultAsync(
                p => !p.IsVoided && (l.Reference != null && p.ExternalReference == l.Reference || Math.Abs(p.Amount - l.AmountTzs) < 0.01m),
                cancellationToken);

            var line = new BankReconciliationLine
            {
                BankReconciliationId = rec.Id,
                TransactionDate = l.TransactionDate,
                Description = l.Description,
                Reference = l.Reference,
                AmountTzs = l.AmountTzs,
                IsMatched = matchedPayment != null,
                MatchedEntityType = matchedPayment != null ? "PaymentRecord" : null,
                MatchedEntityId = matchedPayment?.Id
            };
            rec.Lines.Add(line);
        }

        _context.BankReconciliations.Add(rec);
        await _context.SaveChangesAsync(cancellationToken);
        return rec.Id;
    }
}

// ── Accounts Payable: Purchase Orders, Vendor Bills & Vendor Payments ──────────

public record VendorBillLineInput(string Description, int Quantity, decimal UnitCostTzs, bool ApplyInputVat = true, decimal WhtRatePercent = 0m, Guid? ChartOfAccountId = null);

public record CreateVendorBillCommand(
    Guid ActorUserId,
    Guid BusinessUnitId,
    Guid VendorId,
    List<VendorBillLineInput> Lines,
    DateTime? DueDate = null,
    Guid? PurchaseOrderId = null,
    string? Notes = null
) : IRequest<Guid>;

public class CreateVendorBillCommandHandler : IRequestHandler<CreateVendorBillCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public CreateVendorBillCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(CreateVendorBillCommand request, CancellationToken cancellationToken)
    {
        if (request.Lines.Count == 0) throw new ArgumentException("Vendor bill must have at least one line.");

        var count = await _context.VendorBills.CountAsync(b => b.BusinessUnitId == request.BusinessUnitId, cancellationToken) + 1;
        var bill = new VendorBill
        {
            BusinessUnitId = request.BusinessUnitId,
            BillNumber = $"BILL-{DateTime.UtcNow:yyMM}-{count:D4}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
            VendorId = request.VendorId,
            PurchaseOrderId = request.PurchaseOrderId,
            DueDate = request.DueDate ?? DateTime.UtcNow.AddDays(30),
            Status = VendorBillStatus.Draft,
            CreatedByUserId = request.ActorUserId,
            Notes = request.Notes
        };

        foreach (var l in request.Lines)
        {
            bill.Lines.Add(new VendorBillLine
            {
                VendorBillId = bill.Id,
                Description = l.Description,
                Quantity = l.Quantity,
                UnitCostTzs = l.UnitCostTzs,
                ApplyInputVat = l.ApplyInputVat,
                WhtRatePercent = l.WhtRatePercent,
                ChartOfAccountId = l.ChartOfAccountId
            });
        }

        bill.SubtotalTzs = bill.Lines.Sum(x => x.SubtotalTzs);
        bill.InputVatTzs = bill.Lines.Sum(x => x.VatTzs);
        bill.WhtTzs = bill.Lines.Sum(x => x.WhtTzs);
        bill.GrandTotalTzs = bill.SubtotalTzs + bill.InputVatTzs;

        _context.VendorBills.Add(bill);
        await _context.SaveChangesAsync(cancellationToken);
        return bill.Id;
    }
}

public record ApproveVendorBillCommand(Guid BillId, Guid ActorUserId, string? Pin = null) : IRequest<bool>;

public class ApproveVendorBillCommandHandler : IRequestHandler<ApproveVendorBillCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService _glService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ApproveVendorBillCommandHandler(IMagiqueDbContext context, IGeneralLedgerService glService, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _glService = glService;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(ApproveVendorBillCommand request, CancellationToken cancellationToken)
    {
        var bill = await _context.VendorBills.Include(b => b.Lines).FirstOrDefaultAsync(b => b.Id == request.BillId, cancellationToken)
            ?? throw new KeyNotFoundException("Vendor bill not found.");

        if (bill.Status != VendorBillStatus.Draft) throw new InvalidOperationException("Only draft bills can be approved.");
        if (bill.CreatedByUserId == request.ActorUserId) throw new InvalidOperationException("Maker-Checker control: Cannot approve your own vendor bill.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(request.ActorUserId, request.Pin, "APPROVE_VENDOR_BILL", "FINANCE", "VendorBill", bill.Id.ToString(),
                $"Approve Vendor Bill {bill.BillNumber}", cancellationToken: cancellationToken);
        }

        bill.Status = VendorBillStatus.Approved;
        bill.ApprovedByUserId = request.ActorUserId;
        await _glService.PostVendorBillAsync(bill, request.ActorUserId, cancellationToken);
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record PayVendorBillCommand(
    Guid BillId,
    Guid ActorUserId,
    decimal AmountTzs,
    string PaymentMethod,
    Guid? FinancialAccountId = null,
    string? Reference = null,
    string? Pin = null
) : IRequest<bool>;

public class PayVendorBillCommandHandler : IRequestHandler<PayVendorBillCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService _glService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public PayVendorBillCommandHandler(IMagiqueDbContext context, IGeneralLedgerService glService, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _glService = glService;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(PayVendorBillCommand request, CancellationToken cancellationToken)
    {
        if (request.AmountTzs <= 0) throw new ArgumentException("Payment amount must be positive.");
        var bill = await _context.VendorBills.Include(b => b.Payments).FirstOrDefaultAsync(b => b.Id == request.BillId, cancellationToken)
            ?? throw new KeyNotFoundException("Vendor bill not found.");

        if (bill.Status is VendorBillStatus.Draft or VendorBillStatus.Cancelled)
            throw new InvalidOperationException("Vendor bill must be approved before payment.");
        if (request.AmountTzs > bill.BalanceDueTzs + 0.01m)
            throw new InvalidOperationException($"Payment ({request.AmountTzs:N2}) exceeds bill balance due ({bill.BalanceDueTzs:N2}).");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(request.ActorUserId, request.Pin, "PAY_VENDOR_BILL", "FINANCE", "VendorBill", bill.Id.ToString(),
                $"Pay {request.AmountTzs:N2} TZS for {bill.BillNumber}", cancellationToken: cancellationToken);
        }

        var payment = new VendorPayment
        {
            BusinessUnitId = bill.BusinessUnitId,
            VendorBillId = bill.Id,
            FinancialAccountId = request.FinancialAccountId,
            AmountTzs = request.AmountTzs,
            PaymentMethod = request.PaymentMethod,
            Reference = request.Reference,
            PaidByUserId = request.ActorUserId
        };

        _context.VendorPayments.Add(payment);
        bill.AmountPaidTzs += request.AmountTzs;
        bill.Status = bill.BalanceDueTzs <= 0.01m ? VendorBillStatus.Paid : VendorBillStatus.PartiallyPaid;

        await _glService.PostVendorPaymentAsync(bill, payment, request.ActorUserId, cancellationToken);
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// ── Phase 3: Asset Depreciation & Bar Inventory COGS -> GL ─────────────────────

public record RunMonthlyDepreciationToGlCommand(Guid ActorUserId, Guid BusinessUnitId, int Year, int Month) : IRequest<decimal>;

public class RunMonthlyDepreciationToGlCommandHandler : IRequestHandler<RunMonthlyDepreciationToGlCommand, decimal>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService _glService;

    public RunMonthlyDepreciationToGlCommandHandler(IMagiqueDbContext context, IGeneralLedgerService glService)
    {
        _context = context;
        _glService = glService;
    }

    public async Task<decimal> Handle(RunMonthlyDepreciationToGlCommand request, CancellationToken cancellationToken)
    {
        var assets = await _context.Assets
            .Where(a => a.BusinessUnitId == request.BusinessUnitId && a.ValueTzs > 0 && a.UsefulLifeMonths > 0)
            .ToListAsync(cancellationToken);

        decimal totalMonthlyDep = 0m;
        foreach (var asset in assets)
        {
            var exists = await _context.AssetDepreciationLedgers.AnyAsync(
                l => l.AssetItemId == asset.Id && l.PeriodYear == request.Year && l.PeriodMonth == request.Month, cancellationToken);
            if (exists) continue;

            var depreciableBase = Math.Max(0m, asset.ValueTzs - asset.SalvageValueTzs);
            var monthlyDep = Math.Round(depreciableBase / asset.UsefulLifeMonths, 2, MidpointRounding.AwayFromZero);
            if (monthlyDep <= 0) continue;

            var opening = asset.CurrentBookValueTzs > 0 ? asset.CurrentBookValueTzs : asset.ValueTzs;
            var actualDep = Math.Min(monthlyDep, Math.Max(0m, opening - asset.SalvageValueTzs));
            if (actualDep <= 0) continue;

            var closing = opening - actualDep;
            asset.CurrentBookValueTzs = closing;
            asset.AccumulatedDepreciationTzs += actualDep;
            totalMonthlyDep += actualDep;

            _context.AssetDepreciationLedgers.Add(new AssetDepreciationLedger
            {
                AssetItemId = asset.Id,
                PeriodYear = request.Year,
                PeriodMonth = request.Month,
                OpeningBookValueTzs = opening,
                DepreciationAmountTzs = actualDep,
                ClosingBookValueTzs = closing
            });
        }

        if (totalMonthlyDep > 0)
        {
            await _glService.PostDepreciationRunAsync(request.BusinessUnitId, request.Year, request.Month, totalMonthlyDep, request.ActorUserId, cancellationToken);
            await _context.SaveChangesAsync(cancellationToken);
        }

        return totalMonthlyDep;
    }
}

public record PostBarInventoryToGlCommand(Guid ActorUserId, Guid BusinessUnitId, string Reference, decimal AmountTzs, bool IsPurchaseReceipt) : IRequest<Guid?>;

public class PostBarInventoryToGlCommandHandler : IRequestHandler<PostBarInventoryToGlCommand, Guid?>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService _glService;

    public PostBarInventoryToGlCommandHandler(IMagiqueDbContext context, IGeneralLedgerService glService)
    {
        _context = context;
        _glService = glService;
    }

    public async Task<Guid?> Handle(PostBarInventoryToGlCommand request, CancellationToken cancellationToken)
    {
        var entry = await _glService.PostInventoryCogsAsync(request.BusinessUnitId, request.Reference, request.AmountTzs, request.IsPurchaseReceipt, request.ActorUserId, cancellationToken);
        await _context.SaveChangesAsync(cancellationToken);
        return entry?.Id;
    }
}

// ── Missing CRUD: Vendor Bill Draft Update/Cancel & Bank Reconciliation Update/Delete ──

public record UpdateVendorBillCommand(
    Guid BillId,
    Guid ActorUserId,
    Guid VendorId,
    List<VendorBillLineInput> Lines,
    DateTime? DueDate = null,
    string? Notes = null
) : IRequest<bool>;

public class UpdateVendorBillCommandHandler : IRequestHandler<UpdateVendorBillCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public UpdateVendorBillCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(UpdateVendorBillCommand request, CancellationToken cancellationToken)
    {
        if (request.Lines.Count == 0)
            throw new ArgumentException("Vendor bill must have at least one line.");

        var bill = await _context.VendorBills
            .Include(b => b.Lines)
            .FirstOrDefaultAsync(b => b.Id == request.BillId, cancellationToken)
            ?? throw new KeyNotFoundException("Vendor bill not found.");

        if (bill.Status != VendorBillStatus.Draft)
            throw new InvalidOperationException("Only draft vendor bills can be updated.");

        bill.VendorId = request.VendorId;
        if (request.DueDate.HasValue) bill.DueDate = request.DueDate.Value;
        bill.Notes = request.Notes;

        _context.VendorBillLines.RemoveRange(bill.Lines);
        bill.Lines.Clear();
        foreach (var l in request.Lines)
        {
            var line = new VendorBillLine
            {
                VendorBillId = bill.Id,
                Description = l.Description,
                Quantity = l.Quantity,
                UnitCostTzs = l.UnitCostTzs,
                ApplyInputVat = l.ApplyInputVat,
                WhtRatePercent = l.WhtRatePercent,
                ChartOfAccountId = l.ChartOfAccountId
            };
            bill.Lines.Add(line);
            _context.VendorBillLines.Add(line);
        }

        bill.SubtotalTzs = bill.Lines.Sum(x => x.SubtotalTzs);
        bill.InputVatTzs = bill.Lines.Sum(x => x.VatTzs);
        bill.WhtTzs = bill.Lines.Sum(x => x.WhtTzs);
        bill.GrandTotalTzs = bill.SubtotalTzs + bill.InputVatTzs;

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record CancelVendorBillCommand(Guid BillId, Guid ActorUserId, string? Reason = null) : IRequest<bool>;

public class CancelVendorBillCommandHandler : IRequestHandler<CancelVendorBillCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public CancelVendorBillCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(CancelVendorBillCommand request, CancellationToken cancellationToken)
    {
        var bill = await _context.VendorBills.FirstOrDefaultAsync(b => b.Id == request.BillId, cancellationToken)
            ?? throw new KeyNotFoundException("Vendor bill not found.");

        if (bill.Status != VendorBillStatus.Draft)
            throw new InvalidOperationException("Only draft vendor bills can be cancelled. Approved or paid bills are immutable in the General Ledger.");

        bill.Status = VendorBillStatus.Cancelled;
        if (!string.IsNullOrWhiteSpace(request.Reason))
            bill.Notes = string.IsNullOrWhiteSpace(bill.Notes) ? $"Cancelled: {request.Reason}" : $"{bill.Notes} | Cancelled: {request.Reason}";

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record UpdateBankReconciliationCommand(
    Guid ReconciliationId,
    Guid ActorUserId,
    decimal StatementClosingBalanceTzs,
    List<BankReconciliationLineInput> Lines,
    string? Notes = null
) : IRequest<bool>;

public class UpdateBankReconciliationCommandHandler : IRequestHandler<UpdateBankReconciliationCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public UpdateBankReconciliationCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(UpdateBankReconciliationCommand request, CancellationToken cancellationToken)
    {
        var rec = await _context.BankReconciliations
            .Include(r => r.Lines)
            .FirstOrDefaultAsync(r => r.Id == request.ReconciliationId, cancellationToken)
            ?? throw new KeyNotFoundException("Bank reconciliation not found.");

        if (rec.Status == ReconciliationStatus.Reconciled)
            throw new InvalidOperationException("Completed bank reconciliations cannot be modified.");

        var account = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == rec.FinancialAccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Financial account not found.");

        rec.StatementClosingBalanceTzs = request.StatementClosingBalanceTzs;
        rec.BookBalanceTzs = account.CurrentBalanceTzs;
        rec.VarianceTzs = request.StatementClosingBalanceTzs - account.CurrentBalanceTzs;
        rec.Notes = request.Notes;

        if (Math.Abs(rec.VarianceTzs) < 0.01m)
        {
            rec.Status = ReconciliationStatus.Reconciled;
            rec.ReconciledByUserId = request.ActorUserId;
            rec.ReconciledAt = DateTime.UtcNow;
        }

        _context.BankReconciliationLines.RemoveRange(rec.Lines);
        rec.Lines.Clear();
        foreach (var l in request.Lines)
        {
            var matchedPayment = await _context.PaymentRecords.FirstOrDefaultAsync(
                p => !p.IsVoided && (l.Reference != null && p.ExternalReference == l.Reference || Math.Abs(p.Amount - l.AmountTzs) < 0.01m),
                cancellationToken);

            var line = new BankReconciliationLine
            {
                BankReconciliationId = rec.Id,
                TransactionDate = l.TransactionDate,
                Description = l.Description,
                Reference = l.Reference,
                AmountTzs = l.AmountTzs,
                IsMatched = matchedPayment != null,
                MatchedEntityType = matchedPayment != null ? "PaymentRecord" : null,
                MatchedEntityId = matchedPayment?.Id
            };
            rec.Lines.Add(line);
            _context.BankReconciliationLines.Add(line);
        }

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DeleteBankReconciliationCommand(Guid ReconciliationId) : IRequest<bool>;

public class DeleteBankReconciliationCommandHandler : IRequestHandler<DeleteBankReconciliationCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public DeleteBankReconciliationCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(DeleteBankReconciliationCommand request, CancellationToken cancellationToken)
    {
        var rec = await _context.BankReconciliations
            .Include(r => r.Lines)
            .FirstOrDefaultAsync(r => r.Id == request.ReconciliationId, cancellationToken)
            ?? throw new KeyNotFoundException("Bank reconciliation not found.");

        if (rec.Status == ReconciliationStatus.Reconciled)
            throw new InvalidOperationException("Completed bank reconciliations cannot be deleted.");

        _context.BankReconciliations.Remove(rec);
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}
