using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Invoices.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Invoices.Queries;

public record GetInvoicesByBusinessUnitQuery(Guid ActorUserId, Guid? BusinessUnitId) : IRequest<List<InvoiceDto>>;

public class GetInvoicesByBusinessUnitQueryHandler : IRequestHandler<GetInvoicesByBusinessUnitQuery, List<InvoiceDto>>
{
    private readonly IMagiqueDbContext _context;

    public GetInvoicesByBusinessUnitQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<List<InvoiceDto>> Handle(GetInvoicesByBusinessUnitQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new Exception("User not found.");

        var query = _context.Invoices
            .Where(i => !i.IsDeleted)
            .Include(i => i.ClientProfile)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .AsNoTracking();

        if (actor.Scope == UserScope.BusinessUnit)
        {
            // Restrict to their own BU
            query = query.Where(i => i.BusinessUnitId == actor.BusinessUnitId);
        }
        else if (request.BusinessUnitId.HasValue)
        {
            // Global user filtering by specific BU
            query = query.Where(i => i.BusinessUnitId == request.BusinessUnitId.Value);
        }

        var invoices = await query.OrderByDescending(i => i.CreatedAt).ToListAsync(cancellationToken);

        return invoices.Select(i => new InvoiceDto(
            Id: i.Id,
            InvoiceNumber: i.InvoiceNumber,
            BusinessUnitId: i.BusinessUnitId,
            DocumentType: i.DocumentType.ToString(),
            Status: i.Status.ToString(),
            ClientDisplayName: i.ClientProfile?.Name ?? i.WalkInClientName ?? "Unknown",
            CurrencyCode: i.CurrencyCode,
            ExchangeRate: i.ExchangeRate,
            ClientPoNumber: i.ClientPoNumber,
            IssueDate: i.IssueDate,
            DueDate: i.DueDate,
            GrandTotal: i.GrandTotal,
            BalanceDue: i.BalanceDue,
            IsOverdue: i.BalanceDue > 0 &&
                DateTime.UtcNow > i.DueDate &&
                i.Status != InvoiceStatus.Draft &&
                i.Status != InvoiceStatus.ProForma &&
                i.Status != InvoiceStatus.Cancelled &&
                i.DocumentType != DocumentType.Quotation &&
                i.DocumentType != DocumentType.DeliveryNote &&
                i.DocumentType != DocumentType.CreditNote &&
                i.DocumentType != DocumentType.Receipt,
            Items: i.Items.Select(item => new InvoiceLineItemDto(
                Id: item.Id,
                Description: item.Description,
                Quantity: item.Quantity,
                UnitPrice: item.UnitPrice,
                ApplyVat: item.ApplyVat,
                Discount: item.Discount,
                DiscountPercentage: item.DiscountPercentage,
                IsDiscountPercentage: item.IsDiscountPercentage,
                Subtotal: item.Subtotal,
                VatAmount: item.VatAmount,
                Total: item.Total
            )).ToList(),
            Payments: i.Payments.Where(p => !p.IsVoided).Select(p => new PaymentRecordDto(
                Id: p.Id,
                Amount: p.Amount,
                PaymentDate: p.PaymentDate,
                PaymentMethod: p.PaymentMethod,
                ReferenceNote: p.ReferenceNote
            )).ToList(),
            ClientProfileId: i.ClientProfileId,
            WalkInClientTin: i.WalkInClientTin,
            WalkInClientAddress: i.WalkInClientAddress,
            Notes: i.Notes,
            ParentInvoiceId: i.ParentInvoiceId,
            Subtotal: i.TotalSubtotal,
            TotalVat: i.TotalVat,
            AmountPaid: i.AmountPaid
        )).ToList();
    }
}
