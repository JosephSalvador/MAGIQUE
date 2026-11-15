using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Auth.Commands;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class StepUpPinVerificationTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Admin_Activating_Staff_With_Valid_StepUp_Pin_Must_Succeed()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("5829");

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Media", OfficeLocation = "Masaki" };
        await context.BusinessUnits.AddAsync(bu);

        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Amara Mushi",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt,
            FailedPinAttempts = 0
        };

        var applicant = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "REG-2026-005",
            FullName = "David Lyimo",
            Email = "david@magicalnetwork.co.tz",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.PendingActivation
        };

        await context.Users.AddRangeAsync(admin, applicant);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var handler = new ActivateStaffCommandHandler(context, auditService, pinHasher);
        var command = new ActivateStaffCommand(
            applicant.Id,
            admin.Id,
            "EMP-055",
            UserRole.AssetStoreKeeper,
            "Operations",
            bu.Id,
            UserScope.BusinessUnit,
            bu.OfficeLocation,
            AdminPin: "5829" // Correct PIN
        );

        // Act
        var result = await handler.Handle(command, CancellationToken.None);

        // Assert
        Assert.Equal(AccountStatus.Active, result.AccountStatus);
        Assert.Equal("EMP-055", result.EmployeeCode);
        Assert.Equal(0, admin.FailedPinAttempts);
    }

    [Fact]
    public async Task Admin_With_Invalid_StepUp_Pin_Must_Be_Blocked_And_3_Failures_Locks_Admin()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("9481");

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-LOUNGE", Name = "Magique Lounge", BusinessType = "Hospitality", OfficeLocation = "Oysterbay" };
        await context.BusinessUnits.AddAsync(bu);

        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Amara Mushi",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt,
            FailedPinAttempts = 2 // Already failed 2 times
        };

        var applicant = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "REG-2026-006",
            FullName = "Sara Temu",
            Email = "sara@magicalnetwork.co.tz",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.PendingActivation
        };

        await context.Users.AddRangeAsync(admin, applicant);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var handler = new ActivateStaffCommandHandler(context, auditService, pinHasher);
        var command = new ActivateStaffCommand(
            applicant.Id,
            admin.Id,
            "EMP-056",
            UserRole.FrontBarBartender,
            "Hospitality",
            bu.Id,
            UserScope.BusinessUnit,
            bu.OfficeLocation,
            AdminPin: "0000" // Wrong PIN (3rd failure)
        );

        // Act & Assert
        var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(command, CancellationToken.None));

        Assert.Contains("locked", ex.Message.ToLower());
        Assert.True(admin.IsLocked, "Admin account must be locked after 3 invalid PIN attempts");

        // The applicant must remain unactivated!
        Assert.Equal(AccountStatus.PendingActivation, applicant.AccountStatus);

        var failLog = await context.SecurityAuditLogs
            .FirstOrDefaultAsync(l => l.Action == "STEP_UP_PIN_FAILED");
        Assert.NotNull(failLog);
        Assert.False(failLog.IsSuccess);
    }
}
