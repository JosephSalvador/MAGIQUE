using System.Security.Cryptography;
using System.Text;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Auth.Commands;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Microsoft.Extensions.Configuration;
using Xunit;

namespace Magique.Application.Tests;

public class RefreshTokenRotationTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Valid_Refresh_Token_Rotates_Token_And_Issues_New_15Min_JWT()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-012",
            FullName = "Baraka Omari",
            Email = "baraka@magicalnetwork.co.tz",
            Role = UserRole.AssetStoreKeeper,
            AccountStatus = AccountStatus.Active
        };
        await context.Users.AddAsync(user);

        string originalPlainToken = "SecureRandomRefreshTokenString1234567890ABCDEF";
        string originalHash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(originalPlainToken))).ToLowerInvariant();

        var originalEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = originalHash,
            ExpiresAt = DateTime.UtcNow.AddDays(7),
            IsRevoked = false
        };
        await context.RefreshTokens.AddAsync(originalEntity);
        await context.SaveChangesAsync();

        var config = new ConfigurationBuilder().AddInMemoryCollection().Build();
        var jwtGenerator = new JwtTokenGenerator(config);
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var handler = new RefreshTokenCommandHandler(context, jwtGenerator, auditService);

        // Act
        var response = await handler.Handle(new RefreshTokenCommand(originalPlainToken), CancellationToken.None);

        // Assert
        Assert.NotNull(response.Token);
        Assert.NotNull(response.RefreshToken);
        Assert.NotEqual(originalPlainToken, response.RefreshToken);

        // Verify original token is now revoked
        Assert.True(originalEntity.IsRevoked);
        Assert.Equal("ROTATED_ON_REFRESH", originalEntity.RevokedReason);

        // Verify new token exists in DB and is active
        string newHash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(response.RefreshToken))).ToLowerInvariant();
        var newEntity = await context.RefreshTokens.FirstOrDefaultAsync(t => t.TokenHash == newHash);
        Assert.NotNull(newEntity);
        Assert.True(newEntity.IsActive);
    }

    [Fact]
    public async Task Reuse_Of_Revoked_Refresh_Token_Triggers_Breach_Protocol_Revoking_All_Sessions()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var initialStamp = Guid.NewGuid();
        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-014",
            FullName = "Hellen Lyimo",
            Email = "hellen@magicalnetwork.co.tz",
            Role = UserRole.AccountantBilling,
            AccountStatus = AccountStatus.Active,
            SecurityStamp = initialStamp
        };
        await context.Users.AddAsync(user);

        string stolenPlainToken = "CompromisedOldRefreshToken999";
        string stolenHash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(stolenPlainToken))).ToLowerInvariant();

        // Stolen token is already revoked because legitimate client already rotated it
        var stolenEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = stolenHash,
            ExpiresAt = DateTime.UtcNow.AddDays(7),
            IsRevoked = true,
            RevokedReason = "ROTATED_ON_REFRESH"
        };

        // Another legitimate active token exists for user's desktop session
        var legitActiveEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = "legitActiveTokenHash777",
            ExpiresAt = DateTime.UtcNow.AddDays(7),
            IsRevoked = false
        };

        await context.RefreshTokens.AddRangeAsync(stolenEntity, legitActiveEntity);
        await context.SaveChangesAsync();

        var config = new ConfigurationBuilder().AddInMemoryCollection().Build();
        var jwtGenerator = new JwtTokenGenerator(config);
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var handler = new RefreshTokenCommandHandler(context, jwtGenerator, auditService);

        // Act & Assert: Attacker attempts to use stolen, already-revoked refresh token
        var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new RefreshTokenCommand(stolenPlainToken), CancellationToken.None));

        Assert.Contains("Security breach detected", ex.Message);

        // Breach Protocol Verifications:
        // 1. ALL user refresh tokens must now be revoked
        var activeTokens = await context.RefreshTokens
            .Where(t => t.UserId == user.Id && !t.IsRevoked)
            .ToListAsync();
        Assert.Empty(activeTokens);

        // 2. User's SecurityStamp must be regenerated (invalidating in-flight JWTs immediately)
        Assert.NotEqual(initialStamp, user.SecurityStamp);

        // 3. Critical security audit log must be recorded
        var breachLog = await context.SecurityAuditLogs
            .FirstOrDefaultAsync(l => l.Action == "TOKEN_THEFT_BREACH_DETECTED");
        Assert.NotNull(breachLog);
        Assert.Equal("SECURITY_VIOLATION", breachLog.Category);
        Assert.False(breachLog.IsSuccess);
    }
}
