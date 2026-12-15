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
        IPinHasher pinHasher,
        string? initialPassword = null,
        string? initialPin = null)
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

        // 2. Seed Users if starter demo personas are not present yet
        if (!await context.Users.AnyAsync(u => u.EmployeeCode == "EMP-001"))
        {
            var seedPassword = string.IsNullOrWhiteSpace(initialPassword) ? "Magique@2026!" : initialPassword;
            var seedPin = string.IsNullOrWhiteSpace(initialPin) ? "4829" : initialPin;

            EmployeeUser WithUniqueCredentials(EmployeeUser user)
            {
                var (pHash, pSalt) = passwordHasher.HashPassword(seedPassword);
                var (pinHash, pinSalt) = pinHasher.HashPin(seedPin);
                user.PasswordHash = pHash;
                user.PasswordSalt = pSalt;
                user.PinHash = pinHash;
                user.PinSalt = pinSalt;
                user.PinResetDue = true;
                return user;
            }

            var personas = new List<EmployeeUser>
            {
                // Group Owner / Managing Director (Global Scope - consolidated view across all businesses)
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Magique Media: Department Head
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Magique Media: Asset Store Keeper
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Magique Media: Employee Requester
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Global Central Logistics Manager
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Magique Lounge: Bar Operations Manager
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Magique Lounge: Waiter / Floor Staff
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Magique Lounge: Front Bar Bartender
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Finance: Accountant Billing (Global)
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Audit & Compliance: Inventory Auditor (Global)
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // IT & Security: System Administrator (Global)
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                }),
                // Self-Registered Staff Awaiting Activation (Pending Gate - 0 Modules Access)
                WithUniqueCredentials(new EmployeeUser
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
                    IsLocked = false
                })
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

        // 5. Seed Corporate Client Profiles if empty
        if (!await context.ClientProfiles.AnyAsync())
        {
            var clients = new List<ClientProfile>
            {
                new()
                {
                    Name = "Vodacom Tanzania PLC",
                    TinNumber = "100-890-123",
                    VrnNumber = "40098765",
                    BillingAddress = "Vodacom Tower, Ursino Estate, Dar es Salaam",
                    Email = "procurement@vodacom.co.tz",
                    Phone = "+255 754 700 000",
                    MaxCreditLimit = 50000000m
                },
                new()
                {
                    Name = "CRDB Bank Foundation",
                    TinNumber = "101-555-888",
                    VrnNumber = "40055588",
                    BillingAddress = "CRDB HQ, Azikiwe St, Dar es Salaam",
                    Email = "events@crdbbank.co.tz",
                    Phone = "+255 22 211 7441",
                    MaxCreditLimit = 20000000m
                },
                new()
                {
                    Name = "East African Breweries Ltd",
                    TinNumber = "102-777-999",
                    VrnNumber = "40077799",
                    BillingAddress = "Mbagala Industrial Area, Dar es Salaam",
                    Email = "brand@eabl.com",
                    Phone = "+255 22 285 0001",
                    MaxCreditLimit = 100000000m
                }
            };

            await context.ClientProfiles.AddRangeAsync(clients);
            await context.SaveChangesAsync();
        }

        // 6. Seed Bar Products & Drink Recipes (Magique Luxury Lounge) if empty
        if (!await context.BarProducts.AnyAsync())
        {
            var hennessy = new BarProduct
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "BEV-CGN-001",
                Name = "Hennessy VS Cognac 700ml",
                Category = "Cognac",
                UnitType = "BTL",
                VolumeMl = 700,
                PriceTzs = 240000m,
                MainStoreUnits = 48,
                FrontBarUnits = 10,
                FrontBarOpenMl = 550,
                MinReorderPoint = 4
            };
            var jwBlack = new BarProduct
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "BEV-WKY-001",
                Name = "Johnnie Walker Black Label 750ml",
                Category = "Whisky",
                UnitType = "BTL",
                VolumeMl = 750,
                PriceTzs = 180000m,
                MainStoreUnits = 60,
                FrontBarUnits = 12,
                FrontBarOpenMl = 600,
                MinReorderPoint = 5
            };
            var tanqueray = new BarProduct
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "BEV-GIN-001",
                Name = "Tanqueray London Dry Gin 750ml",
                Category = "Spirit",
                UnitType = "BTL",
                VolumeMl = 750,
                PriceTzs = 140000m,
                MainStoreUnits = 36,
                FrontBarUnits = 8,
                FrontBarOpenMl = 750,
                MinReorderPoint = 4
            };
            var kilimanjaro = new BarProduct
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "BEV-BER-001",
                Name = "Kilimanjaro Premium Lager 500ml",
                Category = "Beer",
                UnitType = "BTL",
                VolumeMl = 500,
                PriceTzs = 8000m,
                MainStoreUnits = 240,
                FrontBarUnits = 72,
                FrontBarOpenMl = 0,
                MinReorderPoint = 24
            };
            var tonic = new BarProduct
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "BEV-MXR-001",
                Name = "Schweppes Indian Tonic Water 330ml",
                Category = "SoftDrink",
                UnitType = "CAN",
                VolumeMl = 330,
                PriceTzs = 5000m,
                MainStoreUnits = 180,
                FrontBarUnits = 60,
                FrontBarOpenMl = 0,
                MinReorderPoint = 20
            };

            await context.BarProducts.AddRangeAsync(hennessy, jwBlack, tanqueray, kilimanjaro, tonic);
            await context.SaveChangesAsync();

            var recipes = new List<DrinkRecipe>
            {
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    Code = "RCP-HEN-SHOT",
                    Name = "Hennessy VS Single (30ml)",
                    Category = "Shot",
                    SellingPriceTzs = 18000m,
                    Ingredients = new List<DrinkRecipeIngredient>
                    {
                        new() { BarProductId = hennessy.Id, PortionMl = 30, ServingsCount = 1 }
                    }
                },
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    Code = "RCP-JWB-OLD",
                    Name = "Magique Smoked Old Fashioned (60ml)",
                    Category = "Cocktail",
                    SellingPriceTzs = 28000m,
                    Ingredients = new List<DrinkRecipeIngredient>
                    {
                        new() { BarProductId = jwBlack.Id, PortionMl = 60, ServingsCount = 1 }
                    }
                },
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    Code = "RCP-GIN-TON",
                    Name = "Oysterbay Gin & Tonic",
                    Category = "Cocktail",
                    SellingPriceTzs = 22000m,
                    Ingredients = new List<DrinkRecipeIngredient>
                    {
                        new() { BarProductId = tanqueray.Id, PortionMl = 60, ServingsCount = 1 },
                        new() { BarProductId = tonic.Id, PortionMl = 0, ServingsCount = 1 }
                    }
                },
                new()
                {
                    BusinessUnitId = buLoungeId,
                    BusinessUnitName = "Magique Luxury Lounge Ltd",
                    Code = "RCP-KIL-BTL",
                    Name = "Kilimanjaro Lager Chilled",
                    Category = "Beer",
                    SellingPriceTzs = 8000m,
                    Ingredients = new List<DrinkRecipeIngredient>
                    {
                        new() { BarProductId = kilimanjaro.Id, PortionMl = 0, ServingsCount = 1 }
                    }
                }
            };

            await context.DrinkRecipes.AddRangeAsync(recipes);
            await context.SaveChangesAsync();
        }

        // 6b. Seed Multi-Counter Bar Stations, Venue Zones/Tables & Station Stock Balances (idempotent)
        if (!await context.BarStations.AnyAsync())
        {
            var stnBeer = new BarStation
            {
                BusinessUnitId = buLoungeId,
                Code = "STN-BEER",
                Name = "Local Beer & Soda Counter",
                StationType = BarStationType.LocalBeerAndSoda,
                DefaultPaymentMode = BarPaymentMode.PayFirst,
                IsIndependentSettlement = false,
                TracksStock = true
            };
            var stnSpirits = new BarStation
            {
                BusinessUnitId = buLoungeId,
                Code = "STN-SPIRITS",
                Name = "Pombe Kali (Spirits Counter)",
                StationType = BarStationType.Spirits,
                DefaultPaymentMode = BarPaymentMode.PayFirst,
                IsIndependentSettlement = false,
                TracksStock = true
            };
            var stnCocktail = new BarStation
            {
                BusinessUnitId = buLoungeId,
                Code = "STN-COCKTAIL",
                Name = "Cocktail Bar",
                StationType = BarStationType.Cocktail,
                DefaultPaymentMode = BarPaymentMode.PayFirst,
                IsIndependentSettlement = false,
                TracksStock = true
            };
            var stnJiko = new BarStation
            {
                BusinessUnitId = buLoungeId,
                Code = "STN-JIKO",
                Name = "Jiko (Grill & Kitchen)",
                StationType = BarStationType.Kitchen,
                DefaultPaymentMode = BarPaymentMode.PayFirst,
                IsIndependentSettlement = true,
                OperatorOrVendorName = "Magique Kitchen Team",
                TracksStock = false
            };
            var stnChipsi = new BarStation
            {
                BusinessUnitId = buLoungeId,
                Code = "STN-CHIPSI",
                Name = "Counter ya Chipsi",
                StationType = BarStationType.Chipsi,
                DefaultPaymentMode = BarPaymentMode.PayFirst,
                IsIndependentSettlement = true,
                OperatorOrVendorName = "Chipsi Express Station",
                TracksStock = false
            };
            var stnShisha = new BarStation
            {
                BusinessUnitId = buLoungeId,
                Code = "STN-SHISHA",
                Name = "Shisha VIP Counter",
                StationType = BarStationType.Shisha,
                DefaultPaymentMode = BarPaymentMode.PayFirst,
                IsIndependentSettlement = true,
                OperatorOrVendorName = "Oysterbay Shisha Lounge",
                TracksStock = false
            };

            await context.BarStations.AddRangeAsync(stnBeer, stnSpirits, stnCocktail, stnJiko, stnChipsi, stnShisha);
            await context.SaveChangesAsync();

            // Seed Venue Zones & Tables
            var mainFloor = new VenueZone
            {
                BusinessUnitId = buLoungeId,
                Code = "ZN-MAIN",
                Name = "Main Floor (Pay-First)",
                PaymentMode = BarPaymentMode.PayFirst,
                Tables = Enumerable.Range(1, 6).Select(i => new VenueTable
                {
                    BusinessUnitId = buLoungeId,
                    Label = $"T-{i:D2}",
                    Capacity = 4
                }).ToList()
            };
            var vipZone = new VenueZone
            {
                BusinessUnitId = buLoungeId,
                Code = "ZN-VIP",
                Name = "VIP Lounge (Open Tab)",
                PaymentMode = BarPaymentMode.OpenTab,
                MaxTabLimitTzs = 2_000_000m,
                Tables = Enumerable.Range(1, 4).Select(i => new VenueTable
                {
                    BusinessUnitId = buLoungeId,
                    Label = $"VIP-{i:D2}",
                    Capacity = 8
                }).ToList()
            };
            var gardenZone = new VenueZone
            {
                BusinessUnitId = buLoungeId,
                Code = "ZN-GARDEN",
                Name = "Garden & Terrace (Pay-First)",
                PaymentMode = BarPaymentMode.PayFirst,
                Tables = Enumerable.Range(1, 4).Select(i => new VenueTable
                {
                    BusinessUnitId = buLoungeId,
                    Label = $"G-{i:D2}",
                    Capacity = 6
                }).ToList()
            };
            await context.VenueZones.AddRangeAsync(mainFloor, vipZone, gardenZone);

            // Bind existing seeded products to stations & enrich crate/tot/scale metadata
            var existingProducts = await context.BarProducts.Where(p => p.BusinessUnitId == buLoungeId).ToListAsync();
            foreach (var p in existingProducts)
            {
                if (p.Category is "Beer" or "SoftDrink")
                {
                    p.DefaultStationId = stnBeer.Id;
                    p.TrackingMode = BarProductTrackingMode.CrateAndUnit;
                    p.UnitsPerCrate = 24;
                    p.CostPriceTzs = p.Category == "Beer" ? 3500m : 1500m;
                    p.AllowWholeBottleSale = true;
                    p.AllowTotSale = false;
                }
                else
                {
                    p.DefaultStationId = stnSpirits.Id;
                    p.TrackingMode = BarProductTrackingMode.BottleAndTot;
                    p.UnitsPerCrate = 12;
                    p.TotsPerBottle = p.VolumeMl <= 700 ? 23 : 25;
                    p.AllowWholeBottleSale = true;
                    p.AllowTotSale = true;
                    p.TotSellingPriceTzs = p.Code == "BEV-CGN-001" ? 15000m : p.Code == "BEV-WKY-001" ? 12000m : 10000m;
                    p.CostPriceTzs = Math.Round(p.PriceTzs * 0.58m, 0);
                    p.EmptyBottleWeightGrams = 520;
                    p.FullBottleWeightGrams = 520 + p.VolumeMl;
                    p.PourToleranceTots = 2.0m;
                }
            }

            // Add additional multi-counter SKUs (Local Beer, Soda, Spirits, Jiko, Chipsi, Shisha)
            var extraProducts = new List<BarProduct>
            {
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnBeer.Id, Code = "BEV-BER-002", Name = "Safari Lager 500ml", Category = "Beer", UnitType = "BTL",
                    TrackingMode = BarProductTrackingMode.CrateAndUnit, VolumeMl = 500, UnitsPerCrate = 20, CostPriceTzs = 3200m, PriceTzs = 6000m,
                    MainStoreUnits = 200, FrontBarUnits = 60, MinReorderPoint = 20
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnBeer.Id, Code = "BEV-SDA-001", Name = "Coca-Cola 350ml", Category = "SoftDrink", UnitType = "BTL",
                    TrackingMode = BarProductTrackingMode.CrateAndUnit, VolumeMl = 350, UnitsPerCrate = 24, CostPriceTzs = 1000m, PriceTzs = 3000m,
                    MainStoreUnits = 240, FrontBarUnits = 72, MinReorderPoint = 24
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnSpirits.Id, Code = "BEV-WKY-002", Name = "Jameson Irish Whiskey 750ml", Category = "Whisky", UnitType = "BTL",
                    TrackingMode = BarProductTrackingMode.BottleAndTot, VolumeMl = 750, UnitsPerCrate = 12, TotsPerBottle = 25,
                    AllowWholeBottleSale = true, AllowTotSale = true, CostPriceTzs = 82000m, PriceTzs = 160000m, TotSellingPriceTzs = 10000m,
                    EmptyBottleWeightGrams = 510, FullBottleWeightGrams = 1260, PourToleranceTots = 2.0m,
                    MainStoreUnits = 48, FrontBarUnits = 10, MinReorderPoint = 4
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnJiko.Id, Code = "FOD-JIK-001", Name = "Kuku Choma (Full Grilled Chicken)", Category = "Kitchen", UnitType = "PLATE",
                    TrackingMode = BarProductTrackingMode.PortionOrService, VolumeMl = 0, UnitsPerCrate = 1, CostPriceTzs = 18000m, PriceTzs = 35000m,
                    MainStoreUnits = 0, FrontBarUnits = 0, MinReorderPoint = 0
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnJiko.Id, Code = "FOD-JIK-002", Name = "Mbuzi Choma Platter (1kg)", Category = "Kitchen", UnitType = "PLATE",
                    TrackingMode = BarProductTrackingMode.PortionOrService, VolumeMl = 0, UnitsPerCrate = 1, CostPriceTzs = 22000m, PriceTzs = 42000m,
                    MainStoreUnits = 0, FrontBarUnits = 0, MinReorderPoint = 0
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnChipsi.Id, Code = "FOD-CHP-001", Name = "Chipsi Mayai Special", Category = "Chipsi", UnitType = "PLATE",
                    TrackingMode = BarProductTrackingMode.PortionOrService, VolumeMl = 0, UnitsPerCrate = 1, CostPriceTzs = 4000m, PriceTzs = 10000m,
                    MainStoreUnits = 0, FrontBarUnits = 0, MinReorderPoint = 0
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnChipsi.Id, Code = "FOD-CHP-002", Name = "Chipsi Kavu + Mishikaki (4)", Category = "Chipsi", UnitType = "PLATE",
                    TrackingMode = BarProductTrackingMode.PortionOrService, VolumeMl = 0, UnitsPerCrate = 1, CostPriceTzs = 6000m, PriceTzs = 14000m,
                    MainStoreUnits = 0, FrontBarUnits = 0, MinReorderPoint = 0
                },
                new()
                {
                    BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                    DefaultStationId = stnShisha.Id, Code = "SHS-VIP-001", Name = "Shisha Double Apple / Mint (VIP)", Category = "Shisha", UnitType = "POT",
                    TrackingMode = BarProductTrackingMode.PortionOrService, VolumeMl = 0, UnitsPerCrate = 1, CostPriceTzs = 10000m, PriceTzs = 35000m,
                    MainStoreUnits = 0, FrontBarUnits = 0, MinReorderPoint = 0
                }
            };

            foreach (var ep in extraProducts)
            {
                if (!existingProducts.Any(x => x.Code == ep.Code))
                {
                    await context.BarProducts.AddAsync(ep);
                    existingProducts.Add(ep);
                }
            }

            // Link existing cocktail recipes to Cocktail Bar station & set TotUnits
            var existingRecipes = await context.DrinkRecipes.Include(r => r.Ingredients).ToListAsync();
            foreach (var r in existingRecipes)
            {
                r.DefaultStationId = r.Category == "Beer" ? stnBeer.Id : r.Category == "Shot" ? stnSpirits.Id : stnCocktail.Id;
                foreach (var ing in r.Ingredients)
                {
                    ing.TotUnits = ing.PortionMl > 0 ? Math.Round((decimal)ing.PortionMl / 30m, 2) : 0m;
                }
            }

            await context.SaveChangesAsync();

            // Seed per-station stock balances for tracked beverage SKUs
            foreach (var p in existingProducts.Where(x => x.DefaultStationId.HasValue && x.TrackingMode != BarProductTrackingMode.PortionOrService))
            {
                decimal openFrac = p.TrackingMode == BarProductTrackingMode.BottleAndTot && p.VolumeMl > 0 && p.FrontBarOpenMl > 0
                    ? Math.Min(0.99m, Math.Round((decimal)p.FrontBarOpenMl / p.VolumeMl, 2))
                    : 0m;

                await context.StationStockBalances.AddAsync(new StationStockBalance
                {
                    BusinessUnitId = buLoungeId,
                    BarStationId = p.DefaultStationId!.Value,
                    BarProductId = p.Id,
                    SealedUnits = p.FrontBarUnits,
                    OpenFraction = openFrac,
                    EmptyBottlesOnHand = 0,
                    MinReorderPoint = p.MinReorderPoint
                });
            }
            await context.SaveChangesAsync();
        }

        // 7. Seed Organizational Departments per Company (idempotent)
        if (!await context.Departments.AnyAsync())
        {
            var departments = new List<Department>
            {
                // Magique Media & Film Studios Ltd
                new() { BusinessUnitId = buMediaId, Code = "PROD", Name = "Production & Media", Description = "Film, photography, editing, and studio shoots" },
                new() { BusinessUnitId = buMediaId, Code = "OPS", Name = "Operations", Description = "Studio operations, dispatch, and logistics" },
                new() { BusinessUnitId = buMediaId, Code = "STORE", Name = "Equipment Store", Description = "Camera, lighting, and production gear custody" },
                new() { BusinessUnitId = buMediaId, Code = "FIN", Name = "Finance & Billing", Description = "Invoicing, receivables, and production accounting" },
                new() { BusinessUnitId = buMediaId, Code = "EXEC", Name = "Executive Governance", Description = "Company leadership and administration" },

                // Magique Luxury Lounge Ltd
                new() { BusinessUnitId = buLoungeId, Code = "BAR", Name = "Bar Dispensing", Description = "Front bar dispensing, mixology, and recipe control" },
                new() { BusinessUnitId = buLoungeId, Code = "FLOOR", Name = "Floor Service", Description = "VIP tables, waiters, and guest hospitality" },
                new() { BusinessUnitId = buLoungeId, Code = "HOSP", Name = "Hospitality Management", Description = "Shift supervision and lounge operations" },
                new() { BusinessUnitId = buLoungeId, Code = "MSTORE", Name = "Main Store", Description = "Bulk beverage receiving (GRN) and main store custody" },
                new() { BusinessUnitId = buLoungeId, Code = "FIN", Name = "Finance & Billing", Description = "POS reconciliation, billing, and cost control" },

                // Magique Events & Sound Ltd
                new() { BusinessUnitId = buEventsId, Code = "STAGE", Name = "Stage & Rigging", Description = "Truss, LED walls, and concert staging" },
                new() { BusinessUnitId = buEventsId, Code = "SOUND", Name = "Sound & Lighting", Description = "Line-array audio, mixers, and live lighting" },
                new() { BusinessUnitId = buEventsId, Code = "OPS", Name = "Operations", Description = "Event scheduling, transport, and site logistics" },
                new() { BusinessUnitId = buEventsId, Code = "STORE", Name = "Equipment Store", Description = "Touring racks, cables, and gear custody" },
                new() { BusinessUnitId = buEventsId, Code = "FIN", Name = "Finance & Billing", Description = "Event quotes, pro-forma, and client invoicing" },
            };

            await context.Departments.AddRangeAsync(departments);
            await context.SaveChangesAsync();
        }

        // 8. Seed Identity Code Sequences (0001–1000 reserved for founders/execs/legacy; auto-assigned starts at 1001)
        var defaultPrefixes = new[] { "EMP", "CON", "EXT", "CLI", "SYS", "CLT", "VND", "MNT", "DEV" };
        var existingPrefixes = await context.IdentityCodeSequences.Select(s => s.Prefix).ToListAsync();
        var missingSequences = defaultPrefixes
            .Where(p => !existingPrefixes.Contains(p))
            .Select(p => new IdentityCodeSequence
            {
                Prefix = p,
                CurrentValue = 1000,
                MinPadding = 4,
                UpdatedAt = DateTime.UtcNow
            })
            .ToList();
        if (missingSequences.Count > 0)
        {
            await context.IdentityCodeSequences.AddRangeAsync(missingSequences);
            await context.SaveChangesAsync();
        }

        // 9. Backfill `org.employee_profiles` for any existing active staff in `iam.users`
        var allUsers = await context.Users.ToListAsync();
        var existingProfileUserIds = (await context.EmployeeProfiles
            .Where(p => p.UserId != null)
            .Select(p => p.UserId!.Value)
            .ToListAsync()).ToHashSet();
        var allDepts = await context.Departments.AsNoTracking().ToListAsync();

        var newProfiles = new List<EmployeeProfile>();
        foreach (var u in allUsers)
        {
            if (u.AccountStatus != AccountStatus.Active || u.UserType == UserType.ClientPortal)
                continue;
            if (existingProfileUserIds.Contains(u.Id))
                continue;

            var matchedDept = u.BusinessUnitId.HasValue
                ? allDepts.FirstOrDefault(d => d.BusinessUnitId == u.BusinessUnitId.Value &&
                                               d.Name.Equals(u.Department, StringComparison.OrdinalIgnoreCase))
                : null;

            if (matchedDept != null && u.DepartmentId == null)
            {
                u.DepartmentId = matchedDept.Id;
            }

            newProfiles.Add(new EmployeeProfile
            {
                UserId = u.Id,
                EmployeeCode = u.EmployeeCode,
                EmploymentType = u.Role == UserRole.ManagingDirector ? UserType.Executive : u.UserType,
                BusinessUnitId = u.BusinessUnitId,
                DepartmentId = matchedDept?.Id ?? u.DepartmentId,
                DepartmentName = string.IsNullOrWhiteSpace(u.Department) ? "General" : u.Department,
                JobTitle = u.Role.ToString(),
                OfficeLocation = u.OfficeLocation,
                HireDate = u.CreatedAt,
                IsActive = !u.IsLocked
            });
        }

        if (newProfiles.Count > 0)
        {
            await context.EmployeeProfiles.AddRangeAsync(newProfiles);
            await context.SaveChangesAsync();
        }

        // 10. Seed Physical Locations (`org.locations`) per Business Unit & backfill LocationId
        if (!await context.Locations.AnyAsync())
        {
            var locations = new List<Location>
            {
                new() { BusinessUnitId = buMediaId, Code = "LOC-MEDIA-HQ", Name = "Masaki Creative Hub", LocationType = LocationType.Studio, Address = "Masaki Creative Hub, Dar es Salaam", IsPrimary = true },
                new() { BusinessUnitId = buMediaId, Code = "LOC-MEDIA-STORE", Name = "Media Gear Vault", LocationType = LocationType.StorageArea, Address = "Masaki Creative Hub, Ground Floor", IsPrimary = false },
                new() { BusinessUnitId = buLoungeId, Code = "LOC-LOUNGE-HQ", Name = "Oysterbay Promenade Lounge", LocationType = LocationType.Bar, Address = "Oysterbay Promenade, Dar es Salaam", IsPrimary = true },
                new() { BusinessUnitId = buLoungeId, Code = "LOC-LOUNGE-MSTORE", Name = "Lounge Main Beverage Store", LocationType = LocationType.Warehouse, Address = "Oysterbay Promenade, Back Store", IsPrimary = false },
                new() { BusinessUnitId = buEventsId, Code = "LOC-EVENTS-HQ", Name = "Mikocheni Production Warehouse", LocationType = LocationType.Warehouse, Address = "Mikocheni Industrial Park, Dar es Salaam", IsPrimary = true }
            };
            await context.Locations.AddRangeAsync(locations);
            await context.SaveChangesAsync();
        }

        var primaryLocationsByBu = (await context.Locations
            .AsNoTracking()
            .Where(l => l.IsPrimary)
            .ToListAsync())
            .GroupBy(l => l.BusinessUnitId)
            .ToDictionary(g => g.Key, g => g.First().Id);

        var assetsMissingLocation = await context.Assets.Where(a => a.LocationId == null).ToListAsync();
        if (assetsMissingLocation.Count > 0)
        {
            foreach (var a in assetsMissingLocation)
            {
                if (primaryLocationsByBu.TryGetValue(a.BusinessUnitId, out var locId))
                    a.LocationId = locId;
            }
            await context.SaveChangesAsync();
        }

        var barMissingLocation = await context.BarProducts.Where(b => b.LocationId == null).ToListAsync();
        if (barMissingLocation.Count > 0)
        {
            foreach (var b in barMissingLocation)
            {
                if (primaryLocationsByBu.TryGetValue(b.BusinessUnitId, out var locId))
                    b.LocationId = locId;
            }
            await context.SaveChangesAsync();
        }

        // 11. Seed Asset Categories (`assets.asset_categories`) & backfill CategoryId
        if (!await context.AssetCategories.AnyAsync())
        {
            var categories = new List<AssetCategory>
            {
                new() { Code = "CAT-CAM", Name = "Cameras", AssetClass = AssetClass.MediaAndProduction, DefaultDepreciationMethod = DepreciationMethod.StraightLine, DefaultUsefulLifeMonths = 48 },
                new() { Code = "CAT-CPU", Name = "Computers", AssetClass = AssetClass.ItAndOffice, DefaultDepreciationMethod = DepreciationMethod.StraightLine, DefaultUsefulLifeMonths = 36 },
                new() { Code = "CAT-VEH", Name = "Vehicles", AssetClass = AssetClass.VehiclesAndFleet, DefaultDepreciationMethod = DepreciationMethod.DecliningBalance, DefaultUsefulLifeMonths = 60 },
                new() { Code = "CAT-INS", Name = "Instruments", AssetClass = AssetClass.MediaAndProduction, DefaultDepreciationMethod = DepreciationMethod.StraightLine, DefaultUsefulLifeMonths = 60 },
                new() { Code = "CAT-HSP", Name = "Hospitality Equipment", AssetClass = AssetClass.HospitalityAndMachinery, DefaultDepreciationMethod = DepreciationMethod.StraightLine, DefaultUsefulLifeMonths = 60 },
                new() { Code = "CAT-BLK", Name = "Cables & Bulk", AssetClass = AssetClass.BulkAndConsumables, DefaultDepreciationMethod = DepreciationMethod.StraightLine, DefaultUsefulLifeMonths = 24 }
            };
            await context.AssetCategories.AddRangeAsync(categories);
            await context.SaveChangesAsync();
        }

        var categoriesByName = (await context.AssetCategories.AsNoTracking().ToListAsync())
            .ToDictionary(c => c.Name, c => c.Id, StringComparer.OrdinalIgnoreCase);
        var assetsMissingCat = await context.Assets.Where(a => a.CategoryId == null).ToListAsync();
        if (assetsMissingCat.Count > 0)
        {
            foreach (var a in assetsMissingCat)
            {
                if (categoriesByName.TryGetValue(a.Category, out var catId))
                    a.CategoryId = catId;
            }
            await context.SaveChangesAsync();
        }

        // 12. Seed Shared Enterprise Vendors (`finance.vendors`)
        if (!await context.Vendors.AnyAsync())
        {
            var vendors = new List<Vendor>
            {
                new() { VendorCode = "VND-1001", Name = "Serengeti & Premium Spirits Distributors Ltd", Category = VendorCategory.BeverageSupplier, TinNumber = "108-221-440", Phone = "+255 22 260 1122", Address = "Nyerere Road, Dar es Salaam", BusinessUnitId = buLoungeId },
                new() { VendorCode = "VND-1002", Name = "Dar Pro Optics & Cinema Repair Centre", Category = VendorCategory.RepairWorkshop, TinNumber = "109-412-901", Phone = "+255 754 881 200", Address = "Msasani Peninsula, Dar es Salaam", BusinessUnitId = null },
                new() { VendorCode = "VND-1003", Name = "East Africa Pro Audio & Stage Imports", Category = VendorCategory.EquipmentVendor, TinNumber = "109-773-512", Phone = "+255 713 440 890", Address = "Mikocheni B, Dar es Salaam", BusinessUnitId = null }
            };
            await context.Vendors.AddRangeAsync(vendors);
            await context.SaveChangesAsync();
        }

        // 13. Seed & Incrementally Sync Database-Backed RBAC (`iam.roles`, `iam.permissions`, `iam.role_permissions`)
        var existingRoles = await context.Roles.ToListAsync();
        var existingRoleEnums = existingRoles.Select(r => r.RoleEnum).ToHashSet();
        var missingRoles = Enum.GetValues<UserRole>()
            .Where(r => !existingRoleEnums.Contains(r))
            .Select(r => new RoleDefinition
            {
                RoleEnum = r,
                Code = r.ToString().ToUpperInvariant(),
                DisplayName = r.ToString(),
                Description = $"System role for {r}",
                IsSystemRole = true,
                IsGlobalScopeAllowed = r is UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.InventoryAuditor
            })
            .ToList();
        if (missingRoles.Count > 0)
        {
            await context.Roles.AddRangeAsync(missingRoles);
            await context.SaveChangesAsync();
            existingRoles.AddRange(missingRoles);
        }

        var existingPerms = await context.Permissions.ToListAsync();
        var existingPermCodes = existingPerms.Select(p => p.Code).ToHashSet(StringComparer.OrdinalIgnoreCase);
        var allPermCodes = Enum.GetValues<UserRole>()
            .SelectMany(r => RolePermissionMatrix.GetPermissions(r))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();

        var missingPerms = allPermCodes
            .Where(code => !existingPermCodes.Contains(code))
            .Select(code => new PermissionDefinition
            {
                Code = code,
                Module = code.StartsWith("assets:") ? AppModule.AssetManagement
                    : code.StartsWith("bar:") ? AppModule.BarInventory
                    : code.StartsWith("invoices:") ? AppModule.InvoiceManagement
                    : code.StartsWith("settings:") || code.StartsWith("hardware:") ? AppModule.Settings
                    : code.StartsWith("users:") || code.StartsWith("business-units:") ? AppModule.UsersAccess
                    : AppModule.SystemHub,
                DisplayName = code,
                Description = $"Permission {code}"
            })
            .ToList();

        if (missingPerms.Count > 0)
        {
            await context.Permissions.AddRangeAsync(missingPerms);
            await context.SaveChangesAsync();
            existingPerms.AddRange(missingPerms);
        }

        var permLookup = existingPerms.ToDictionary(p => p.Code, p => p.Id, StringComparer.OrdinalIgnoreCase);
        var existingGrantPairs = (await context.RolePermissions
            .Select(rp => new { rp.RoleId, rp.PermissionId })
            .ToListAsync())
            .Select(x => (x.RoleId, x.PermissionId))
            .ToHashSet();

        var newGrants = new List<RolePermissionGrant>();
        foreach (var roleDef in existingRoles)
        {
            foreach (var permCode in RolePermissionMatrix.GetPermissions(roleDef.RoleEnum))
            {
                if (permLookup.TryGetValue(permCode, out var permId) && !existingGrantPairs.Contains((roleDef.Id, permId)))
                {
                    newGrants.Add(new RolePermissionGrant { RoleId = roleDef.Id, PermissionId = permId });
                }
            }
        }
        if (newGrants.Count > 0)
        {
            await context.RolePermissions.AddRangeAsync(newGrants);
            await context.SaveChangesAsync();
        }

        var roleDefsByEnum = (await context.Roles.AsNoTracking().ToListAsync())
            .ToDictionary(r => r.RoleEnum, r => r.Id);
        var existingRoleUserIds = (await context.UserBusinessUnitRoles.Select(a => a.UserId).ToListAsync()).ToHashSet();
        var missingAssignments = new List<UserBusinessUnitRole>();
        foreach (var u in allUsers)
        {
            if (u.AccountStatus != AccountStatus.Active || existingRoleUserIds.Contains(u.Id))
                continue;

            roleDefsByEnum.TryGetValue(u.Role, out var roleId);
            missingAssignments.Add(new UserBusinessUnitRole
            {
                UserId = u.Id,
                BusinessUnitId = u.Scope == UserScope.Global ? null : u.BusinessUnitId,
                DepartmentId = u.DepartmentId,
                Role = u.Role,
                RoleId = roleId == Guid.Empty ? null : roleId,
                IsPrimary = true,
                IsActive = !u.IsLocked,
                AssignedAt = u.ActivatedAt ?? u.CreatedAt
            });
        }
        if (missingAssignments.Count > 0)
        {
            await context.UserBusinessUnitRoles.AddRangeAsync(missingAssignments);
            await context.SaveChangesAsync();
        }

        // 14. Backfill `finance.clients` ClientCode (CLT-1001+) & `finance.invoices` persisted financial totals
        var clientsMissingCode = await context.ClientProfiles
            .Where(c => c.ClientCode == null || c.ClientCode == "")
            .OrderBy(c => c.CreatedAt)
            .ToListAsync();
        if (clientsMissingCode.Count > 0)
        {
            var cltSeq = await context.IdentityCodeSequences.FirstOrDefaultAsync(s => s.Prefix == "CLT");
            int nextNum = cltSeq?.CurrentValue ?? 1000;
            foreach (var c in clientsMissingCode)
            {
                nextNum++;
                c.ClientCode = $"CLT-{nextNum:D4}";
            }
            if (cltSeq != null)
            {
                cltSeq.CurrentValue = nextNum;
                cltSeq.UpdatedAt = DateTime.UtcNow;
            }
            await context.SaveChangesAsync();
        }

        var invoicesToSync = await context.Invoices
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .Where(i => i.PersistedGrandTotal == 0m && i.Items.Any())
            .ToListAsync();
        if (invoicesToSync.Count > 0)
        {
            foreach (var inv in invoicesToSync)
            {
                inv.SyncPersistedTotals();
            }
            await context.SaveChangesAsync();
        }

        // 15. Seed Default Enterprise Settings (`org.system_settings`) idempotently
        var defaultSettings = new List<SystemSetting>
        {
            // Organization Holding Profile
            new() { Category = "Organization", Key = "org.holding_name", Value = "Magical Network (Magique Group Ltd.)", DataType = "String" },
            new() { Category = "Organization", Key = "org.hq_address", Value = "Mikocheni, Industrial Way Road, Suredi Street, Dar es Salaam", DataType = "String" },
            new() { Category = "Organization", Key = "org.tin_number", Value = "145-882-901", DataType = "String" },
            new() { Category = "Organization", Key = "org.vrn_number", Value = "40-228193-X", DataType = "String" },
            new() { Category = "Organization", Key = "org.contact_email", Value = "info@magicalnetwork.co.tz", DataType = "String" },
            new() { Category = "Organization", Key = "org.contact_phone", Value = "+255 686 430 127", DataType = "String" },
            new() { Category = "Organization", Key = "org.default_currency", Value = "TZS", DataType = "String" },

            // Security & Operational Policies (enforced live by backend handlers)
            new() { Category = "Security", Key = "security.require_dual_pin_checkout", Value = "true", DataType = "Bool" },
            new() { Category = "Security", Key = "security.force_first_login_pin_rotation", Value = "true", DataType = "Bool" },
            new() { Category = "Security", Key = "security.max_login_attempts", Value = "5", DataType = "Int" },
            new() { Category = "Security", Key = "security.max_pin_attempts", Value = "3", DataType = "Int" },
            new() { Category = "Operations", Key = "operations.bar_auto_restock_alerts", Value = "true", DataType = "Bool" },
            new() { Category = "Operations", Key = "operations.bar_mandatory_blind_audit", Value = "true", DataType = "Bool" },
            new() { Category = "Operations", Key = "operations.enforce_credit_limit_hold", Value = "true", DataType = "Bool" },

            // Finance & Tax
            new() { Category = "Finance", Key = "finance.default_vat_percent", Value = "18", DataType = "Decimal" },
            new() { Category = "Finance", Key = "finance.default_payment_terms_days", Value = "14", DataType = "Int" },
            new() { Category = "Finance", Key = "finance.base_currency", Value = "TZS", DataType = "String" },
            new() { Category = "Finance", Key = "finance.tra_efd_enabled", Value = "false", DataType = "Bool" },
            new() { Category = "Finance", Key = "finance.invoice_footer_note", Value = "Thank you for doing business with Magique Group. All payments due within terms.", DataType = "String" },

            // Notification Channels
            new() { Category = "Notifications", Key = "notifications.sse_enabled", Value = "true", DataType = "Bool" },
            new() { Category = "Notifications", Key = "notifications.email_enabled", Value = "false", DataType = "Bool" },
            new() { Category = "Notifications", Key = "notifications.webhook_enabled", Value = "false", DataType = "Bool" },
            new() { Category = "Notifications", Key = "notifications.webhook_url", Value = "", DataType = "String", IsSensitive = true },
            new() { Category = "Notifications", Key = "notifications.smtp_host", Value = "", DataType = "String" },
            new() { Category = "Notifications", Key = "notifications.smtp_from", Value = "noreply@magicalnetwork.co.tz", DataType = "String" }
        };

        var existingSettingKeys = (await context.SystemSettings
            .Where(s => s.BusinessUnitId == null)
            .Select(s => s.Key)
            .ToListAsync()).ToHashSet(StringComparer.OrdinalIgnoreCase);

        var missingSettings = defaultSettings
            .Where(s => !existingSettingKeys.Contains(s.Key))
            .ToList();
        if (missingSettings.Count > 0)
        {
            await context.SystemSettings.AddRangeAsync(missingSettings);
            await context.SaveChangesAsync();
        }

        // 16. Seed Initial Hardware Registry (`org.hardware_devices`) if empty
        if (!await context.HardwareDevices.AnyAsync())
        {
            primaryLocationsByBu.TryGetValue(buLoungeId, out var loungeLocId);
            primaryLocationsByBu.TryGetValue(buMediaId, out var mediaLocId);
            primaryLocationsByBu.TryGetValue(buEventsId, out var eventsLocId);

            var devices = new List<HardwareDevice>
            {
                new()
                {
                    BusinessUnitId = buLoungeId,
                    LocationId = loungeLocId == Guid.Empty ? null : loungeLocId,
                    DeviceCode = "DEV-1001",
                    Name = "Front Bar Receipt Printer (KD582)",
                    DeviceType = HardwareDeviceType.ReceiptPrinter,
                    ConnectionType = HardwareConnectionType.WindowsSpooler,
                    ConnectionTarget = "KD582",
                    Port = 9100,
                    PaperWidthMm = 58,
                    Protocol = HardwareProtocol.EscPos,
                    AutoCut = true,
                    OpenCashDrawerOnCash = true,
                    IsDefaultForLocation = true,
                    Notes = "58mm thermal receipt printer behind Oysterbay Front Bar"
                },
                new()
                {
                    BusinessUnitId = buMediaId,
                    LocationId = mediaLocId == Guid.Empty ? null : mediaLocId,
                    DeviceCode = "DEV-1002",
                    Name = "Gear Vault Sticker Printer (MHT-P18L)",
                    DeviceType = HardwareDeviceType.LabelPrinter,
                    ConnectionType = HardwareConnectionType.WindowsSpooler,
                    ConnectionTarget = "MHT-P18L",
                    Port = 9100,
                    PaperWidthMm = 50,
                    LabelHeightMm = 50,
                    Protocol = HardwareProtocol.Tspl,
                    AutoCut = false,
                    IsDefaultForLocation = true,
                    Notes = "50x50mm QR asset sticker printer for camera & production gear"
                },
                new()
                {
                    BusinessUnitId = buEventsId,
                    LocationId = eventsLocId == Guid.Empty ? null : eventsLocId,
                    DeviceCode = "DEV-1003",
                    Name = "Warehouse 2D Laser Scanner Gun",
                    DeviceType = HardwareDeviceType.BarcodeScanner,
                    ConnectionType = HardwareConnectionType.UsbHid,
                    ConnectionTarget = "USB-HID-KEYBOARD",
                    Port = null,
                    PaperWidthMm = null,
                    Protocol = HardwareProtocol.HidKeyboard,
                    IsDefaultForLocation = true,
                    Notes = "Zero-click USB/Bluetooth 2D QR & barcode scanner for dispatch & returns"
                }
            };

            await context.HardwareDevices.AddRangeAsync(devices);
            var devSeq = await context.IdentityCodeSequences.FirstOrDefaultAsync(s => s.Prefix == "DEV");
            if (devSeq != null && devSeq.CurrentValue < 1003)
            {
                devSeq.CurrentValue = 1003;
                devSeq.UpdatedAt = DateTime.UtcNow;
            }
            await context.SaveChangesAsync();
        }

        await FinanceSeeder.SeedForAllBusinessUnitsAsync(context);
    }
}
