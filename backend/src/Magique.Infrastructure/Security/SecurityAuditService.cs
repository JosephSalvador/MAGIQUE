using System.Text.Json;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace Magique.Infrastructure.Security;

public class SecurityAuditService : ISecurityAuditService
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IHttpContextAccessor _httpContextAccessor;
    private readonly ILogger<SecurityAuditService> _logger;

    public SecurityAuditService(
        IMagiqueDbContext dbContext,
        IHttpContextAccessor httpContextAccessor,
        ILogger<SecurityAuditService> logger)
    {
        _dbContext = dbContext;
        _httpContextAccessor = httpContextAccessor;
        _logger = logger;
    }

    public async Task LogAsync(
        string action,
        string category,
        string resource,
        string? resourceId = null,
        Guid? actorUserId = null,
        string? actorEmployeeCode = null,
        string? actorName = null,
        Guid? businessUnitId = null,
        string? businessUnitName = null,
        bool isSuccess = true,
        string? failureReason = null,
        string? metadataJson = null,
        CancellationToken cancellationToken = default)
    {
        try
        {
            var httpContext = _httpContextAccessor.HttpContext;
            var ipAddress = httpContext?.Connection?.RemoteIpAddress?.ToString() ?? "Unknown";
            var userAgent = httpContext?.Request?.Headers["User-Agent"].ToString() ?? "Unknown";

            // Cryptographic Hash Chain Computation
            var lastEntry = await _dbContext.SecurityAuditLogs
                .OrderByDescending(a => a.SequenceNumber)
                .Select(a => new { a.SequenceNumber, a.CurrentHash })
                .FirstOrDefaultAsync(cancellationToken);

            long nextSeq = (lastEntry?.SequenceNumber ?? 0) + 1;
            string prevHash = lastEntry?.CurrentHash ?? SecurityAuditLog.GenesisHash;
            var timestamp = DateTime.UtcNow;

            string currentHash = SecurityAuditLog.ComputeHash(
                nextSeq,
                prevHash,
                timestamp,
                action,
                category,
                actorEmployeeCode,
                resource,
                resourceId,
                isSuccess,
                metadataJson
            );

            var log = new SecurityAuditLog
            {
                SequenceNumber = nextSeq,
                Timestamp = timestamp,
                PreviousHash = prevHash,
                CurrentHash = currentHash,
                Action = action,
                Category = category,
                Resource = resource,
                ResourceId = resourceId,
                ActorUserId = actorUserId,
                ActorEmployeeCode = actorEmployeeCode ?? string.Empty,
                ActorName = actorName ?? string.Empty,
                BusinessUnitId = businessUnitId,
                BusinessUnitName = businessUnitName ?? string.Empty,
                IpAddress = ipAddress,
                UserAgent = userAgent.Length > 512 ? userAgent.Substring(0, 512) : userAgent,
                IsSuccess = isSuccess,
                FailureReason = failureReason,
                MetadataJson = metadataJson
            };

            await _dbContext.SecurityAuditLogs.AddAsync(log, cancellationToken);
            await _dbContext.SaveChangesAsync(cancellationToken);
        }
        catch (Exception ex)
        {
            // Security audit failure should not crash transaction but MUST be logged at critical level
            _logger.LogError(ex, "Failed to write immutable security audit log for action {Action}", action);
        }
    }
}
