using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Auth.Commands;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Microsoft.Extensions.Configuration;
using Xunit;

namespace Magique.Application.Tests;

public class LoginBruteForceTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Five_Consecutive_Failed_Password_Attempts_Must_Lock_Account_And_Log_Audit()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var passwordHasher = new Pbkdf2PasswordHasher();
        var (hash, salt) = passwordHasher.HashPassword("CorrectPassword!2026");

        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-042",
            FullName = "Tariq Simba",
            Email = "tariq@magicalnetwork.co.tz",
            Department = "IT Security",
            Role = UserRole.SystemAdministrator,
            AccountStatus = AccountStatus.Active,
            PasswordHash = hash,
            PasswordSalt = salt,
            FailedLoginAttempts = 0,
            IsLocked = false
        };

        await context.Users.AddAsync(user);
        await context.SaveChangesAsync();

        var config = new ConfigurationBuilder().AddInMemoryCollection().Build();
        var jwtGenerator = new JwtTokenGenerator(config);
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var handler = new LoginCommandHandler(context, passwordHasher, jwtGenerator, auditService);

        // Act: Attempt 4 wrong passwords
        for (int i = 1; i <= 4; i++)
        {
            int remaining = 5 - i;
            var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
                handler.Handle(new LoginCommand(user.Email, "WrongPassword!999"), CancellationToken.None));
            Assert.Contains($"{remaining} attempt(s) remaining", ex.Message);
        }

        Assert.False(user.IsLocked, "User should not be locked before 5th attempt");

        // Act: 5th attempt triggers lockout
        var finalEx = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new LoginCommand(user.Email, "WrongPassword!999"), CancellationToken.None));

        // Assert
        Assert.Contains("locked", finalEx.Message.ToLower());
        Assert.True(user.IsLocked);
        Assert.Equal(AccountStatus.Locked, user.AccountStatus);

        var lockoutLog = await context.SecurityAuditLogs
            .FirstOrDefaultAsync(l => l.Action == "ACCOUNT_LOCKED_PASSWORD_BRUTE_FORCE");
        Assert.NotNull(lockoutLog);
        Assert.False(lockoutLog.IsSuccess);
        Assert.Equal(user.Id.ToString(), lockoutLog.ResourceId);
    }

    [Fact]
    public async Task Successful_Password_Resets_Failed_Attempts_Counter()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var passwordHasher = new Pbkdf2PasswordHasher();
        var (hash, salt) = passwordHasher.HashPassword("ValidPassword#123");

        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-088",
            FullName = "Grace Kimaro",
            Email = "grace@magicalnetwork.co.tz",
            Department = "Operations",
            Role = UserRole.AssetStoreKeeper,
            AccountStatus = AccountStatus.Active,
            PasswordHash = hash,
            PasswordSalt = salt,
            FailedLoginAttempts = 3 // 3 past failed attempts
        };

        await context.Users.AddAsync(user);
        await context.SaveChangesAsync();

        var config = new ConfigurationBuilder().AddInMemoryCollection().Build();
        var jwtGenerator = new JwtTokenGenerator(config);
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var handler = new LoginCommandHandler(context, passwordHasher, jwtGenerator, auditService);

        // Act
        var response = await handler.Handle(new LoginCommand(user.Email, "ValidPassword#123"), CancellationToken.None);

        // Assert
        Assert.NotNull(response.Token);
        Assert.Equal(0, user.FailedLoginAttempts);
        Assert.NotNull(user.LastLoginAt);
    }
}
