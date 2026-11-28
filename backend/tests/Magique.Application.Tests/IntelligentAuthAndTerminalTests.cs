using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;

namespace Magique.Application.Tests;

public class IntelligentAuthAndTerminalTests
{
    private class FakeJwtTokenGenerator : IJwtTokenGenerator
    {
        public string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules) => "fake-jwt-token-google";
    }

    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: $"Magique_IntelligentAuth_{Guid.NewGuid()}")
            .Options;
        return new MagiqueDbContext(options);
    }

    private SecurityAuditService CreateAuditService(MagiqueDbContext context) =>
        new(context, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    [Fact]
    public async Task GoogleSso_WhenEmailIsPreRegistered_Succeeds_And_DetectsPinRequirement()
    {
        using var db = CreateInMemoryDbContext();
        var auditService = CreateAuditService(db);
        var jwtGenerator = new FakeJwtTokenGenerator();

        var user = new EmployeeUser
        {
            EmployeeCode = "EMP-1001",
            FullName = "Amara Mushi",
            Email = "amara.mushi@gmail.com",
            AccountStatus = AccountStatus.Active,
            Role = UserRole.ManagingDirector,
            PinHash = "", // Has no PIN yet
            PinSalt = ""
        };
        await db.Users.AddAsync(user);
        await db.SaveChangesAsync();

        var handler = new GoogleSsoCommandHandler(db, jwtGenerator, auditService);
        var result = await handler.Handle(new GoogleSsoCommand("amara.mushi@gmail.com", DeviceName: "Masaki MacBook"), CancellationToken.None);

        Assert.NotNull(result);
        Assert.Equal("fake-jwt-token-google", result.Token);
        Assert.True(result.RequiresPinSetup); // Intelligent detection: user must set PIN
        Assert.Equal("amara.mushi@gmail.com", result.User.Email);
    }

    [Fact]
    public async Task GoogleSso_WhenEmailIsNotPreRegistered_ThrowsUnauthorized_ClosedDoorZeroTrust()
    {
        using var db = CreateInMemoryDbContext();
        var auditService = CreateAuditService(db);
        var jwtGenerator = new FakeJwtTokenGenerator();

        var handler = new GoogleSsoCommandHandler(db, jwtGenerator, auditService);

        // Stranger attempting to log in with arbitrary Google account
        var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new GoogleSsoCommand("stranger@gmail.com"), CancellationToken.None));

        Assert.Contains("not registered on Magique Group staff registry", ex.Message);
    }

    [Fact]
    public async Task TerminalPinLogin_WithValidEmployeeCodeAndPin_Succeeds()
    {
        using var db = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var auditService = CreateAuditService(db);
        var jwtGenerator = new FakeJwtTokenGenerator();

        var (hash, salt) = pinHasher.HashPin("1234");
        var user = new EmployeeUser
        {
            EmployeeCode = "EMP-1004",
            FullName = "Kelvin Bar",
            Email = "kelvin@magique.co.tz",
            AccountStatus = AccountStatus.Active,
            Role = UserRole.WaiterFloorStaff,
            PinSalt = salt,
            PinHash = hash
        };
        await db.Users.AddAsync(user);
        await db.SaveChangesAsync();

        var handler = new TerminalPinLoginCommandHandler(db, pinHasher, jwtGenerator, auditService);
        var result = await handler.Handle(new TerminalPinLoginCommand("EMP-1004", "1234", TerminalCode: "POS-BAR-01"), CancellationToken.None);

        Assert.NotNull(result);
        Assert.Equal("fake-jwt-token-google", result.Token);
        Assert.Equal("EMP-1004", result.User.EmployeeCode);
    }

    [Fact]
    public async Task TerminalPinLogin_Enforces_3Strikes_Lockout()
    {
        using var db = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var auditService = CreateAuditService(db);
        var jwtGenerator = new FakeJwtTokenGenerator();

        var (hash, salt) = pinHasher.HashPin("5678");
        var user = new EmployeeUser
        {
            EmployeeCode = "EMP-1008",
            FullName = "Store Juma",
            Email = "juma@magique.co.tz",
            AccountStatus = AccountStatus.Active,
            Role = UserRole.AssetStoreKeeper,
            PinSalt = salt,
            PinHash = hash
        };
        await db.Users.AddAsync(user);
        await db.SaveChangesAsync();

        var handler = new TerminalPinLoginCommandHandler(db, pinHasher, jwtGenerator, auditService, null);

        // Attempt 1: wrong PIN
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalPinLoginCommand("EMP-1008", "0000"), CancellationToken.None));
        Assert.Equal(1, user.FailedPinAttempts);
        Assert.False(user.IsLocked);

        // Attempt 2: wrong PIN
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalPinLoginCommand("EMP-1008", "1111"), CancellationToken.None));
        Assert.Equal(2, user.FailedPinAttempts);
        Assert.False(user.IsLocked);

        // Attempt 3: wrong PIN -> 3-strikes triggers account lockout!
        var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalPinLoginCommand("EMP-1008", "2222"), CancellationToken.None));

        Assert.Contains("Account locked due to 3 consecutive failed PIN attempts", ex.Message);
        Assert.True(user.IsLocked);
    }

    [Fact]
    public async Task SetInitialPin_HashesPin_And_EnrollsSecurityStamp()
    {
        using var db = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var auditService = CreateAuditService(db);

        var user = new EmployeeUser
        {
            EmployeeCode = "EMP-1010",
            FullName = "New Staff",
            Email = "newstaff@gmail.com",
            AccountStatus = AccountStatus.Active,
            PinSalt = "",
            PinHash = ""
        };
        await db.Users.AddAsync(user);
        await db.SaveChangesAsync();

        var handler = new SetInitialPinCommandHandler(db, pinHasher, auditService);
        var success = await handler.Handle(new SetInitialPinCommand(user.Id, "9876"), CancellationToken.None);

        Assert.True(success);
        Assert.True(user.HasPin);
        Assert.True(pinHasher.VerifyPin("9876", user.PinSalt, user.PinHash));
    }
}
