using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Audit.DTOs;

namespace Magique.Application.Features.Audit.Queries;

public record GetSecurityAuditLogsQuery(
    string? Category = null,
    string? Action = null,
    Guid? BusinessUnitId = null,
    bool? IsSuccess = null,
    int Limit = 100
) : IRequest<List<SecurityAuditLogDto>>;

public class GetSecurityAuditLogsQueryHandler : IRequestHandler<GetSecurityAuditLogsQuery, List<SecurityAuditLogDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetSecurityAuditLogsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<SecurityAuditLogDto>> Handle(GetSecurityAuditLogsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.SecurityAuditLogs.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            query = query.Where(l => l.Category.ToLower() == request.Category.ToLower());
        }

        if (!string.IsNullOrWhiteSpace(request.Action))
        {
            query = query.Where(l => l.Action.ToLower() == request.Action.ToLower());
        }

        if (request.BusinessUnitId.HasValue)
        {
            query = query.Where(l => l.BusinessUnitId == request.BusinessUnitId.Value);
        }

        if (request.IsSuccess.HasValue)
        {
            query = query.Where(l => l.IsSuccess == request.IsSuccess.Value);
        }

        var logs = await query
            .OrderByDescending(l => l.Timestamp)
            .Take(request.Limit.Clamp(1, 500))
            .ToListAsync(cancellationToken);

        return logs.Select(l => new SecurityAuditLogDto(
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
        )).ToList();
    }
}

public static class MathExtensions
{
    public static int Clamp(this int val, int min, int max)
    {
        if (val < min) return min;
        if (val > max) return max;
        return val;
    }
}
