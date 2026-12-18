using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Commands;

public record SubmitFinanceRequestCommand(
    Guid ActorUserId,
    Guid BusinessUnitId,
    FinanceRequestType RequestType,
    string Title,
    string PlainCategory,
    decimal AmountTzs,
    string? Description = null,
    string? PayeeName = null,
    Guid? VendorId = null,
    string? AttachmentUrl = null,
    DateTime? ImprestDueDate = null
) : IRequest<Guid>;

public class SubmitFinanceRequestCommandHandler : IRequestHandler<SubmitFinanceRequestCommand, Guid>
{
    private readonly IMagiqueDbContext _context;
    private readonly ISystemSettingsProvider? _settings;
    private readonly ISecurityAuditService? _audit;

    public SubmitFinanceRequestCommandHandler(
        IMagiqueDbContext context,
        ISystemSettingsProvider? settings = null,
        ISecurityAuditService? audit = null)
    {
        _context = context;
        _settings = settings;
        _audit = audit;
    }

    public async Task<Guid> Handle(SubmitFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        if (request.AmountTzs <= 0)
            throw new ArgumentException("Amount must be greater than zero.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != request.BusinessUnitId)
            throw new UnauthorizedAccessException("Cannot submit requests for another Business Unit.");

        var bu = await _context.BusinessUnits.FindAsync(new object[] { request.BusinessUnitId }, cancellationToken)
            ?? throw new KeyNotFoundException("Business Unit not found.");

        if (request.RequestType == FinanceRequestType.ImprestAdvance)
        {
            var hasOverdueImprest = await _context.FinanceRequests.AnyAsync(
                r => r.RequesterUserId == actor.Id &&
                     r.RequestType == FinanceRequestType.ImprestAdvance &&
                     r.Status == FinanceRequestStatus.PendingRetirement &&
                     r.ImprestDueDate.HasValue &&
                     r.ImprestDueDate.Value < DateTime.UtcNow,
                cancellationToken);

            if (hasOverdueImprest)
                throw new InvalidOperationException("IMPREST HOLD: You have an overdue unretired cash advance. Please retire it with receipts before requesting another.");
        }

        var threshold = _settings != null
            ? await _settings.GetDecimalAsync("finance.voucher_final_approval_threshold_tzs", 500000m, bu.Id, cancellationToken)
            : 500000m;

        var prefix = request.RequestType switch
        {
            FinanceRequestType.PaymentVoucher => "PV",
            FinanceRequestType.ImprestAdvance => "IMP",
            FinanceRequestType.ExpenseClaim => "EXP",
            FinanceRequestType.PurchaseRequisition => "PR",
            FinanceRequestType.SalaryAdvance => "SAL",
            FinanceRequestType.BillingRequest => "BIL",
            _ => "REQ"
        };

        var count = await _context.FinanceRequests.CountAsync(r => r.BusinessUnitId == bu.Id, cancellationToken) + 1;
        var reqNumber = $"{prefix}-{bu.Code}-{DateTime.UtcNow:yyMM}-{count:D4}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}";

        var entity = new FinanceRequest
        {
            RequestNumber = reqNumber,
            RequestType = request.RequestType,
            Status = FinanceRequestStatus.Submitted,
            BusinessUnitId = bu.Id,
            DepartmentId = actor.DepartmentId,
            DepartmentName = actor.Department,
            RequesterUserId = actor.Id,
            RequesterName = actor.FullName,
            Title = request.Title.Trim(),
            PlainCategory = string.IsNullOrWhiteSpace(request.PlainCategory) ? "General Operations" : request.PlainCategory.Trim(),
            Description = request.Description,
            PayeeName = string.IsNullOrWhiteSpace(request.PayeeName) ? actor.FullName : request.PayeeName.Trim(),
            VendorId = request.VendorId,
            AmountTzs = request.AmountTzs,
            AttachmentUrl = request.AttachmentUrl,
            RequiresFinalApproval = request.AmountTzs > threshold,
            ImprestDueDate = request.RequestType == FinanceRequestType.ImprestAdvance
                ? (request.ImprestDueDate ?? DateTime.UtcNow.AddDays(7))
                : null
        };

        _context.FinanceRequests.Add(entity);
        await _context.SaveChangesAsync(cancellationToken);

        if (_audit != null)
        {
            await _audit.LogAsync(
                action: "FINANCE_REQUEST_SUBMITTED",
                category: "FINANCE",
                resource: "FinanceRequest",
                resourceId: entity.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: bu.Id,
                businessUnitName: bu.Name,
                isSuccess: true,
                metadataJson: $"{{\"RequestNumber\":\"{entity.RequestNumber}\",\"Type\":\"{entity.RequestType}\",\"AmountTzs\":{entity.AmountTzs}}}",
                cancellationToken: cancellationToken);
        }

        return entity.Id;
    }
}

public record ApproveDeptFinanceRequestCommand(
    Guid RequestId,
    Guid ActorUserId,
    bool Approve,
    string? RejectionReason = null,
    string? Pin = null
) : IRequest<bool>;

public class ApproveDeptFinanceRequestCommandHandler : IRequestHandler<ApproveDeptFinanceRequestCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ApproveDeptFinanceRequestCommandHandler(IMagiqueDbContext context, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(ApproveDeptFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        var entity = await _context.FinanceRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Finance request not found.");

        if (entity.Status != FinanceRequestStatus.Submitted)
            throw new InvalidOperationException("Only submitted requests can undergo department approval.");

        if (entity.RequesterUserId == request.ActorUserId)
            throw new InvalidOperationException("Maker-Checker control: You cannot approve your own financial request.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != entity.BusinessUnitId)
            throw new UnauthorizedAccessException("Not authorized for this Business Unit.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: actor.Id,
                pin: request.Pin,
                actionName: request.Approve ? "DEPT_APPROVE_FINANCE_REQUEST" : "DEPT_REJECT_FINANCE_REQUEST",
                category: "FINANCE",
                resource: "FinanceRequest",
                resourceId: entity.Id.ToString(),
                notes: $"Department {(request.Approve ? "approval" : "rejection")} on {entity.RequestNumber} ({entity.AmountTzs:N2} TZS)",
                cancellationToken: cancellationToken);
        }

        if (request.Approve)
        {
            entity.Status = FinanceRequestStatus.DeptApproved;
            entity.DeptApproverUserId = actor.Id;
            entity.DeptApprovedAt = DateTime.UtcNow;
        }
        else
        {
            entity.Status = FinanceRequestStatus.Rejected;
            entity.RejectedByUserId = actor.Id;
            entity.RejectionReason = string.IsNullOrWhiteSpace(request.RejectionReason) ? "Rejected by Department Head" : request.RejectionReason;
        }

        entity.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record VerifyAccountantFinanceRequestCommand(
    Guid RequestId,
    Guid ActorUserId,
    bool Approve,
    Guid? ChartOfAccountId = null,
    Guid? TaxCodeId = null,
    Guid? FinancialAccountId = null,
    string? RejectionReason = null,
    string? Pin = null
) : IRequest<bool>;

public class VerifyAccountantFinanceRequestCommandHandler : IRequestHandler<VerifyAccountantFinanceRequestCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public VerifyAccountantFinanceRequestCommandHandler(IMagiqueDbContext context, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(VerifyAccountantFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        var entity = await _context.FinanceRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Finance request not found.");

        if (entity.Status != FinanceRequestStatus.DeptApproved && entity.Status != FinanceRequestStatus.Submitted)
            throw new InvalidOperationException("Request is not in a verifiable state.");

        if (entity.RequesterUserId == request.ActorUserId)
            throw new InvalidOperationException("Maker-Checker control: You cannot verify your own financial request.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != entity.BusinessUnitId)
            throw new UnauthorizedAccessException("Not authorized for this Business Unit.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: actor.Id,
                pin: request.Pin,
                actionName: request.Approve ? "ACCOUNTANT_VERIFY_FINANCE_REQUEST" : "ACCOUNTANT_REJECT_FINANCE_REQUEST",
                category: "FINANCE",
                resource: "FinanceRequest",
                resourceId: entity.Id.ToString(),
                notes: $"Accountant {(request.Approve ? "verification" : "rejection")} on {entity.RequestNumber} ({entity.AmountTzs:N2} TZS)",
                cancellationToken: cancellationToken);
        }

        if (request.Approve)
        {
            entity.ChartOfAccountId = request.ChartOfAccountId ?? entity.ChartOfAccountId;
            entity.TaxCodeId = request.TaxCodeId ?? entity.TaxCodeId;
            entity.FinancialAccountId = request.FinancialAccountId ?? entity.FinancialAccountId;
            entity.AccountantVerifierUserId = actor.Id;
            entity.AccountantVerifiedAt = DateTime.UtcNow;
            entity.Status = entity.RequiresFinalApproval
                ? FinanceRequestStatus.AccountantVerified
                : FinanceRequestStatus.FinalApproved;
        }
        else
        {
            entity.Status = FinanceRequestStatus.Rejected;
            entity.RejectedByUserId = actor.Id;
            entity.RejectionReason = string.IsNullOrWhiteSpace(request.RejectionReason) ? "Rejected by Accountant" : request.RejectionReason;
        }

        entity.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record FinalApproveFinanceRequestCommand(
    Guid RequestId,
    Guid ActorUserId,
    bool Approve,
    string? Pin = null,
    string? RejectionReason = null
) : IRequest<bool>;

public class FinalApproveFinanceRequestCommandHandler : IRequestHandler<FinalApproveFinanceRequestCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public FinalApproveFinanceRequestCommandHandler(IMagiqueDbContext context, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(FinalApproveFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        var entity = await _context.FinanceRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Finance request not found.");

        if (entity.Status != FinanceRequestStatus.AccountantVerified)
            throw new InvalidOperationException("Request must be verified by an Accountant before final approval.");

        if (entity.RequesterUserId == request.ActorUserId)
            throw new InvalidOperationException("Maker-Checker control: You cannot final-approve your own request.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "FINAL_APPROVE_FINANCE_REQUEST",
                category: "FINANCE",
                resource: "FinanceRequest",
                resourceId: entity.Id.ToString(),
                notes: $"Final decision on {entity.RequestNumber} ({entity.AmountTzs:N2} TZS)",
                cancellationToken: cancellationToken);
        }

        if (request.Approve)
        {
            entity.Status = FinanceRequestStatus.FinalApproved;
            entity.FinalApproverUserId = request.ActorUserId;
            entity.FinalApprovedAt = DateTime.UtcNow;
        }
        else
        {
            entity.Status = FinanceRequestStatus.Rejected;
            entity.RejectedByUserId = request.ActorUserId;
            entity.RejectionReason = string.IsNullOrWhiteSpace(request.RejectionReason) ? "Rejected at Final Approval" : request.RejectionReason;
        }

        entity.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DisburseFinanceRequestCommand(
    Guid RequestId,
    Guid ActorUserId,
    string PaymentMethod,
    Guid? FinancialAccountId = null,
    string? PaymentReference = null,
    string? Pin = null
) : IRequest<bool>;

public class DisburseFinanceRequestCommandHandler : IRequestHandler<DisburseFinanceRequestCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;
    private readonly ISecurityAuditService? _audit;

    public DisburseFinanceRequestCommandHandler(
        IMagiqueDbContext context,
        IStepUpPinVerifier? pinVerifier = null,
        IGeneralLedgerService? glService = null,
        ISecurityAuditService? audit = null)
    {
        _context = context;
        _pinVerifier = pinVerifier;
        _glService = glService;
        _audit = audit;
    }

    public async Task<bool> Handle(DisburseFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        var entity = await _context.FinanceRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Finance request not found.");

        if (entity.Status != FinanceRequestStatus.FinalApproved)
            throw new InvalidOperationException("Only fully approved requests can be disbursed.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != entity.BusinessUnitId)
            throw new UnauthorizedAccessException("Not authorized for this Business Unit.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: actor.Id,
                pin: request.Pin,
                actionName: "DISBURSE_FINANCE_VOUCHER",
                category: "FINANCE",
                resource: "FinanceRequest",
                resourceId: entity.Id.ToString(),
                notes: $"Disburse {entity.AmountTzs:N2} TZS for {entity.RequestNumber} via {request.PaymentMethod}",
                cancellationToken: cancellationToken);
        }

        entity.PaymentMethod = request.PaymentMethod;
        entity.FinancialAccountId = request.FinancialAccountId ?? entity.FinancialAccountId;
        entity.PaymentReference = request.PaymentReference;
        entity.DisbursedByUserId = actor.Id;
        entity.DisbursedAt = DateTime.UtcNow;
        entity.Status = entity.RequestType == FinanceRequestType.ImprestAdvance
            ? FinanceRequestStatus.PendingRetirement
            : FinanceRequestStatus.Disbursed;
        entity.UpdatedAt = DateTime.UtcNow;

        if (_glService != null)
        {
            await _glService.PostFinanceRequestDisbursementAsync(entity, actor.Id, cancellationToken);
        }

        await _context.SaveChangesAsync(cancellationToken);

        if (_audit != null)
        {
            await _audit.LogAsync(
                action: "VOUCHER_DISBURSED",
                category: "FINANCE",
                resource: "FinanceRequest",
                resourceId: entity.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: entity.BusinessUnitId,
                businessUnitName: null,
                isSuccess: true,
                metadataJson: $"{{\"RequestNumber\":\"{entity.RequestNumber}\",\"AmountTzs\":{entity.AmountTzs},\"Method\":\"{request.PaymentMethod}\"}}",
                cancellationToken: cancellationToken);
        }

        return true;
    }
}

public record RetireImprestLineInput(string Description, decimal AmountTzs, string? ReceiptNumber = null, string? AttachmentUrl = null, Guid? ChartOfAccountId = null);

public record RetireImprestCommand(
    Guid RequestId,
    Guid ActorUserId,
    List<RetireImprestLineInput> Lines,
    decimal ReturnedCashTzs = 0m
) : IRequest<bool>;

public class RetireImprestCommandHandler : IRequestHandler<RetireImprestCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService? _glService;

    public RetireImprestCommandHandler(IMagiqueDbContext context, IGeneralLedgerService? glService = null)
    {
        _context = context;
        _glService = glService;
    }

    public async Task<bool> Handle(RetireImprestCommand request, CancellationToken cancellationToken)
    {
        var entity = await _context.FinanceRequests
            .Include(r => r.RetirementLines)
            .FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Imprest request not found.");

        if (entity.RequestType != FinanceRequestType.ImprestAdvance || entity.Status != FinanceRequestStatus.PendingRetirement)
            throw new InvalidOperationException("Only disbursed imprest advances pending retirement can be retired.");

        var receiptsTotal = request.Lines.Sum(l => l.AmountTzs);
        var accountedTotal = receiptsTotal + request.ReturnedCashTzs;
        if (Math.Abs(accountedTotal - entity.AmountTzs) > 0.01m)
            throw new InvalidOperationException($"Receipts ({receiptsTotal:N2}) + Returned Cash ({request.ReturnedCashTzs:N2}) must equal issued advance ({entity.AmountTzs:N2}).");

        foreach (var l in request.Lines)
        {
            var line = new ImprestRetirementLine
            {
                FinanceRequestId = entity.Id,
                Description = l.Description,
                ReceiptNumber = l.ReceiptNumber,
                AmountTzs = l.AmountTzs,
                AttachmentUrl = l.AttachmentUrl,
                ChartOfAccountId = l.ChartOfAccountId
            };
            entity.RetirementLines.Add(line);
            _context.ImprestRetirementLines.Add(line);
        }

        entity.RetiredAmountTzs = receiptsTotal;
        entity.ReturnedCashTzs = request.ReturnedCashTzs;
        entity.RetiredAt = DateTime.UtcNow;
        entity.Status = FinanceRequestStatus.Retired;
        entity.UpdatedAt = DateTime.UtcNow;

        if (_glService != null)
        {
            await _glService.PostImprestRetirementAsync(entity, request.ActorUserId, cancellationToken);
        }

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record CloseFiscalPeriodCommand(
    Guid FiscalPeriodId,
    Guid ActorUserId,
    string? Pin = null
) : IRequest<bool>;

public class CloseFiscalPeriodCommandHandler : IRequestHandler<CloseFiscalPeriodCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public CloseFiscalPeriodCommandHandler(IMagiqueDbContext context, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(CloseFiscalPeriodCommand request, CancellationToken cancellationToken)
    {
        var period = await _context.FiscalPeriods.FirstOrDefaultAsync(p => p.Id == request.FiscalPeriodId, cancellationToken)
            ?? throw new KeyNotFoundException("Fiscal period not found.");

        if (period.Status == FiscalPeriodStatus.Locked)
            throw new InvalidOperationException("Fiscal period is already locked.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "LOCK_FISCAL_PERIOD",
                category: "FINANCE",
                resource: "FiscalPeriod",
                resourceId: period.Id.ToString(),
                notes: $"Lock fiscal period {period.Name}",
                cancellationToken: cancellationToken);
        }

        period.Status = FiscalPeriodStatus.Locked;
        period.ClosedByUserId = request.ActorUserId;
        period.ClosedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record UpdateFinanceRequestCommand(
    Guid RequestId,
    Guid ActorUserId,
    string Title,
    string PlainCategory,
    decimal AmountTzs,
    string? Description = null,
    string? PayeeName = null,
    Guid? VendorId = null,
    string? AttachmentUrl = null,
    DateTime? ImprestDueDate = null
) : IRequest<bool>;

public class UpdateFinanceRequestCommandHandler : IRequestHandler<UpdateFinanceRequestCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly ISystemSettingsProvider? _settings;

    public UpdateFinanceRequestCommandHandler(IMagiqueDbContext context, ISystemSettingsProvider? settings = null)
    {
        _context = context;
        _settings = settings;
    }

    public async Task<bool> Handle(UpdateFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        if (request.AmountTzs <= 0)
            throw new ArgumentException("Amount must be greater than zero.");

        var entity = await _context.FinanceRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Finance request not found.");

        if (entity.RequesterUserId != request.ActorUserId)
            throw new UnauthorizedAccessException("Only the original requester can edit this financial request.");

        if (entity.Status != FinanceRequestStatus.Submitted)
            throw new InvalidOperationException("Only unapproved submitted requests can be edited.");

        var threshold = _settings != null
            ? await _settings.GetDecimalAsync("finance.voucher_final_approval_threshold_tzs", 500000m, entity.BusinessUnitId, cancellationToken)
            : 500000m;

        entity.Title = request.Title.Trim();
        entity.PlainCategory = string.IsNullOrWhiteSpace(request.PlainCategory) ? entity.PlainCategory : request.PlainCategory.Trim();
        entity.AmountTzs = request.AmountTzs;
        entity.Description = request.Description;
        entity.PayeeName = string.IsNullOrWhiteSpace(request.PayeeName) ? entity.PayeeName : request.PayeeName.Trim();
        entity.VendorId = request.VendorId;
        entity.AttachmentUrl = request.AttachmentUrl;
        entity.RequiresFinalApproval = request.AmountTzs > threshold;
        if (entity.RequestType == FinanceRequestType.ImprestAdvance && request.ImprestDueDate.HasValue)
            entity.ImprestDueDate = request.ImprestDueDate.Value;
        entity.UpdatedAt = DateTime.UtcNow;

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record CancelFinanceRequestCommand(
    Guid RequestId,
    Guid ActorUserId,
    string? Reason = null
) : IRequest<bool>;

public class CancelFinanceRequestCommandHandler : IRequestHandler<CancelFinanceRequestCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public CancelFinanceRequestCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(CancelFinanceRequestCommand request, CancellationToken cancellationToken)
    {
        var entity = await _context.FinanceRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Finance request not found.");

        if (entity.RequesterUserId != request.ActorUserId)
            throw new UnauthorizedAccessException("Only the original requester can cancel this financial request.");

        if (entity.Status != FinanceRequestStatus.Submitted)
            throw new InvalidOperationException("Only submitted requests that have not been approved can be cancelled.");

        entity.Status = FinanceRequestStatus.Cancelled;
        entity.RejectionReason = string.IsNullOrWhiteSpace(request.Reason) ? "Cancelled by requester" : request.Reason.Trim();
        entity.UpdatedAt = DateTime.UtcNow;

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}
