using System.Security.Cryptography;
using System.Text;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record RefreshTokenCommand(string RefreshToken) : IRequest<RefreshTokenResponse>;

public class RefreshTokenCommandHandler : IRequestHandler<RefreshTokenCommand, RefreshTokenResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IJwtTokenGenerator _jwtTokenGenerator;
    private readonly ISecurityAuditService _auditService;

    public RefreshTokenCommandHandler(
        IMagiqueDbContext dbContext,
        IJwtTokenGenerator jwtTokenGenerator,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _jwtTokenGenerator = jwtTokenGenerator;
        _auditService = auditService;
    }

    public async Task<RefreshTokenResponse> Handle(RefreshTokenCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.RefreshToken))
        {
            throw new UnauthorizedAccessException("Refresh token is required.");
        }

        string incomingHash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(request.RefreshToken))).ToLowerInvariant();

        var existingToken = await _dbContext.RefreshTokens
            .FirstOrDefaultAsync(t => t.TokenHash == incomingHash, cancellationToken);

        if (existingToken == null)
        {
            await _auditService.LogAsync(
                action: "REFRESH_TOKEN_INVALID",
                category: "AUTH",
                resource: "RefreshToken",
                resourceId: null,
                isSuccess: false,
                failureReason: "Non-existent refresh token submitted",
                cancellationToken: cancellationToken
            );
            throw new UnauthorizedAccessException("Invalid refresh token.");
        }

        // --- AUTOMATED REUSE DETECTION BREACH PROTOCOL ---
        // If an already-revoked refresh token is presented, this is a signature of token theft/replay attack!
        if (existingToken.IsRevoked)
        {
            // Revoke all remaining refresh tokens for this user immediately
            var allUserTokens = await _dbContext.RefreshTokens
                .Where(t => t.UserId == existingToken.UserId && !t.IsRevoked)
                .ToListAsync(cancellationToken);

            foreach (var t in allUserTokens)
            {
                t.Revoke("BREACH_PROTOCOL_COMPROMISED_REUSE_DETECTED");
            }

            // Invalidate all active JWT access tokens globally
            var victimUser = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == existingToken.UserId, cancellationToken);
            if (victimUser != null)
            {
                victimUser.SecurityStamp = Guid.NewGuid();
            }

            await _dbContext.SaveChangesAsync(cancellationToken);

            await _auditService.LogAsync(
                action: "TOKEN_THEFT_BREACH_DETECTED",
                category: "SECURITY_VIOLATION",
                resource: "User",
                resourceId: victimUser?.Id.ToString(),
                actorUserId: victimUser?.Id,
                actorEmployeeCode: victimUser?.EmployeeCode,
                actorName: victimUser?.FullName,
                businessUnitId: victimUser?.BusinessUnitId,
                businessUnitName: victimUser?.BusinessUnitName,
                isSuccess: false,
                failureReason: "Replay attack detected: Revoked refresh token submitted. All user sessions have been terminated.",
                metadataJson: $"{{\"CompromisedTokenHash\":\"{incomingHash}\",\"AllSessionsRevoked\":true}}",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Security breach detected: Reused refresh token. All active sessions have been immediately terminated.");
        }

        if (existingToken.IsExpired)
        {
            throw new UnauthorizedAccessException("Refresh token has expired. Please re-authenticate.");
        }

        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == existingToken.UserId, cancellationToken);
        if (user == null || user.IsLocked || user.AccountStatus == AccountStatus.Deactivated || user.AccountStatus == AccountStatus.Rejected)
        {
            throw new UnauthorizedAccessException("User account is inactive or locked.");
        }

        // Generate new Refresh Token for single-use rotation (RTR)
        string newPlainRefreshToken = Convert.ToBase64String(RandomNumberGenerator.GetBytes(64));
        string newHash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(newPlainRefreshToken))).ToLowerInvariant();

        // Revoke the old token and link to the replacement
        existingToken.Revoke("ROTATED_ON_REFRESH", newHash);

        var newRefreshTokenEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = newHash,
            ExpiresAt = DateTime.UtcNow.AddDays(7)
        };

        await _dbContext.RefreshTokens.AddAsync(newRefreshTokenEntity, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        var authorizedModules = user.UserType == UserType.ClientPortal
            ? Array.Empty<AppModule>()
            : RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus);
        var newAccessToken = _jwtTokenGenerator.GenerateToken(user, authorizedModules);

        return new RefreshTokenResponse(newAccessToken, newPlainRefreshToken);
    }
}
