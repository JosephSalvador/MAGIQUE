using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
using Magique.Application.Features.ClientPortal;
using Magique.Application.Features.Invoices.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Invoices.Queries;

public record GetPagedInvoicesQuery(
    Guid ActorUserId,
    int Page = 1,
    int PageSize = 20,
    Guid? BusinessUnitId = null,
    InvoiceStatus? Status = null,
    DocumentType? DocumentType = null,
    string? Search = null,
    string? SortBy = null,
    string? SortDir = "desc"
) : IRequest<PagedResult<InvoiceDto>>;

public class GetPagedInvoicesQueryHandler : IRequestHandler<GetPagedInvoicesQuery, PagedResult<InvoiceDto>>
{
    private readonly IMagiqueDbContext _context;

    public GetPagedInvoicesQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<InvoiceDto>> Handle(GetPagedInvoicesQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new KeyNotFoundException("User not found.");

        var query = _context.Invoices
            .Where(i => !i.IsDeleted)
            .Include(i => i.ClientProfile)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .AsNoTracking();

        if (actor.Scope == UserScope.BusinessUnit)
        {
            query = query.Where(i => i.BusinessUnitId == actor.BusinessUnitId);
        }
        else if (request.BusinessUnitId.HasValue && request.BusinessUnitId.Value != Guid.Empty)
        {
            query = query.Where(i => i.BusinessUnitId == request.BusinessUnitId.Value);
        }

        if (request.Status.HasValue)
        {
            query = query.Where(i => i.Status == request.Status.Value);
        }

        if (request.DocumentType.HasValue)
        {
            query = query.Where(i => i.DocumentType == request.DocumentType.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var s = request.Search.Trim().ToLower();
            query = query.Where(i =>
                i.InvoiceNumber.ToLower().Contains(s) ||
                (i.ClientProfile != null && i.ClientProfile.Name.ToLower().Contains(s)) ||
                (i.WalkInClientName != null && i.WalkInClientName.ToLower().Contains(s)) ||
                (i.ClientPoNumber != null && i.ClientPoNumber.ToLower().Contains(s)));
        }

        var desc = !string.Equals(request.SortDir, "asc", StringComparison.OrdinalIgnoreCase);
        query = (request.SortBy?.Trim().ToLowerInvariant()) switch
        {
            "invoicenumber" or "number" => desc ? query.OrderByDescending(i => i.InvoiceNumber) : query.OrderBy(i => i.InvoiceNumber),
            "duedate" => desc ? query.OrderByDescending(i => i.DueDate) : query.OrderBy(i => i.DueDate),
            "amount" or "total" => desc ? query.OrderByDescending(i => i.PersistedGrandTotal) : query.OrderBy(i => i.PersistedGrandTotal),
            _ => desc ? query.OrderByDescending(i => i.CreatedAt) : query.OrderBy(i => i.CreatedAt),
        };

        return await query.ToPagedResultAsync(request.Page, request.PageSize, ClientPortalMapper.MapInvoiceDto, cancellationToken);
    }
}
