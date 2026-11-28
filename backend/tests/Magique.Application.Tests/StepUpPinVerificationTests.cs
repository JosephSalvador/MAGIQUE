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

    [Fact]
    public async Task Approving_Asset_Request_With_Valid_Pin_Must_Succeed_And_Record_Audit_Log()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("4321");

        var reviewer = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-100",
            FullName = "Fatma Said",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt,
            FailedPinAttempts = 0
        };

        var assetRequest = new AssetRequest
        {
            Id = Guid.NewGuid(),
            RequestCode = "REQ-2026-001",
            AssetId = Guid.NewGuid(),
            AssetName = "Sony FX3 Cinema Camera",
            RequesterUserId = Guid.NewGuid(),
            RequesterName = "Juma Ali",
            RequesterInitials = "JA",
            Department = "Media",
            DateRangeText = "25–28 Mar 2026",
            StartDate = DateTime.UtcNow,
            EndDate = DateTime.UtcNow.AddDays(3),
            BusinessPurpose = "Documentary shoot",
            ValueTier = "High value",
            Status = AssetRequestStatus.Pending
        };

        await context.Users.AddAsync(reviewer);
        await context.AssetRequests.AddAsync(assetRequest);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );
        var settingsProvider = new Magique.Infrastructure.Persistence.Services.SystemSettingsProvider(context);
        var pinVerifier = new StepUpPinVerifier(
            context,
            pinHasher,
            auditService,
            settingsProvider,
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<StepUpPinVerifier>()
        );

        var handler = new Magique.Application.Features.Assets.Commands.ApproveAssetRequestCommandHandler(context, pinVerifier);

        // Act 1: Missing or invalid PIN throws UnauthorizedAccessException
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new Magique.Application.Features.Assets.Commands.ApproveAssetRequestCommand(
                assetRequest.Id,
                reviewer.Id,
                Pin: "9999" // Wrong PIN
            ), CancellationToken.None));

        Assert.Equal(1, reviewer.FailedPinAttempts);
        Assert.Equal(AssetRequestStatus.Pending, assetRequest.Status);

        // Act 2: Correct PIN succeeds
        var success = await handler.Handle(new Magique.Application.Features.Assets.Commands.ApproveAssetRequestCommand(
            assetRequest.Id,
            reviewer.Id,
            Pin: "4321",
            Notes: "Approved for VIP shoot"
        ), CancellationToken.None);

        Assert.True(success);
        Assert.Equal(AssetRequestStatus.Approved, assetRequest.Status);
        Assert.Equal(0, reviewer.FailedPinAttempts);

        var log = await context.SecurityAuditLogs
            .FirstOrDefaultAsync(l => l.Action == "APPROVE_ASSET_REQUEST" && l.IsSuccess);
        Assert.NotNull(log);
        Assert.Contains("PinConfirmed\":true", log.MetadataJson);
        Assert.Contains("SignedByEmployeeCode\":\"EMP-100\"", log.MetadataJson);
    }

    [Fact]
    public async Task Rejecting_Asset_Request_With_Valid_Pin_Must_Succeed_And_Record_Audit_Log()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("1234");

        var reviewer = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-101",
            FullName = "Bakari Mwinyi",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };

        var assetRequest = new AssetRequest
        {
            Id = Guid.NewGuid(),
            RequestCode = "REQ-2026-002",
            AssetId = Guid.NewGuid(),
            AssetName = "Red V-Raptor 8K",
            RequesterUserId = Guid.NewGuid(),
            RequesterName = "Kassim Omary",
            RequesterInitials = "KO",
            Department = "Production",
            DateRangeText = "20–22 Mar 2026",
            StartDate = DateTime.UtcNow,
            EndDate = DateTime.UtcNow.AddDays(2),
            BusinessPurpose = "Music Video",
            ValueTier = "Top Tier",
            Status = AssetRequestStatus.Pending
        };

        await context.Users.AddAsync(reviewer);
        await context.AssetRequests.AddAsync(assetRequest);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );
        var settingsProvider = new Magique.Infrastructure.Persistence.Services.SystemSettingsProvider(context);
        var pinVerifier = new StepUpPinVerifier(
            context,
            pinHasher,
            auditService,
            settingsProvider,
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<StepUpPinVerifier>()
        );

        var handler = new Magique.Application.Features.Assets.Commands.RejectAssetRequestCommandHandler(context, pinVerifier);

        // Act
        var success = await handler.Handle(new Magique.Application.Features.Assets.Commands.RejectAssetRequestCommand(
            assetRequest.Id,
            reviewer.Id,
            Reason: "Gear already committed to another gig",
            Pin: "1234"
        ), CancellationToken.None);

        // Assert
        Assert.True(success);
        Assert.Equal(AssetRequestStatus.Rejected, assetRequest.Status);

        var log = await context.SecurityAuditLogs
            .FirstOrDefaultAsync(l => l.Action == "REJECT_ASSET_REQUEST" && l.IsSuccess);
        Assert.NotNull(log);
        Assert.Contains("Gear already committed to another gig", log.MetadataJson);
        Assert.Contains("PinConfirmed\":true", log.MetadataJson);
    }

    [Fact]
    public async Task DeleteHardwareDevice_With_Valid_Pin_Must_Succeed_And_Audit()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("7777");

        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Super Admin",
            Role = UserRole.SystemAdministrator,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };

        var device = new HardwareDevice
        {
            Id = Guid.NewGuid(),
            DeviceCode = "HW-1005",
            Name = "Bar Receipt Printer",
            DeviceType = HardwareDeviceType.ReceiptPrinter,
            ConnectionType = HardwareConnectionType.NetworkTcp,
            ConnectionTarget = "192.168.1.50",
            IsActive = true
        };

        await context.Users.AddAsync(admin);
        await context.HardwareDevices.AddAsync(device);
        await context.SaveChangesAsync();

        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );
        var settingsProvider = new Magique.Infrastructure.Persistence.Services.SystemSettingsProvider(context);
        var pinVerifier = new StepUpPinVerifier(
            context,
            pinHasher,
            auditService,
            settingsProvider,
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<StepUpPinVerifier>()
        );

        var handler = new Magique.Application.Features.Settings.DeleteHardwareDeviceCommandHandler(context, auditService, pinVerifier);

        // Act 1: Invalid PIN fails
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new Magique.Application.Features.Settings.DeleteHardwareDeviceCommand(device.Id, admin.Id, "0000"), CancellationToken.None));

        // Act 2: Valid PIN succeeds
        var deleted = await handler.Handle(new Magique.Application.Features.Settings.DeleteHardwareDeviceCommand(device.Id, admin.Id, "7777"), CancellationToken.None);

        Assert.True(deleted);
        Assert.True(device.IsDeleted);

        var log = await context.SecurityAuditLogs
            .FirstOrDefaultAsync(l => l.Action == "DELETE_HARDWARE_DEVICE" && l.IsSuccess);
        Assert.NotNull(log);
        Assert.Contains("PinConfirmed\":true", log.MetadataJson);
    }
}
