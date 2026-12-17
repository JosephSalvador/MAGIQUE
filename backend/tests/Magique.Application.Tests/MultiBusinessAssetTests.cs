using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Assets.Queries;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class MultiBusinessAssetTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Checkout_Should_Reject_When_Borrower_Attempts_Cross_Business_Checkout()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();

        var buMedia = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-MEDIA",
            Name = "Magique Media & Film Studios Ltd",
            BusinessType = "Production",
            OfficeLocation = "Masaki",
            IsActive = true
        };

        var buLounge = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-LOUNGE",
            Name = "Magique Luxury Lounge Ltd",
            BusinessType = "Hospitality",
            OfficeLocation = "Oysterbay",
            IsActive = true
        };

        await context.BusinessUnits.AddRangeAsync(buMedia, buLounge);

        // Asset belongs to Magique Media
        var camera = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = buMedia.Id,
            BusinessUnitName = buMedia.Name,
            OfficeLocation = buMedia.OfficeLocation,
            Code = "AST-CAM-0099",
            Name = "Sony FX6 Cinema Camera",
            SerialNumber = "FX6-9901-TZ",
            Category = "Cameras",
            Status = AssetStatus.Available,
            ValueTzs = 14500000m
        };
        await context.Assets.AddAsync(camera);

        // Store keeper at Media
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

        // Borrower is from Magique Lounge (Hospitality branch staff)
        var (pinHash, pinSalt) = pinHasher.HashPin("5555");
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
            BusinessUnitName = buLounge.Name,
            PinHash = pinHash,
            PinSalt = pinSalt
        };

        await context.Users.AddRangeAsync(storeKeeper, loungeBorrower);
        await context.SaveChangesAsync();

        var handler = new CheckoutHandshakeCommandHandler(context, pinHasher);
        var command = new CheckoutHandshakeCommand(
            camera.Code,
            loungeBorrower.Id,
            storeKeeper.Id,
            "5555"
        );

        // Act
        var result = await handler.Handle(command, CancellationToken.None);

        // Assert
        Assert.False(result.IsSuccess);
        Assert.Contains("Cross-business checkout prohibited", result.Message);
        Assert.Equal(AssetStatus.Available, camera.Status);
    }

    [Fact]
    public async Task Checkout_Should_Succeed_When_Same_Business_And_Pin_Is_Verified()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();

        var buMedia = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-MEDIA",
            Name = "Magique Media & Film Studios Ltd",
            BusinessType = "Production",
            OfficeLocation = "Masaki",
            IsActive = true
        };
        await context.BusinessUnits.AddAsync(buMedia);

        var camera = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = buMedia.Id,
            BusinessUnitName = buMedia.Name,
            OfficeLocation = buMedia.OfficeLocation,
            Code = "AST-CAM-0048",
            Name = "Sony Alpha A7 IV Camera",
            SerialNumber = "S01-7483926-KT",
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

        var (pinHash, pinSalt) = pinHasher.HashPin("1234");
        var mediaBorrower = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-017",
            FullName = "Joel Mrema",
            Email = "joel@magicalnetwork.co.tz",
            Department = "Production & Media",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.Active,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = buMedia.Id,
            BusinessUnitName = buMedia.Name,
            PinHash = pinHash,
            PinSalt = pinSalt
        };

        await context.Users.AddRangeAsync(storeKeeper, mediaBorrower);
        await context.SaveChangesAsync();

        var handler = new CheckoutHandshakeCommandHandler(context, pinHasher);
        var command = new CheckoutHandshakeCommand(
            camera.Code,
            mediaBorrower.Id,
            storeKeeper.Id,
            "1234"
        );

        // Act
        var result = await handler.Handle(command, CancellationToken.None);

        // Assert
        Assert.True(result.IsSuccess);
        Assert.Contains("Digital Handshake verified", result.Message);
        Assert.Equal(AssetStatus.PersonalCustody, camera.Status);
        Assert.Equal(mediaBorrower.Id, camera.CurrentAssignedUserId);
        Assert.Equal(mediaBorrower.FullName, camera.CurrentAssignedUserName);
    }

    [Fact]
    public async Task Owner_Consolidated_Summary_Should_Aggregate_All_Businesses_And_Assets()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();

        var buMedia = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Media", OfficeLocation = "Masaki" };
        var buLounge = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-LOUNGE", Name = "Magique Lounge", BusinessType = "Hospitality", OfficeLocation = "Oysterbay" };
        var buEvents = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-EVENTS", Name = "Magique Events", BusinessType = "Events", OfficeLocation = "Mikocheni" };

        await context.BusinessUnits.AddRangeAsync(buMedia, buLounge, buEvents);

        // Seed assets in different business units
        await context.Assets.AddRangeAsync(
            new AssetItem { Id = Guid.NewGuid(), BusinessUnitId = buMedia.Id, BusinessUnitName = buMedia.Name, OfficeLocation = buMedia.OfficeLocation, Code = "AST-1", Name = "Camera 1", SerialNumber = "SN-1", Category = "Cameras", ValueTzs = 10000000m },
            new AssetItem { Id = Guid.NewGuid(), BusinessUnitId = buMedia.Id, BusinessUnitName = buMedia.Name, OfficeLocation = buMedia.OfficeLocation, Code = "AST-2", Name = "Camera 2", SerialNumber = "SN-2", Category = "Cameras", ValueTzs = 5000000m },
            new AssetItem { Id = Guid.NewGuid(), BusinessUnitId = buLounge.Id, BusinessUnitName = buLounge.Name, OfficeLocation = buLounge.OfficeLocation, Code = "AST-3", Name = "Espresso Machine", SerialNumber = "SN-3", Category = "Equipment", ValueTzs = 25000000m },
            new AssetItem { Id = Guid.NewGuid(), BusinessUnitId = buEvents.Id, BusinessUnitName = buEvents.Name, OfficeLocation = buEvents.OfficeLocation, Code = "AST-4", Name = "Line Array System", SerialNumber = "SN-4", Category = "Audio", ValueTzs = 40000000m }
        );

        await context.SaveChangesAsync();

        var handler = new GetOwnerConsolidatedAssetsSummaryQueryHandler(context);

        // Act
        var summary = await handler.Handle(new GetOwnerConsolidatedAssetsSummaryQuery(), CancellationToken.None);

        // Assert
        Assert.Equal(3, summary.TotalBusinessesCount);
        Assert.Equal(4, summary.TotalAssetsCount);
        Assert.Equal(80000000m, summary.TotalGroupAssetValueTzs); // 10M + 5M + 25M + 40M
        Assert.Equal(3, summary.BusinessBreakdown.Count);

        var mediaBreakdown = summary.BusinessBreakdown.First(b => b.Code == "MQ-MEDIA");
        Assert.Equal(2, mediaBreakdown.TotalAssetsCount);
        Assert.Equal(15000000m, mediaBreakdown.TotalAssetValueTzs);

        var loungeBreakdown = summary.BusinessBreakdown.First(b => b.Code == "MQ-LOUNGE");
        Assert.Equal(1, loungeBreakdown.TotalAssetsCount);
        Assert.Equal(25000000m, loungeBreakdown.TotalAssetValueTzs);
    }
}
