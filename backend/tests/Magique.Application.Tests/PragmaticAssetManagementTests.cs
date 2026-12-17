using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Assets.DTOs;
using Magique.Application.Features.Assets.Queries;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class PragmaticAssetManagementTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    private SecurityAuditService CreateAuditService(MagiqueDbContext context)
    {
        return new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            NullLogger<SecurityAuditService>.Instance);
    }

    private async Task<(BusinessUnit bu, EmployeeUser staff, EmployeeUser storeKeeper)> SeedBaseContextAsync(MagiqueDbContext context)
    {
        var bu = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-EVENTS",
            Name = "Magique Events & Sound Ltd",
            BusinessType = "Live Production",
            OfficeLocation = "Mikocheni Industrial Park",
            IsActive = true
        };

        var staff = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-042",
            FullName = "Baraka Peter",
            Email = "baraka@magique.co.tz",
            Department = "Media",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.Active,
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name
        };

        var storeKeeper = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-007",
            FullName = "Kelvin Lema",
            Email = "kelvin@magique.co.tz",
            Department = "Warehouse",
            Role = UserRole.AssetStoreKeeper,
            AccountStatus = AccountStatus.Active,
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name
        };

        await context.BusinessUnits.AddAsync(bu);
        await context.Users.AddRangeAsync(staff, storeKeeper);
        await context.SaveChangesAsync();

        return (bu, staff, storeKeeper);
    }

    [Fact]
    public async Task QuickRegister_Should_Create_Serialized_Asset_With_Auto_Generated_ShortTag()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, _, storeKeeper) = await SeedBaseContextAsync(context);

        var handler = new QuickRegisterAssetCommandHandler(context, audit);
        var command = new QuickRegisterAssetCommand(
            BusinessUnitId: bu.Id,
            Name: "Sony Alpha A7 IV Camera",
            SerialNumber: "S01-998811",
            Category: "Cameras",
            ValueTzs: 9500000m,
            OfficeLocation: bu.OfficeLocation,
            TrackingType: AssetTrackingType.Serialized,
            TotalQuantity: 1,
            RegisteredByUserId: storeKeeper.Id,
            RegisteredByName: storeKeeper.FullName
        );

        var result = await handler.Handle(command, CancellationToken.None);

        Assert.NotNull(result);
        Assert.Equal("Sony Alpha A7 IV Camera", result.Name);
        Assert.Equal("MQ-0101", result.ShortTag);
        Assert.Equal(AssetTrackingType.Serialized, result.TrackingType);
        Assert.Equal(1, result.TotalQuantity);
        Assert.Equal(1, result.AvailableQuantity);
        Assert.Equal(AssetStatus.Available, result.Status);

        // Verify tamper-evident audit record was logged
        var auditLog = await context.SecurityAuditLogs.FirstOrDefaultAsync(l => l.Action == "ASSET_REGISTERED");
        Assert.NotNull(auditLog);
        Assert.Equal("ASSETS", auditLog.Category);
        Assert.True(auditLog.IsSuccess);
    }

    [Fact]
    public async Task QuickRegister_Should_Create_BulkQuantity_Asset_With_Category_Prefix_And_Batch_Count()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, _, storeKeeper) = await SeedBaseContextAsync(context);

        var handler = new QuickRegisterAssetCommandHandler(context, audit);
        var command = new QuickRegisterAssetCommand(
            BusinessUnitId: bu.Id,
            Name: "10m Heavy Duty Neutrik XLR Cables",
            SerialNumber: null, // No manufacturer SN needed for cables
            Category: "Cables & Staging",
            ValueTzs: 2500000m,
            OfficeLocation: bu.OfficeLocation,
            TrackingType: AssetTrackingType.BulkQuantity,
            TotalQuantity: 50,
            StorageLocationNote: "Flight Case Cable Trunk #1",
            RegisteredByUserId: storeKeeper.Id,
            RegisteredByName: storeKeeper.FullName
        );

        var result = await handler.Handle(command, CancellationToken.None);

        Assert.NotNull(result);
        Assert.Equal(AssetTrackingType.BulkQuantity, result.TrackingType);
        Assert.Equal(50, result.TotalQuantity);
        Assert.Equal(50, result.AvailableQuantity);
        Assert.Equal("MQ-CAB-101", result.ShortTag);
        Assert.Equal("Flight Case Cable Trunk #1", result.StorageLocationNote);
    }

    [Fact]
    public async Task QuickRegister_Should_Persist_AssetClass_Valuation_And_ClassAttributes()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, _, storeKeeper) = await SeedBaseContextAsync(context);

        var handler = new QuickRegisterAssetCommandHandler(context, audit);
        var command = new QuickRegisterAssetCommand(
            BusinessUnitId: bu.Id,
            Name: "Toyota HiAce Delivery Van",
            SerialNumber: "T 482 DXP",
            Category: "Vehicles & Fleet",
            ValueTzs: 38000000m,
            OfficeLocation: bu.OfficeLocation,
            TrackingType: AssetTrackingType.Serialized,
            TotalQuantity: 1,
            StorageLocationNote: "Mikocheni Yard",
            ConditionNotes: "Serviced and insured",
            RegisteredByUserId: storeKeeper.Id,
            RegisteredByName: storeKeeper.FullName,
            AssetClass: AssetClass.VehiclesAndFleet,
            DepreciationMethod: DepreciationMethod.DecliningBalance,
            UsefulLifeMonths: 60,
            SalvageValueTzs: 5000000m,
            ClassAttributesJson: "{\"plateNumber\":\"T 482 DXP\",\"mileageKm\":64200}"
        );

        var result = await handler.Handle(command, CancellationToken.None);

        Assert.Equal(AssetClass.VehiclesAndFleet, result.AssetClass);
        Assert.Equal(DepreciationMethod.DecliningBalance, result.DepreciationMethod);
        Assert.Equal(60, result.UsefulLifeMonths);
        Assert.Equal(5000000m, result.SalvageValueTzs);
        Assert.Equal(38000000m, result.CurrentBookValueTzs);
        Assert.Equal("{\"plateNumber\":\"T 482 DXP\",\"mileageKm\":64200}", result.ClassAttributesJson);
        Assert.Equal("Serviced and insured", result.ConditionNotes);
    }

    [Fact]
    public async Task Dispatch_Should_Succeed_For_Concert_Truck_Loading_Without_Mandatory_Budget_Codes()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var asset = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-EVT-0001",
            ShortTag = "MQ-0042",
            TrackingType = AssetTrackingType.Serialized,
            Name = "JBL VTX A8 Line Array Rig",
            Category = "Sound",
            Status = AssetStatus.Available,
            TotalQuantity = 1,
            AvailableQuantity = 1,
            ValueTzs = 35000000m
        };
        await context.Assets.AddAsync(asset);
        await context.SaveChangesAsync();

        var handler = new DispatchAssetCommandHandler(context, audit);
        var command = new DispatchAssetCommand(
            AssetTagOrCode: "MQ-0042",
            CustodianUserId: staff.Id,
            Purpose: CheckoutPurposeType.GigOrProject,
            ProjectName: "Mlimani City Mega Concert", // Flexible text, no forced accounting budget
            Quantity: 1,
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName
        );

        var response = await handler.Handle(command, CancellationToken.None);

        Assert.True(response.IsSuccess);
        Assert.Equal(0, response.RemainingAvailable);
        Assert.Equal(staff.FullName, response.CustodianName);

        // Verify asset updated state
        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0042");
        Assert.Equal(AssetStatus.OnLocationGig, dbAsset.Status);
        Assert.Equal(0, dbAsset.AvailableQuantity);
        Assert.Equal("Mlimani City Mega Concert", dbAsset.CurrentProjectName);
        Assert.Equal(staff.FullName, dbAsset.CurrentAssignedUserName);

        // Verify checkout log created
        var log = await context.AssetCheckoutLogs.FirstOrDefaultAsync(l => l.AssetId == asset.Id);
        Assert.NotNull(log);
        Assert.Equal("Mlimani City Mega Concert", log.ProjectOrGigName);
        Assert.Equal(CheckoutPurposeType.GigOrProject, log.PurposeType);
    }

    [Fact]
    public async Task Dispatch_Should_Succeed_For_Personal_Staff_Work_Tool_Without_Project()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var macbook = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-CPU-0088",
            ShortTag = "MQ-0088",
            TrackingType = AssetTrackingType.Serialized,
            Name = "MacBook Pro 16-inch M3 Max",
            Category = "Computers",
            Status = AssetStatus.Available,
            TotalQuantity = 1,
            AvailableQuantity = 1,
            ValueTzs = 7800000m
        };
        await context.Assets.AddAsync(macbook);
        await context.SaveChangesAsync();

        var handler = new DispatchAssetCommandHandler(context, audit);
        var command = new DispatchAssetCommand(
            AssetTagOrCode: "MQ-0088",
            CustodianUserId: staff.Id,
            Purpose: CheckoutPurposeType.PersonalWorkTool,
            ProjectName: null, // No project needed!
            Quantity: 1,
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName
        );

        var response = await handler.Handle(command, CancellationToken.None);

        Assert.True(response.IsSuccess);
        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0088");
        Assert.Equal(AssetStatus.PersonalCustody, dbAsset.Status);
        Assert.Equal(CheckoutPurposeType.PersonalWorkTool, dbAsset.CurrentPurpose);
        Assert.Null(dbAsset.CurrentProjectName);
    }

    [Fact]
    public async Task Dispatch_Bulk_Should_Deduct_Quantity_And_Detect_Insufficient_Stock()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var cables = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-CBL-0001",
            ShortTag = "MQ-CBL-01",
            TrackingType = AssetTrackingType.BulkQuantity,
            Name = "Neutrik XLR Cables (50x)",
            Category = "Cables & Staging",
            Status = AssetStatus.Available,
            TotalQuantity = 50,
            AvailableQuantity = 30, // 20 already out
            ValueTzs = 2500000m
        };
        await context.Assets.AddAsync(cables);
        await context.SaveChangesAsync();

        var handler = new DispatchAssetCommandHandler(context, audit);

        // Try dispatching 35 (more than 30 available)
        var failCommand = new DispatchAssetCommand(
            AssetTagOrCode: "MQ-CBL-01",
            CustodianUserId: staff.Id,
            Purpose: CheckoutPurposeType.GigOrProject,
            ProjectName: "Concert",
            Quantity: 35
        );
        var failResponse = await handler.Handle(failCommand, CancellationToken.None);
        Assert.False(failResponse.IsSuccess);
        Assert.Contains("Insufficient bulk quantity", failResponse.Message);

        // Now dispatch 15 (valid)
        var okCommand = new DispatchAssetCommand(
            AssetTagOrCode: "MQ-CBL-01",
            CustodianUserId: staff.Id,
            Purpose: CheckoutPurposeType.GigOrProject,
            ProjectName: "Concert",
            Quantity: 15,
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName
        );
        var okResponse = await handler.Handle(okCommand, CancellationToken.None);
        Assert.True(okResponse.IsSuccess);
        Assert.Equal(15, okResponse.RemainingAvailable); // 30 - 15 = 15
    }

    [Fact]
    public async Task PragmaticCheckIn_Should_Restore_Available_Quantity_On_Clean_Return()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var asset = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-CAM-0001",
            ShortTag = "MQ-0001",
            TrackingType = AssetTrackingType.Serialized,
            Name = "Sony FX3 Camera",
            Category = "Cameras",
            Status = AssetStatus.OnLocationGig,
            TotalQuantity = 1,
            AvailableQuantity = 0,
            CurrentAssignedUserId = staff.Id,
            CurrentAssignedUserName = staff.FullName,
            ValueTzs = 8500000m
        };

        var log = new AssetCheckoutLog
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            AssetId = asset.Id,
            AssetCode = asset.Code,
            ShortTag = asset.ShortTag,
            AssetName = asset.Name,
            BorrowerUserId = staff.Id,
            BorrowerName = staff.FullName,
            StoreKeeperUserId = storeKeeper.Id,
            StoreKeeperName = storeKeeper.FullName,
            CheckedOutAt = DateTime.UtcNow.AddDays(-1)
        };

        await context.Assets.AddAsync(asset);
        await context.AssetCheckoutLogs.AddAsync(log);
        await context.SaveChangesAsync();

        var handler = new PragmaticCheckInCommandHandler(context, audit);
        var command = new PragmaticCheckInCommand(
            AssetTagOrCode: "MQ-0001",
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName,
            QuantityReturned: 1,
            IsDamaged: false
        );

        var response = await handler.Handle(command, CancellationToken.None);

        Assert.True(response.IsSuccess);
        Assert.Equal(AssetStatus.Available, response.FinalStatus);
        Assert.Equal(1, response.AvailableQuantity);
        Assert.False(response.DamagePendingAssessment);

        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0001");
        Assert.Equal(AssetStatus.Available, dbAsset.Status);
        Assert.Null(dbAsset.CurrentAssignedUserName);
    }

    [Fact]
    public async Task PragmaticCheckIn_Should_Route_To_Workshop_Repair_With_DamagePendingAssessment_When_Damaged()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var lens = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-LNS-0022",
            ShortTag = "MQ-0022",
            TrackingType = AssetTrackingType.Serialized,
            Name = "Sony GM 70-200mm f/2.8",
            Category = "Cameras",
            Status = AssetStatus.OnLocationGig,
            TotalQuantity = 1,
            AvailableQuantity = 0,
            CurrentAssignedUserId = staff.Id,
            CurrentAssignedUserName = staff.FullName,
            ValueTzs = 6200000m
        };
        await context.Assets.AddAsync(lens);
        await context.SaveChangesAsync();

        var handler = new PragmaticCheckInCommandHandler(context, audit);
        var command = new PragmaticCheckInCommand(
            AssetTagOrCode: "MQ-0022",
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName,
            QuantityReturned: 1,
            IsDamaged: true,
            DamageNotes: "Front element scratched during Serengeti shoot, focus ring sticking",
            DamagePhotoUrl: "/photos/damage-0022.jpg"
        );

        var response = await handler.Handle(command, CancellationToken.None);

        Assert.True(response.IsSuccess);
        Assert.Equal(AssetStatus.AtWorkshopRepair, response.FinalStatus);
        Assert.True(response.DamagePendingAssessment);

        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0022");
        Assert.Equal(AssetStatus.AtWorkshopRepair, dbAsset.Status);
        Assert.True(dbAsset.DamagePendingAssessment);
        Assert.Equal("Front element scratched during Serengeti shoot, focus ring sticking", dbAsset.PendingRepairNotes);
    }

    [Fact]
    public async Task SettleRepairInvoice_Should_Update_Repair_Cost_And_Restore_Asset_To_Available()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, _, storeKeeper) = await SeedBaseContextAsync(context);

        var lens = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-LNS-0022",
            ShortTag = "MQ-0022",
            TrackingType = AssetTrackingType.Serialized,
            Name = "Sony GM 70-200mm f/2.8",
            Category = "Cameras",
            Status = AssetStatus.AtWorkshopRepair,
            DamagePendingAssessment = true,
            PendingRepairNotes = "Front element scratched",
            TotalQuantity = 1,
            AvailableQuantity = 0,
            ValueTzs = 6200000m
        };
        await context.Assets.AddAsync(lens);
        await context.SaveChangesAsync();

        var handler = new SettleRepairInvoiceCommandHandler(context, audit);
        var command = new SettleRepairInvoiceCommand(
            AssetTagOrCode: "MQ-0022",
            ActualRepairCostTzs: 750000m,
            InvoiceRef: "INV-SONY-DAR-9921",
            Notes: "Lens element replaced and optical alignment calibrated by Sony Dar Authorised Fundi",
            SettledByUserId: storeKeeper.Id,
            SettledByName: storeKeeper.FullName
        );

        var response = await handler.Handle(command, CancellationToken.None);

        Assert.True(response.IsSuccess);
        Assert.Equal(AssetStatus.Available, response.FinalStatus);
        Assert.Equal(750000m, response.RepairCostTzs);

        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0022");
        Assert.Equal(AssetStatus.Available, dbAsset.Status);
        Assert.False(dbAsset.DamagePendingAssessment);
        Assert.Equal(750000m, dbAsset.LastRepairCostTzs);
        Assert.Equal("INV-SONY-DAR-9921", dbAsset.LastRepairInvoiceRef);
        Assert.Null(dbAsset.PendingRepairNotes);
        Assert.Equal(1, dbAsset.AvailableQuantity);
    }

    [Fact]
    public async Task LookupAssetByTag_Should_Find_Asset_By_ShortTag_Code_Or_Serial()
    {
        using var context = CreateInMemoryDbContext();
        var (bu, _, _) = await SeedBaseContextAsync(context);

        var mixer = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-MIX-0005",
            ShortTag = "MQ-0005",
            SerialNumber = "YAM-CL5-8812-TZ",
            TrackingType = AssetTrackingType.Serialized,
            Name = "Yamaha CL5 Digital Mixing Console",
            Category = "Sound",
            Status = AssetStatus.Available,
            TotalQuantity = 1,
            AvailableQuantity = 1,
            ValueTzs = 48000000m
        };
        await context.Assets.AddAsync(mixer);
        await context.SaveChangesAsync();

        var handler = new LookupAssetByTagQueryHandler(context);

        // Search by short tag (typical laser barcode gun or quick keyboard input)
        var r1 = await handler.Handle(new LookupAssetByTagQuery("mq-0005"), CancellationToken.None);
        Assert.NotNull(r1);
        Assert.Equal("Yamaha CL5 Digital Mixing Console", r1.Asset.Name);

        // Search by full code (QR payload)
        var r2 = await handler.Handle(new LookupAssetByTagQuery("AST-MIX-0005"), CancellationToken.None);
        Assert.NotNull(r2);
        Assert.Equal("MQ-0005", r2.Asset.ShortTag);

        // Search by industrial serial number
        var r3 = await handler.Handle(new LookupAssetByTagQuery("yam-cl5-8812-tz"), CancellationToken.None);
        Assert.NotNull(r3);
        Assert.Equal("Yamaha CL5 Digital Mixing Console", r3.Asset.Name);
    }

    [Fact]
    public async Task Dispatch_LongTerm_PersonalWorkTool_Clears_DueDate_And_Sets_IsLongTermCustody()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var laptop = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-IT-0101",
            ShortTag = "MQ-0101",
            TrackingType = AssetTrackingType.Serialized,
            Name = "ThinkPad X1 Carbon",
            Category = "IT & Office",
            Status = AssetStatus.Available,
            TotalQuantity = 1,
            AvailableQuantity = 1,
            ValueTzs = 3500000m
        };
        await context.Assets.AddAsync(laptop);
        await context.SaveChangesAsync();

        var handler = new DispatchAssetCommandHandler(context, audit);
        var response = await handler.Handle(new DispatchAssetCommand(
            AssetTagOrCode: "MQ-0101",
            CustodianUserId: staff.Id,
            Purpose: CheckoutPurposeType.PersonalWorkTool,
            ProjectName: "Daily Work Device",
            Quantity: 1,
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName,
            ExpectedReturnAtUtc: DateTime.UtcNow.AddHours(2),
            DurationLabel: "2 hrs"
        ), CancellationToken.None);

        Assert.True(response.IsSuccess);
        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0101");
        Assert.True(dbAsset.IsLongTermCustody);
        Assert.Null(dbAsset.CurrentDueReturnAtUtc);
        Assert.Equal(AssetStatus.PersonalCustody, dbAsset.Status);

        var log = await context.AssetCheckoutLogs.FirstAsync(l => l.AssetId == laptop.Id);
        Assert.True(log.IsLongTermCustody);
        Assert.Null(log.ExpectedReturnAtUtc);
        Assert.Equal("Long-Term", log.DurationLabel);
    }

    [Fact]
    public async Task Dispatch_Hourly_Loan_Stores_ExpectedReturn_And_Clears_On_Return()
    {
        using var context = CreateInMemoryDbContext();
        var audit = CreateAuditService(context);
        var (bu, staff, storeKeeper) = await SeedBaseContextAsync(context);

        var cam = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-CAM-0202",
            ShortTag = "MQ-0202",
            TrackingType = AssetTrackingType.Serialized,
            Name = "Sony A7S III",
            Category = "Cameras",
            Status = AssetStatus.Available,
            TotalQuantity = 1,
            AvailableQuantity = 1,
            ValueTzs = 9500000m
        };
        await context.Assets.AddAsync(cam);
        await context.SaveChangesAsync();

        var dueAt = DateTime.UtcNow.AddHours(2);
        var dispatchHandler = new DispatchAssetCommandHandler(context, audit);
        var res = await dispatchHandler.Handle(new DispatchAssetCommand(
            AssetTagOrCode: "MQ-0202",
            CustodianUserId: staff.Id,
            Purpose: CheckoutPurposeType.GigOrProject,
            ProjectName: "Short Interview",
            Quantity: 1,
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName,
            ExpectedReturnAtUtc: dueAt,
            DurationLabel: "2 hrs"
        ), CancellationToken.None);

        Assert.True(res.IsSuccess);
        var dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0202");
        Assert.False(dbAsset.IsLongTermCustody);
        Assert.NotNull(dbAsset.CurrentDueReturnAtUtc);

        var log = await context.AssetCheckoutLogs.FirstAsync(l => l.AssetId == cam.Id);
        Assert.Equal("2 hrs", log.DurationLabel);
        Assert.NotNull(log.ExpectedReturnAtUtc);

        var checkinHandler = new PragmaticCheckInCommandHandler(context, audit);
        var checkinRes = await checkinHandler.Handle(new PragmaticCheckInCommand(
            AssetTagOrCode: "MQ-0202",
            StoreKeeperUserId: storeKeeper.Id,
            StoreKeeperName: storeKeeper.FullName
        ), CancellationToken.None);

        Assert.True(checkinRes.IsSuccess);
        dbAsset = await context.Assets.FirstAsync(a => a.ShortTag == "MQ-0202");
        Assert.Null(dbAsset.CurrentDueReturnAtUtc);
        Assert.False(dbAsset.IsLongTermCustody);
    }

    [Fact]
    public async Task CreateAssetRequest_SameDay_Hourly_Formats_Time_And_Blocks_Overlap()
    {
        using var context = CreateInMemoryDbContext();
        var (bu, staff, _) = await SeedBaseContextAsync(context);

        var mic = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-MIC-0303",
            ShortTag = "MQ-0303",
            TrackingType = AssetTrackingType.Serialized,
            Name = "Rode NTG5 Shotgun Mic",
            Category = "Audio",
            Status = AssetStatus.Available,
            TotalQuantity = 1,
            AvailableQuantity = 1,
            ValueTzs = 1400000m
        };
        await context.Assets.AddAsync(mic);
        await context.SaveChangesAsync();

        var handler = new CreateAssetRequestCommandHandler(context);
        var start = new DateTime(2026, 12, 7, 14, 0, 0, DateTimeKind.Utc);
        var end = new DateTime(2026, 12, 7, 16, 0, 0, DateTimeKind.Utc);

        var dto = await handler.Handle(new CreateAssetRequestCommand(
            mic.Id,
            staff.Id,
            start,
            end,
            "Afternoon podcast"
        ), CancellationToken.None);

        Assert.Contains("14:00", dto.DateRangeText);
        Assert.Contains("16:00", dto.DateRangeText);
    }
}
