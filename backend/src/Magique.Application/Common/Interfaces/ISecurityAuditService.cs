namespace Magique.Application.Common.Interfaces;

public interface ISecurityAuditService
{
    Task LogAsync(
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
        CancellationToken cancellationToken = default);
}
