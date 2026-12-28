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
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;

namespace Magique.Application.Tests;

public class FastPinLoginTests
{
    private class FakeJwtTokenGenerator : IJwtTokenGenerator
    {
        public string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules) => $"jwt-{user.EmployeeCode}";
    }

    private static MagiqueDbContext CreateDb() =>
        new(new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase($"Magique_FastPin_{Guid.NewGuid()}")
            .Options);

    private static SecurityAuditService CreateAudit(MagiqueDbContext db) =>
        new(db, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    private static BusinessUnit CreateBarVenue()
    {
        var bu = new BusinessUnit
        {
            Code = "MQ-TEST",
            Name = "Test Lounge",
            Category = "HospitalityBar",
            IsActive = true,
            IsDeleted = false
        };
        bu.SetEnabledModules(new[] { AppModule.BarInventory });
        return bu;
    }

    [Fact]
    public void Argon2PinHasher_Cache_HitsForValidPin_AndInvalidatesOnHashChange()
    {
        var hasher = new Argon2PinHasher();
        var (hash, salt) = hasher.HashPin("4829");

        Assert.False(hasher.TryVerifyPinFast("4829", salt, hash));
        Assert.True(hasher.VerifyPin("4829", salt, hash));
        Assert.True(hasher.TryVerifyPinFast("4829", salt, hash));
        Assert.False(hasher.TryVerifyPinFast("0000", salt, hash));
        Assert.False(hasher.VerifyPin("0000", salt, hash));

        var (newHash, newSalt) = hasher.HashPin("9137");
        Assert.False(hasher.TryVerifyPinFast("4829", newSalt, newHash));
        Assert.False(hasher.TryVerifyPinFast("9137", newSalt, newHash));
    }

    [Fact]
    public async Task QuickPinLogin_UniquePin_ReturnsExactStaffJwt()
    {
        using var db = CreateDb();
        var venue = CreateBarVenue();
        var hasher = new Argon2PinHasher();
        var (h1, s1) = hasher.HashPin("1122");
        var (h2, s2) = hasher.HashPin("3344");

        db.BusinessUnits.Add(venue);
        db.Users.AddRange(
            new EmployeeUser
            {
                EmployeeCode = "EMP-01",
                FullName = "Amina Waiter",
                Email = "amina@test.local",
                AccountStatus = AccountStatus.Active,
                Role = UserRole.WaiterFloorStaff,
                BusinessUnitId = venue.Id,
                BusinessUnitName = venue.Name,
                PinHash = h1,
                PinSalt = s1
            },
            new EmployeeUser
            {
                EmployeeCode = "EMP-02",
                FullName = "Baraka Cashier",
                Email = "baraka@test.local",
                AccountStatus = AccountStatus.Active,
                Role = UserRole.BarCashier,
                BusinessUnitId = venue.Id,
                BusinessUnitName = venue.Name,
                PinHash = h2,
                PinSalt = s2
            });
        await db.SaveChangesAsync();

        var handler = new TerminalQuickPinLoginCommandHandler(db, hasher, new FakeJwtTokenGenerator(), CreateAudit(db));
        var res = await handler.Handle(new TerminalQuickPinLoginCommand("3344", TerminalCode: "POS-01", TerminalBusinessUnitId: venue.Id), CancellationToken.None);

        Assert.Equal("jwt-EMP-02", res.Token);
        Assert.Equal("EMP-02", res.User.EmployeeCode);
        Assert.Equal(UserRole.BarCashier, res.User.Role);
    }

    [Fact]
    public async Task QuickPinLogin_DuplicatePin_ThrowsAmbiguousPinException()
    {
        using var db = CreateDb();
        var venue = CreateBarVenue();
        var hasher = new Argon2PinHasher();
        var (h1, s1) = hasher.HashPin("5566");
        var (h2, s2) = hasher.HashPin("5566");

        db.BusinessUnits.Add(venue);
        db.Users.AddRange(
            new EmployeeUser
            {
                EmployeeCode = "EMP-10",
                FullName = "Staff One",
                Email = "one@test.local",
                AccountStatus = AccountStatus.Active,
                Role = UserRole.WaiterFloorStaff,
                BusinessUnitId = venue.Id,
                PinHash = h1,
                PinSalt = s1
            },
            new EmployeeUser
            {
                EmployeeCode = "EMP-11",
                FullName = "Staff Two",
                Email = "two@test.local",
                AccountStatus = AccountStatus.Active,
                Role = UserRole.WaiterFloorStaff,
                BusinessUnitId = venue.Id,
                PinHash = h2,
                PinSalt = s2
            });
        await db.SaveChangesAsync();

        var handler = new TerminalQuickPinLoginCommandHandler(db, hasher, new FakeJwtTokenGenerator(), CreateAudit(db));
        await Assert.ThrowsAsync<AmbiguousPinException>(() =>
            handler.Handle(new TerminalQuickPinLoginCommand("5566", TerminalBusinessUnitId: venue.Id), CancellationToken.None));
    }

    [Fact]
    public async Task QuickPinLogin_UnknownOrLockedOrDutyBlocked_IsRejected()
    {
        using var db = CreateDb();
        var venue = CreateBarVenue();
        var hasher = new Argon2PinHasher();
        var (hLocked, sLocked) = hasher.HashPin("7788");
        var (hBlocked, sBlocked) = hasher.HashPin("8899");

        db.BusinessUnits.Add(venue);
        db.Users.AddRange(
            new EmployeeUser
            {
                EmployeeCode = "EMP-20",
                FullName = "Locked User",
                Email = "locked@test.local",
                AccountStatus = AccountStatus.Active,
                IsLocked = true,
                Role = UserRole.WaiterFloorStaff,
                BusinessUnitId = venue.Id,
                PinHash = hLocked,
                PinSalt = sLocked
            },
            new EmployeeUser
            {
                EmployeeCode = "EMP-21",
                FullName = "Off Duty User",
                Email = "offduty@test.local",
                AccountStatus = AccountStatus.Active,
                IsBarDutyBlocked = true,
                BarDutyBlockReason = "Leave",
                Role = UserRole.WaiterFloorStaff,
                BusinessUnitId = venue.Id,
                PinHash = hBlocked,
                PinSalt = sBlocked
            });
        await db.SaveChangesAsync();

        var handler = new TerminalQuickPinLoginCommandHandler(db, hasher, new FakeJwtTokenGenerator(), CreateAudit(db));

        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalQuickPinLoginCommand("9999", TerminalBusinessUnitId: venue.Id), CancellationToken.None));
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalQuickPinLoginCommand("7788", TerminalBusinessUnitId: venue.Id), CancellationToken.None));
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalQuickPinLoginCommand("8899", TerminalBusinessUnitId: venue.Id), CancellationToken.None));
    }
}
