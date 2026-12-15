using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Audit.Queries;

public record EntityChangeAuditLogDto(
    Guid Id,
    DateTime Timestamp,
    string? CorrelationId,
    Guid? ActorUserId,
    string ActorEmployeeCode,
    string ActorName,
    Guid? BusinessUnitId,
    string Module,
    string EntityName,
    string EntityId,
    string Operation,
    string? ChangedColumns,
    string? OldValuesJson,
    string? NewValuesJson
);

public record GetPagedEntityChangeAuditLogsQuery(
    int Page = 1,
    int PageSize = 25,
    string? Module = null,
    string? Operation = null,
    Guid? BusinessUnitId = null,
    string? Search = null
) : IRequest<PagedResult<EntityChangeAuditLogDto>>;

public class GetPagedEntityChangeAuditLogsQueryHandler
    : IRequestHandler<GetPagedEntityChangeAuditLogsQuery, PagedResult<EntityChangeAuditLogDto>>
{
    private readonly IMagiqueDbContext _context;

    public GetPagedEntityChangeAuditLogsQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<EntityChangeAuditLogDto>> Handle(
        GetPagedEntityChangeAuditLogsQuery request,
        CancellationToken cancellationToken)
    {
        var page = Math.Max(1, request.Page);
        var pageSize = Math.Clamp(request.PageSize, 1, 100);

        var query = _context.EntityChangeAuditLogs.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(request.Module))
            query = query.Where(x => x.Module == request.Module);

        if (!string.IsNullOrWhiteSpace(request.Operation))
            query = query.Where(x => x.Operation == request.Operation);

        if (request.BusinessUnitId.HasValue)
            query = query.Where(x => x.BusinessUnitId == request.BusinessUnitId.Value);

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var term = request.Search.Trim().ToLower();
            query = query.Where(x =>
                x.EntityName.ToLower().Contains(term) ||
                x.ActorName.ToLower().Contains(term) ||
                x.ActorEmployeeCode.ToLower().Contains(term) ||
                (x.ChangedColumns != null && x.ChangedColumns.ToLower().Contains(term)) ||
                (x.NewValuesJson != null && x.NewValuesJson.ToLower().Contains(term)) ||
                (x.OldValuesJson != null && x.OldValuesJson.ToLower().Contains(term)) ||
                x.EntityId.ToLower().Contains(term));
        }

        var totalCount = await query.CountAsync(cancellationToken);
        var items = await query
            .OrderByDescending(x => x.Timestamp)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(x => new EntityChangeAuditLogDto(
                x.Id, x.Timestamp, x.CorrelationId, x.ActorUserId, x.ActorEmployeeCode, x.ActorName,
                x.BusinessUnitId, x.Module, x.EntityName, x.EntityId, x.Operation,
                x.ChangedColumns, x.OldValuesJson, x.NewValuesJson))
            .ToListAsync(cancellationToken);

        var totalPages = Math.Max(1, (int)Math.Ceiling(totalCount / (double)pageSize));
        return new PagedResult<EntityChangeAuditLogDto>(items, totalCount, page, pageSize, totalPages);
    }
}
