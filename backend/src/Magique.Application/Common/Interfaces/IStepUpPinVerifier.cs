using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Magique.Domain.Entities;

namespace Magique.Application.Common.Interfaces;

/// <summary>
/// Universal Enterprise Step-Up Security PIN verification and cryptographic audit service.
/// Enforces live security policy lockout thresholds and ensures non-repudiation for all
/// approval, rejection, and sensitive financial/custody actions.
/// </summary>
public interface IStepUpPinVerifier
{
    /// <summary>
    /// Verifies the 4-digit security PIN for the actor, tracks failed attempts against live security policy,
    /// logs security violation audit trails on failure, and on success logs non-repudiation audit trail.
    /// </summary>
    Task<EmployeeUser> VerifyAndAuditAsync(
        Guid actorUserId,
        string? pin,
        string actionName,
        string category,
        string resource,
        string resourceId,
        string? notes = null,
        Dictionary<string, object>? additionalMetadata = null,
        CancellationToken cancellationToken = default);
}
