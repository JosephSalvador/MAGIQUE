using MediatR;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Commands;

public record RegisterPaymentCommand(
    Guid InvoiceId,
    Guid ActorUserId,
    decimal Amount,
    string PaymentMethod,
    string? ReferenceNote
) : IRequest<bool>;

public class RegisterPaymentCommandHandler : IRequestHandler<RegisterPaymentCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public RegisterPaymentCommandHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<bool> Handle(RegisterPaymentCommand request, CancellationToken cancellationToken)
    {
        var invoice = await _context.Invoices
            .Include(i => i.Payments)
            .Include(i => i.Items) // Needed for GrandTotal calculation
            .FirstOrDefaultAsync(i => i.Id == request.InvoiceId, cancellationToken);

        if (invoice == null) throw new Exception("Invoice not found.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new Exception("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != invoice.BusinessUnitId)
        {
            throw new UnauthorizedAccessException("You are not authorized to modify invoices for this Business Unit.");
        }

        if (invoice.BalanceDue < request.Amount)
        {
            throw new InvalidOperationException("Payment amount exceeds balance due.");
        }

        var payment = new PaymentRecord
        {
            InvoiceId = invoice.Id,
            Amount = request.Amount,
            PaymentMethod = request.PaymentMethod,
            ReferenceNote = request.ReferenceNote,
            CreatedBy = actor.Id.ToString()
        };

        invoice.RegisterPayment(payment);

        _context.SecurityAuditLogs.Add(new SecurityAuditLog
        {
            ActorUserId = actor.Id,
            ActorName = actor.FullName ?? "Unknown",
            ActorEmployeeCode = actor.EmployeeCode ?? "SYS",
            Action = "PAYMENT_REGISTERED",
            Category = "FINANCE",
            Resource = "Invoice",
            ResourceId = invoice.Id.ToString(),
            BusinessUnitId = invoice.BusinessUnitId,
            BusinessUnitName = "Payment Recorded",
            IsSuccess = true,
            IpAddress = "127.0.0.1"
        });

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}
