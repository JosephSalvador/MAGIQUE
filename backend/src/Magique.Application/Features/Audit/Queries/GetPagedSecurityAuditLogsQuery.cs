using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
using Magique.Application.Features.Audit.DTOs;

namespace Magique.Application.Features.Audit.Queries;

public record GetPagedSecurityAuditLogsQuery(
    int Page = 1,
    int PageSize = 20,
    string? Category = null,
    string? Action = null,
    Guid? BusinessUnitId = null,
    bool? IsSuccess = null,
    string? Search = null
) : IRequest<PagedResult<SecurityAuditLogDto>>;

public class GetPagedSecurityAuditLogsQueryHandler : IRequestHandler<GetPagedSecurityAuditLogsQuery, PagedResult<SecurityAuditLogDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetPagedSecurityAuditLogsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<PagedResult<SecurityAuditLogDto>> Handle(GetPagedSecurityAuditLogsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.SecurityAuditLogs.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            var cat = request.Category.Trim().ToLower();
            query = query.Where(l => l.Category.ToLower() == cat);
        }

        if (!string.IsNullOrWhiteSpace(request.Action))
        {
            var act = request.Action.Trim().ToLower();
            query = query.Where(l => l.Action.ToLower() == act);
        }

        if (request.BusinessUnitId.HasValue)
        {
            query = query.Where(l => l.BusinessUnitId == request.BusinessUnitId.Value);
        }

        if (request.IsSuccess.HasValue)
        {
            query = query.Where(l => l.IsSuccess == request.IsSuccess.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var s = request.Search.Trim().ToLower();
            query = query.Where(l =>
                l.Action.ToLower().Contains(s) ||
                (l.ActorName != null && l.ActorName.ToLower().Contains(s)) ||
                (l.ActorEmployeeCode != null && l.ActorEmployeeCode.ToLower().Contains(s)) ||
                l.Resource.ToLower().Contains(s));
        }

        query = query.OrderByDescending(l => l.Timestamp);

        return await query.ToPagedResultAsync(
            request.Page,
            request.PageSize,
            l => new SecurityAuditLogDto(
                l.Id,
                l.Timestamp,
                l.ActorUserId,
                l.ActorEmployeeCode,
                l.ActorName,
                l.Action,
                l.Category,
                l.Resource,
                l.ResourceId,
                l.BusinessUnitId,
                l.BusinessUnitName,
                l.IpAddress,
                l.UserAgent,
                l.IsSuccess,
                l.FailureReason,
                l.MetadataJson
            ),
            cancellationToken);
    }
}
