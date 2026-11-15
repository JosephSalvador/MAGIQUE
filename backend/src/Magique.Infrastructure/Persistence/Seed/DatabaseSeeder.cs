using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence.Seed;

public static class DatabaseSeeder
{
    public static async Task SeedInitialUsersAsync(
        MagiqueDbContext context,
        IPasswordHasher passwordHasher,
        IPinHasher pinHasher)
    {
        // 1. Seed Business Units (Multi-Tenant Companies / Offices)
        var buMediaId = Guid.Parse("11111111-1111-1111-1111-111111111111");
        var buLoungeId = Guid.Parse("22222222-2222-2222-2222-222222222222");
        var buEventsId = Guid.Parse("33333333-3333-3333-3333-333333333333");

        if (!await context.BusinessUnits.AnyAsync())
        {
            var businessUnits = new List<BusinessUnit>
            {
                new()
                {
                    Id = buMediaId,
                    Code = "MQ-MEDIA",
                    Name = "Magique Media & Film Studios Ltd",
                    BusinessType = "Production & Creative",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    TaxIdentificationNumber = "104-982-311",
                    Currency = "TZS",
                    IsActive = true
                },
                new()
                {
                    Id = buLoungeId,
                    Code = "MQ-LOUNGE",
                    Name = "Magique Luxury Lounge Ltd",
                    BusinessType = "Hospitality & Beverage",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    TaxIdentificationNumber = "104-982-312",
                    Currency = "TZS",
                    IsActive = true
                },
                new()
                {
                    Id = buEventsId,
                    Code = "MQ-EVENTS",
                    Name = "Magique Events & Sound Ltd",
                    BusinessType = "Stage, Sound & Lighting",
                    OfficeLocation = "Mikocheni Industrial Park, Dar es Salaam",
                    TaxIdentificationNumber = "104-982-313",
                    Currency = "TZS",
                    IsActive = true
                }
            };

            await context.BusinessUnits.AddRangeAsync(businessUnits);
            await context.SaveChangesAsync();
        }

        // 2. Seed Users if table is empty
        if (!await context.Users.AnyAsync())
        {
            var defaultPassword = "Password123!";
            var (passwordHash, passwordSalt) = passwordHasher.HashPassword(defaultPassword);

            var defaultPin = "1234";
            var (pinHash, pinSalt) = pinHasher.HashPin(defaultPin);

            var personas = new List<EmployeeUser>
            {
                // Group Owner / Managing Director (Global Scope - consolidated view across all businesses)
                new()
                {
                    EmployeeCode = "EMP-001",
                    FullName = "Amara Mushi",
                    Initials = "AM",
                    Email = "amara@magicalnetwork.co.tz",
                    Department = "Executive Governance",
                    Role = UserRole.ManagingDirector,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.Global,
                    BusinessUnitId = null,
                    BusinessUnitName = "Magique Group Holding",
                    OfficeLocation = "Group HQ, Masaki",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Magique Media: Department Head
                new()
                {
                    EmployeeCode = "EMP-003",
                    FullName = "Sarah Mwakyusa",
                    Initials = "SM",
                    Email = "sarah@magicalnetwork.co.tz",
                    Department = "Production & Media",
                    Role = UserRole.DepartmentHead,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Magique Media: Asset Store Keeper
                new()
                {
                    EmployeeCode = "EMP-008",
                    FullName = "Kelvin Lema",
                    Initials = "KL",
                    Email = "kelvin@magicalnetwork.co.tz",
                    Department = "Operations",
                    Role = UserRole.AssetStoreKeeper,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Magique Media: Employee Requester
                new()
                {
                    EmployeeCode = "EMP-017",
                    FullName = "Joel Mrema",
                    Initials = "JM",
                    Email = "joel@magicalnetwork.co.tz",
                    Department = "Production & Media",
                    Role = UserRole.EmployeeRequester,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Global Central Logistics Manager
                new()
                {
                    EmployeeCode = "EMP-009",
                    FullName = "David Kweka",
                    Initials = "DK",
                    Email = "david@magicalnetwork.co.tz",
                    Department = "Logistics",
                    Role = UserRole.MainStoreManager,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.Global,
                    BusinessUnitId = null,
                    BusinessUnitName = "Central Logistics Hub",
                    OfficeLocation = "Mikocheni Central Store",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Magique Lounge: Bar Operations Manager
                new()
                {
                    EmployeeCode = "EMP-010",
                    FullName = "Rehema Salum",
                    Initials = "RS",
                    Email = "rehema@magicalnetwork.co.tz",
                    Department = "Hospitality",
                    Role = UserRole.BarOperationsManager,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Magique Lounge: Waiter / Floor Staff
                new()
                {
                    EmployeeCode = "EMP-011",
                    FullName = "Amina Bakari",
                    Initials = "AB",
                    Email = "amina@magicalnetwork.co.tz",
                    Department = "Floor Service",
                    Role = UserRole.WaiterFloorStaff,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Magique Lounge: Front Bar Bartender
                new()
                {
                    EmployeeCode = "EMP-024",
                    FullName = "Joseph Mallya",
                    Initials = "JM",
                    Email = "joseph@magicalnetwork.co.tz",
                    Department = "Bar Dispensing",
                    Role = UserRole.FrontBarBartender,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Finance: Accountant Billing (Global)
                new()
                {
                    EmployeeCode = "EMP-005",
                    FullName = "Neema Joseph",
                    Initials = "NJ",
                    Email = "neema@magicalnetwork.co.tz",
                    Department = "Finance",
                    Role = UserRole.AccountantBilling,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.Global,
                    BusinessUnitId = null,
                    BusinessUnitName = "Magique Group Holding",
                    OfficeLocation = "Group HQ, Masaki",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Audit & Compliance: Inventory Auditor (Global)
                new()
                {
                    EmployeeCode = "EMP-014",
                    FullName = "Emmanuel Kato",
                    Initials = "EK",
                    Email = "emmanuel@magicalnetwork.co.tz",
                    Department = "Audit & Compliance",
                    Role = UserRole.InventoryAuditor,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.Global,
                    BusinessUnitId = null,
                    BusinessUnitName = "Magique Group Holding",
                    OfficeLocation = "Group HQ, Masaki",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // IT & Security: System Administrator (Global)
                new()
                {
                    EmployeeCode = "EMP-015",
                    FullName = "Linda Joseph",
                    Initials = "LJ",
                    Email = "linda@magicalnetwork.co.tz",
                    Department = "IT & Security",
                    Role = UserRole.SystemAdministrator,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.Global,
                    BusinessUnitId = null,
                    BusinessUnitName = "Magique Group Holding",
                    OfficeLocation = "Group HQ, Masaki",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                },
                // Self-Registered Staff Awaiting Activation (Pending Gate - 0 Modules Access)
                new()
                {
                    EmployeeCode = "REG-2026-001",
                    FullName = "Rashid Ally",
                    Initials = "RA",
                    Email = "rashid.ally@magicalnetwork.co.tz",
                    Department = "Production & Media",
                    Role = UserRole.EmployeeRequester,
                    AccountStatus = AccountStatus.PendingActivation,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    IsLocked = false
                }
            };

            await context.Users.AddRangeAsync(personas);
            await context.SaveChangesAsync();
        }

        // 3. Seed Assets if table is empty
        if (!await context.Assets.AnyAsync())
        {
            var assets = new List<AssetItem>
            {
                // Magique Media Assets
                new()
                {
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    Code = "AST-CAM-0048",
                    ShortTag = "MQ-0001",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "Sony Alpha A7 IV Camera",
                    SerialNumber = "S01-7483926-KT",
                    Category = "Cameras",
                    Status = AssetStatus.Available,
                    TotalQuantity = 1,
                    AvailableQuantity = 1,
                    ValueTzs = 9800000m,
                    ConditionNotes = "Sensor clean, includes 2x battery & cage"
                },
                new()
                {
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    Code = "AST-CPU-0019",
                    ShortTag = "MQ-0002",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "MacBook Pro 16-inch M3 Max",
                    SerialNumber = "C02-2291848-MP",
                    Category = "Computers",
                    Status = AssetStatus.PersonalCustody,
                    TotalQuantity = 1,
                    AvailableQuantity = 0,
                    CurrentPurpose = CheckoutPurposeType.PersonalWorkTool,
                    ValueTzs = 7400000m,
                    CurrentAssignedUserName = "Baraka Peter"
                },
                new()
                {
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    Code = "AST-LNS-0031",
                    ShortTag = "MQ-0003",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "Sony FE 24–70mm f/2.8 GM II",
                    SerialNumber = "SEL-774930-L",
                    Category = "Cameras",
                    Status = AssetStatus.AtWorkshopRepair,
                    DamagePendingAssessment = true,
                    TotalQuantity = 1,
                    AvailableQuantity = 0,
                    ValueTzs = 5400000m,
                    PendingRepairNotes = "Front element scratched on location",
                    ConditionNotes = "Front element scratched on location"
                },
                new()
                {
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    Code = "AST-GMB-0007",
                    ShortTag = "MQ-0004",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "DJI Ronin RS 3 Pro Gimbal",
                    SerialNumber = "DJI-204845-RS",
                    Category = "Cameras",
                    Status = AssetStatus.Maintenance,
                    TotalQuantity = 1,
                    AvailableQuantity = 0,
                    ValueTzs = 2800000m,
                    ConditionNotes = "Axis motor recalibration scheduled"
                },
                new()
                {
                    BusinessUnitId = buMediaId,
                    BusinessUnitName = "Magique Media & Film Studios Ltd",
                    OfficeLocation = "Masaki Creative Hub, Dar es Salaam",
                    Code = "AST-VEH-0002",
                    ShortTag = "MQ-0005",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "Toyota Hilux Production Vehicle",
                    SerialNumber = "AHT-88321-CH",
                    Category = "Vehicles",
                    Status = AssetStatus.OnLocationGig,
                    TotalQuantity = 1,
                    AvailableQuantity = 0,
                    CurrentPurpose = CheckoutPurposeType.GigOrProject,
                    CurrentProjectName = "Mlimani City Concert",
                    ValueTzs = 65000000m,
                    CurrentAssignedUserName = "Peter John"
                },

                // Magique Lounge Assets
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    Code = "AST-LNG-0001",
                    ShortTag = "MQ-0006",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "La Marzocco Linea PB Espresso Machine",
                    SerialNumber = "LM-99201-IT",
                    Category = "Hospitality Equipment",
                    Status = AssetStatus.Available,
                    TotalQuantity = 1,
                    AvailableQuantity = 1,
                    ValueTzs = 34500000m,
                    ConditionNotes = "Full boiler inspection complete, calibrated pressure"
                },
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    Code = "AST-LNG-0002",
                    ShortTag = "MQ-0007",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "Dual-Screen Touch POS Terminal",
                    SerialNumber = "POS-44021-TZ",
                    Category = "Computers",
                    Status = AssetStatus.InUse,
                    TotalQuantity = 1,
                    AvailableQuantity = 0,
                    CurrentPurpose = CheckoutPurposeType.FacilityArea,
                    ValueTzs = 3200000m,
                    CurrentAssignedUserName = "Front Bar"
                },
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    Code = "AST-LNG-0003",
                    ShortTag = "MQ-0008",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "Pioneer DJ DJM-A9 Club Mixer & CDJ Rig",
                    SerialNumber = "PIO-7731-DJ",
                    Category = "Instruments",
                    Status = AssetStatus.Available,
                    TotalQuantity = 1,
                    AvailableQuantity = 1,
                    ValueTzs = 18900000m,
                    ConditionNotes = "Flight case included, firmware v1.12"
                },

                // Magique Events Assets
                new()
                {
                    BusinessUnitId = buEventsId,
                    BusinessUnitName = "Magique Events & Sound Ltd",
                    OfficeLocation = "Mikocheni Industrial Park, Dar es Salaam",
                    Code = "AST-EVT-0001",
                    ShortTag = "MQ-0009",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "JBL VTX A8 Dual 8-inch Line Array System",
                    SerialNumber = "JBL-88019-VTX",
                    Category = "Instruments",
                    Status = AssetStatus.Available,
                    TotalQuantity = 1,
                    AvailableQuantity = 1,
                    ValueTzs = 42000000m,
                    ConditionNotes = "Includes touring rack and crown amplifiers"
                },
                new()
                {
                    BusinessUnitId = buEventsId,
                    BusinessUnitName = "Magique Events & Sound Ltd",
                    OfficeLocation = "Mikocheni Industrial Park, Dar es Salaam",
                    Code = "AST-GTR-0012",
                    ShortTag = "MQ-0010",
                    TrackingType = AssetTrackingType.Serialized,
                    Name = "Fender Player Stratocaster",
                    SerialNumber = "FMX-881240-A",
                    Category = "Instruments",
                    Status = AssetStatus.Available,
                    TotalQuantity = 1,
                    AvailableQuantity = 1,
                    ValueTzs = 3200000m,
                    ConditionNotes = "Hard case included, fresh strings"
                },

                // Bulk Quantity Gear (Cables, Stands, Power Reels)
                new()
                {
                    BusinessUnitId = buEventsId,
                    BusinessUnitName = "Magique Events & Sound Ltd",
                    OfficeLocation = "Mikocheni Industrial Park, Dar es Salaam",
                    Code = "AST-CBL-0001",
                    ShortTag = "MQ-CBL-01",
                    TrackingType = AssetTrackingType.BulkQuantity,
                    Name = "10m Heavy-Duty Neutrik XLR Cables (Batch of 50)",
                    SerialNumber = "BULK-NEU-XLR10",
                    Category = "Cables & Staging",
                    Status = AssetStatus.Available,
                    TotalQuantity = 50,
                    AvailableQuantity = 50,
                    ValueTzs = 2500000m,
                    StorageLocationNote = "Flight Case Cable Trunk #1",
                    ConditionNotes = "Tested with cable tester, color-coded yellow rings"
                },
                new()
                {
                    BusinessUnitId = buEventsId,
                    BusinessUnitName = "Magique Events & Sound Ltd",
                    OfficeLocation = "Mikocheni Industrial Park, Dar es Salaam",
                    Code = "AST-STD-0001",
                    ShortTag = "MQ-STD-01",
                    TrackingType = AssetTrackingType.BulkQuantity,
                    Name = "K&M Heavy Duty Boom Microphone Stands",
                    SerialNumber = "BULK-KM-21020",
                    Category = "Cables & Staging",
                    Status = AssetStatus.Available,
                    TotalQuantity = 20,
                    AvailableQuantity = 20,
                    ValueTzs = 1800000m,
                    StorageLocationNote = "Stand Bag Rack Mikocheni",
                    ConditionNotes = "All clutches tight, rubber feet intact"
                }
            };

            await context.Assets.AddRangeAsync(assets);
            await context.SaveChangesAsync();
        }

        // 4. Seed Asset Requests if empty
        if (!await context.AssetRequests.AnyAsync())
        {
            var assets = await context.Assets.OrderBy(a => a.Code).ToListAsync();
            if (assets.Count > 0)
            {
                var camera = assets[0];
                var guitar = assets.FirstOrDefault(a => a.Code == "MQ-0010") ?? assets[0];
                var macbook = assets.FirstOrDefault(a => a.Code == "MQ-0002") ?? assets[0];

                var requester = await context.Users.FirstOrDefaultAsync(u => u.EmployeeCode == "EMP-017")
                                ?? await context.Users.FirstAsync();

                var requests = new List<AssetRequest>
                {
                    new()
                    {
                        BusinessUnitId = camera.BusinessUnitId,
                        BusinessUnitName = camera.BusinessUnitName,
                        OfficeLocation = camera.OfficeLocation,
                        RequestCode = "AR-2026-041",
                        AssetId = camera.Id,
                        AssetName = camera.Name,
                        AssetValueTzs = camera.ValueTzs,
                        RequesterUserId = requester.Id,
                        RequesterName = "Joel Mrema",
                        RequesterInitials = "JM",
                        Department = "Production & Media",
                        DateRangeText = "20–23 Mar 2026",
                        StartDate = new DateTime(2026, 3, 20, 0, 0, 0, DateTimeKind.Utc),
                        EndDate = new DateTime(2026, 3, 23, 0, 0, 0, DateTimeKind.Utc),
                        BusinessPurpose = "Kibo Financial corporate film shoot",
                        ValueTier = "High value",
                        Status = AssetRequestStatus.Pending
                    },
                    new()
                    {
                        BusinessUnitId = guitar.BusinessUnitId,
                        BusinessUnitName = guitar.BusinessUnitName,
                        OfficeLocation = guitar.OfficeLocation,
                        RequestCode = "AR-2026-044",
                        AssetId = guitar.Id,
                        AssetName = guitar.Name,
                        AssetValueTzs = guitar.ValueTzs,
                        RequesterUserId = requester.Id,
                        RequesterName = "Asha Daniel",
                        RequesterInitials = "AD",
                        Department = "Production & Media",
                        DateRangeText = "21 Mar 2026",
                        StartDate = new DateTime(2026, 3, 21, 0, 0, 0, DateTimeKind.Utc),
                        EndDate = new DateTime(2026, 3, 21, 0, 0, 0, DateTimeKind.Utc),
                        BusinessPurpose = "Live studio session recording",
                        ValueTier = "Medium value",
                        Status = AssetRequestStatus.Pending
                    },
                    new()
                    {
                        BusinessUnitId = macbook.BusinessUnitId,
                        BusinessUnitName = macbook.BusinessUnitName,
                        OfficeLocation = macbook.OfficeLocation,
                        RequestCode = "AR-2026-045",
                        AssetId = macbook.Id,
                        AssetName = macbook.Name,
                        AssetValueTzs = macbook.ValueTzs,
                        RequesterUserId = requester.Id,
                        RequesterName = "Baraka Peter",
                        RequesterInitials = "BP",
                        Department = "Production & Media",
                        DateRangeText = "22–26 Mar 2026",
                        StartDate = new DateTime(2026, 3, 22, 0, 0, 0, DateTimeKind.Utc),
                        EndDate = new DateTime(2026, 3, 26, 0, 0, 0, DateTimeKind.Utc),
                        BusinessPurpose = "On-location editing & grading",
                        ValueTier = "High value",
                        Status = AssetRequestStatus.Pending
                    }
                };

                await context.AssetRequests.AddRangeAsync(requests);
                await context.SaveChangesAsync();
            }
        }
    }
}
