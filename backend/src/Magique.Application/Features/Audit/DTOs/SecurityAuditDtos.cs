namespace Magique.Application.Features.Audit.DTOs;

public record SecurityAuditLogDto(
    Guid Id,
    DateTime Timestamp,
    Guid? ActorUserId,
    string ActorEmployeeCode,
    string ActorName,
    string Action,
    string Category,
    string Resource,
    string? ResourceId,
    Guid? BusinessUnitId,
    string BusinessUnitName,
    string IpAddress,
    string UserAgent,
    bool IsSuccess,
    string? FailureReason,
    string? MetadataJson
);
