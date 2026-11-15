using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Audit.Queries;
using Magique.Application.Features.Auth.Commands;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class SecurityAuditTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Cross_Business_Checkout_Attempt_Must_Write_Security_Violation_Audit_Log()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();

        var buMedia = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media Ltd", BusinessType = "Media", OfficeLocation = "Masaki" };
        var buLounge = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-LOUNGE", Name = "Magique Lounge Ltd", BusinessType = "Hospitality", OfficeLocation = "Oysterbay" };
        await context.BusinessUnits.AddRangeAsync(buMedia, buLounge);

        var camera = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = buMedia.Id,
            BusinessUnitName = buMedia.Name,
            OfficeLocation = buMedia.OfficeLocation,
            Code = "AST-CAM-0048",
            Name = "Sony Alpha A7 IV",
            SerialNumber = "SN-12345",
            Category = "Cameras",
            Status = AssetStatus.Available,
            ValueTzs = 9800000m
        };
        await context.Assets.AddAsync(camera);

        var storeKeeper = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-008",
            FullName = "Kelvin Lema",
            Email = "kelvin@magicalnetwork.co.tz",
            Department = "Operations",
            Role = UserRole.AssetStoreKeeper,
            AccountStatus = AccountStatus.Active,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = buMedia.Id,
            BusinessUnitName = buMedia.Name
        };

        var loungeBorrower = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-011",
            FullName = "Amina Bakari",
            Email = "amina@magicalnetwork.co.tz",
            Department = "Floor Service",
            Role = UserRole.WaiterFloorStaff,
            AccountStatus = AccountStatus.Active,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = buLounge.Id,
            BusinessUnitName = buLounge.Name
        };

        await context.Users.AddRangeAsync(storeKeeper, loungeBorrower);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(context, new Microsoft.AspNetCore.Http.HttpContextAccessor(), new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>());
        var handler = new CheckoutHandshakeCommandHandler(context, pinHasher, auditService);

        var command = new CheckoutHandshakeCommand(
            camera.Code,
            loungeBorrower.Id,
            storeKeeper.Id,
            "1234"
        );

        // Act
        var result = await handler.Handle(command, CancellationToken.None);

        // Assert
        Assert.False(result.IsSuccess);
        Assert.Contains("Cross-business checkout prohibited", result.Message);

        var auditLogs = await context.SecurityAuditLogs.ToListAsync();
        Assert.Single(auditLogs);
        var log = auditLogs[0];
        Assert.Equal("CROSS_BUSINESS_CHECKOUT_BLOCKED", log.Action);
        Assert.Equal("SECURITY_VIOLATION", log.Category);
        Assert.False(log.IsSuccess);
        Assert.Equal(camera.Code, log.ResourceId);
        Assert.Equal(loungeBorrower.FullName, log.ActorName);
    }

    [Fact]
    public async Task Consecutive_Invalid_Pins_Must_Lock_User_And_Write_Lockout_Audit_Log()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Media", OfficeLocation = "Masaki" };
        await context.BusinessUnits.AddAsync(bu);

        var camera = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-CAM-0048",
            Name = "Sony Alpha A7 IV",
            SerialNumber = "SN-12345",
            Category = "Cameras",
            Status = AssetStatus.Available,
            ValueTzs = 9800000m
        };
        await context.Assets.AddAsync(camera);

        var (pinHash, pinSalt) = pinHasher.HashPin("9999");
        var borrower = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-017",
            FullName = "Joel Mrema",
            Email = "joel@magicalnetwork.co.tz",
            Department = "Production & Media",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.Active,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            PinHash = pinHash,
            PinSalt = pinSalt,
            FailedPinAttempts = 2 // Already failed 2 times; 3rd failure locks account
        };

        var storeKeeper = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-008",
            FullName = "Kelvin Lema",
            Email = "kelvin@magicalnetwork.co.tz",
            Department = "Operations",
            Role = UserRole.AssetStoreKeeper,
            AccountStatus = AccountStatus.Active,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name
        };

        await context.Users.AddRangeAsync(borrower, storeKeeper);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(context, new Microsoft.AspNetCore.Http.HttpContextAccessor(), new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>());
        var handler = new CheckoutHandshakeCommandHandler(context, pinHasher, auditService);

        var command = new CheckoutHandshakeCommand(
            camera.Code,
            borrower.Id,
            storeKeeper.Id,
            "0000" // Wrong PIN
        );

        // Act
        var result = await handler.Handle(command, CancellationToken.None);

        // Assert
        Assert.False(result.IsSuccess);
        Assert.Contains("LOCKED", result.Message);
        Assert.True(borrower.IsLocked);

        var log = await context.SecurityAuditLogs.FirstOrDefaultAsync(l => l.Action == "ACCOUNT_LOCKED");
        Assert.NotNull(log);
        Assert.False(log.IsSuccess);
        Assert.Equal(borrower.FullName, log.ActorName);
    }
}
