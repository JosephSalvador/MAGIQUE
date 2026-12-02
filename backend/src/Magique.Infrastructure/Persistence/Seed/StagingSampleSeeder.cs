using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence.Seed;

/// <summary>
/// Idempotent sample data seeder for the Staging environment.
/// Populates everyday business/office/hardware tools, corporate clients + a Client Portal login,
/// invoices across every lifecycle status, and realistic hospitality Bar orders, tickets &amp; shifts.
/// </summary>
public static class StagingSampleSeeder
{
    public static async Task SeedAsync(
        MagiqueDbContext context,
        IPasswordHasher passwordHasher)
    {
        var buMediaId = Guid.Parse("11111111-1111-1111-1111-111111111111");
        var buLoungeId = Guid.Parse("22222222-2222-2222-2222-222222222222");
        var buEventsId = Guid.Parse("33333333-3333-3333-3333-333333333333");

        await SeedSimpleToolsAsync(context, buMediaId, buLoungeId, buEventsId);
        await SeedClientsAndPortalAccountAsync(context, passwordHasher);
        await SeedSampleInvoicesAsync(context, buMediaId, buLoungeId, buEventsId);
        await SeedSampleBarActivityAsync(context, buLoungeId);
    }

    private static async Task SeedSimpleToolsAsync(
        MagiqueDbContext context,
        Guid buMediaId,
        Guid buLoungeId,
        Guid buEventsId)
    {
        var existingCodes = (await context.Assets.Select(a => a.Code).ToListAsync()).ToHashSet(StringComparer.OrdinalIgnoreCase);

        var simpleTools = new List<AssetItem>
        {
            // Simple Office & IT Tools
            new()
            {
                BusinessUnitId = buMediaId,
                BusinessUnitName = "Magique Media & Film Studios Ltd",
                OfficeLocation = "Masaki Office, Dar es Salaam",
                Code = "AST-OFC-101",
                ShortTag = "MQ-1001",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "HP Office Laptop 15-inch",
                SerialNumber = "HP-5CD2190K",
                Category = "IT & Computers",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 1850000m,
                ConditionNotes = "Charger and laptop bag included"
            },
            new()
            {
                BusinessUnitId = buMediaId,
                BusinessUnitName = "Magique Media & Film Studios Ltd",
                OfficeLocation = "Masaki Office, Dar es Salaam",
                Code = "AST-OFC-102",
                ShortTag = "MQ-1002",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "Canon Office Printer & Scanner",
                SerialNumber = "CN-PRN-44821",
                Category = "Office Equipment",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 920000m,
                ConditionNotes = "Full toner cartridge installed"
            },
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-OFC-103",
                ShortTag = "MQ-1003",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "Epson Meeting Projector",
                SerialNumber = "EP-PRJ-90211",
                Category = "Office Equipment",
                Status = AssetStatus.InUse,
                TotalQuantity = 1,
                AvailableQuantity = 0,
                ValueTzs = 2100000m,
                CurrentAssignedUserName = "Sarah Mwakyusa",
                CurrentProjectName = "Boardroom Presentation"
            },
            new()
            {
                BusinessUnitId = buMediaId,
                BusinessUnitName = "Magique Media & Film Studios Ltd",
                OfficeLocation = "Masaki Office, Dar es Salaam",
                Code = "AST-OFC-104",
                ShortTag = "MQ-1004",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "Wooden Office Desk",
                SerialNumber = "DSK-104-WK",
                Category = "Furniture & Fixtures",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 480000m,
                ConditionNotes = "Good condition, with 3 lockable drawers"
            },
            new()
            {
                BusinessUnitId = buMediaId,
                BusinessUnitName = "Magique Media & Film Studios Ltd",
                OfficeLocation = "Masaki Office, Dar es Salaam",
                Code = "AST-OFC-105",
                ShortTag = "MQ-1005",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "Mesh Swivel Office Chair",
                SerialNumber = "CHR-105-MS",
                Category = "Furniture & Fixtures",
                Status = AssetStatus.InUse,
                TotalQuantity = 1,
                AvailableQuantity = 0,
                ValueTzs = 320000m,
                CurrentAssignedUserName = "Neema Joseph"
            },

            // Shop, Bar & Kitchen Everyday Equipment
            new()
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "AST-SHP-106",
                ShortTag = "MQ-1006",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "Cashier POS Touchscreen Tablet",
                SerialNumber = "POS-TAB-8812",
                Category = "POS Hardware",
                Status = AssetStatus.InUse,
                TotalQuantity = 1,
                AvailableQuantity = 0,
                ValueTzs = 1150000m,
                CurrentAssignedUserName = "Rehema Salum"
            },
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-SHP-107",
                ShortTag = "MQ-1007",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.ItAndOffice,
                Name = "Handheld Barcode Scanner",
                SerialNumber = "SCN-2D-7741",
                Category = "POS Hardware",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 280000m,
                ConditionNotes = "USB + Bluetooth wireless ready"
            },
            new()
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "AST-SHP-108",
                ShortTag = "MQ-1008",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Glass-Door Beverage Fridge",
                SerialNumber = "FRG-380L-09",
                Category = "Hospitality Equipment",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 2400000m,
                ConditionNotes = "Cooling tested at 3C"
            },
            new()
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "AST-SHP-109",
                ShortTag = "MQ-1009",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Kitchen Deep Freezer (400L)",
                SerialNumber = "FRZ-400L-14",
                Category = "Hospitality Equipment",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 1950000m,
                ConditionNotes = "Main kitchen store"
            },
            new()
            {
                BusinessUnitId = buLoungeId,
                BusinessUnitName = "Magique Luxury Lounge Ltd",
                OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                Code = "AST-SHP-110",
                ShortTag = "MQ-1010",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Heavy-Duty Juice Blender",
                SerialNumber = "BLD-2200-KT",
                Category = "Hospitality Equipment",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 450000m,
                ConditionNotes = "Bar cocktail & fresh juice station"
            },

            // Everyday Workshop, Maintenance & Field Hand Tools
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-TLS-111",
                ShortTag = "MQ-1011",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Bosch Cordless Power Drill",
                SerialNumber = "BSH-18V-331",
                Category = "Hand Tools",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 560000m,
                ConditionNotes = "Includes 2 batteries and drill bit case"
            },
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-TLS-112",
                ShortTag = "MQ-1012",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Aluminum Folding Ladder (3m)",
                SerialNumber = "LDR-3M-201",
                Category = "Hand Tools",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 340000m,
                ConditionNotes = "Safety rubber feet intact"
            },
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-TLS-113",
                ShortTag = "MQ-1013",
                TrackingType = AssetTrackingType.BulkQuantity,
                AssetClass = AssetClass.BulkAndConsumables,
                Name = "Power Extension Cable Reel (30m)",
                SerialNumber = "BULK-EXT-30M",
                Category = "Bulk Supplies",
                Status = AssetStatus.Available,
                TotalQuantity = 12,
                AvailableQuantity = 10,
                ValueTzs = 1440000m,
                ConditionNotes = "10 in store, 2 assigned to field setup"
            },
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-TLS-114",
                ShortTag = "MQ-1014",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Backup Power Generator (5kVA)",
                SerialNumber = "GEN-5KVA-88",
                Category = "Power & Machinery",
                Status = AssetStatus.Maintenance,
                TotalQuantity = 1,
                AvailableQuantity = 0,
                ValueTzs = 4200000m,
                ConditionNotes = "Scheduled oil filter service"
            },
            new()
            {
                BusinessUnitId = buEventsId,
                BusinessUnitName = "Magique Events & Sound Ltd",
                OfficeLocation = "Mikocheni Main Store, Dar es Salaam",
                Code = "AST-TLS-115",
                ShortTag = "MQ-1015",
                TrackingType = AssetTrackingType.Serialized,
                AssetClass = AssetClass.HospitalityAndMachinery,
                Name = "Technician Toolbox (Wrenches & Pliers)",
                SerialNumber = "TLX-48PC-15",
                Category = "Hand Tools",
                Status = AssetStatus.Available,
                TotalQuantity = 1,
                AvailableQuantity = 1,
                ValueTzs = 290000m,
                ConditionNotes = "Complete 48-piece maintenance kit"
            }
        };

        var toAdd = simpleTools.Where(t => !existingCodes.Contains(t.Code)).ToList();
        if (toAdd.Count > 0)
        {
            await context.Assets.AddRangeAsync(toAdd);
            await context.SaveChangesAsync();
        }
    }

    private static async Task SeedClientsAndPortalAccountAsync(
        MagiqueDbContext context,
        IPasswordHasher passwordHasher)
    {
        var existingNames = (await context.ClientProfiles.Select(c => c.Name).ToListAsync())
            .ToHashSet(StringComparer.OrdinalIgnoreCase);

        var extraClients = new List<ClientProfile>
        {
            new()
            {
                ClientCode = "CLT-1004",
                Name = "Serena Hotel Dar es Salaam",
                TinNumber = "103-441-210",
                VrnNumber = "40044121",
                BillingAddress = "Ohio Street, Kivukoni, Dar es Salaam",
                Email = "accounts@serenahotels.co.tz",
                Phone = "+255 22 221 2500",
                MaxCreditLimit = 30000000m
            },
            new()
            {
                ClientCode = "CLT-1005",
                Name = "Azam Media Group",
                TinNumber = "104-612-890",
                VrnNumber = "40061289",
                BillingAddress = "Tabata Nelson Mandela Rd, Dar es Salaam",
                Email = "finance@azammedia.co.tz",
                Phone = "+255 22 286 0000",
                MaxCreditLimit = 45000000m
            },
            new()
            {
                ClientCode = "CLT-1006",
                Name = "NMB Bank PLC",
                TinNumber = "100-112-409",
                VrnNumber = "40011240",
                BillingAddress = "Ohio / Ali Hassan Mwinyi Rd, Dar es Salaam",
                Email = "procurement@nmbbank.co.tz",
                Phone = "+255 22 232 2000",
                MaxCreditLimit = 60000000m
            },
            new()
            {
                ClientCode = "CLT-1007",
                Name = "Precision Air Services PLC",
                TinNumber = "101-733-501",
                VrnNumber = "40073350",
                BillingAddress = "Diamond Plaza, Mirambo St, Dar es Salaam",
                Email = "ap@precisionairtz.com",
                Phone = "+255 22 216 8000",
                MaxCreditLimit = 25000000m
            }
        };

        var newClients = extraClients.Where(c => !existingNames.Contains(c.Name)).ToList();
        if (newClients.Count > 0)
        {
            await context.ClientProfiles.AddRangeAsync(newClients);
            await context.SaveChangesAsync();
        }

        // Provision a ready-to-test Client Portal account linked to Vodacom Tanzania PLC
        var vodacom = await context.ClientProfiles
            .FirstOrDefaultAsync(c => c.Name == "Vodacom Tanzania PLC");
        if (vodacom != null && vodacom.PortalUserId == null)
        {
            const string portalEmail = "portal@vodacom.co.tz";
            var existingPortalUser = await context.Users
                .FirstOrDefaultAsync(u => u.Email.ToLower() == portalEmail);

            if (existingPortalUser == null)
            {
                var (pHash, pSalt) = passwordHasher.HashPassword("VodaPortal#2026!");
                existingPortalUser = new EmployeeUser
                {
                    EmployeeCode = "CLT-PORTAL-01",
                    FullName = "Vodacom Accounts Payable",
                    Initials = "VP",
                    Email = portalEmail,
                    Department = "External Client",
                    Role = UserRole.EmployeeRequester,
                    UserType = UserType.ClientPortal,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitName = vodacom.Name,
                    OfficeLocation = vodacom.BillingAddress,
                    PasswordHash = pHash,
                    PasswordSalt = pSalt,
                    PinResetDue = false,
                    IsLocked = false
                };
                await context.Users.AddAsync(existingPortalUser);
                await context.SaveChangesAsync();
            }

            vodacom.PortalUserId = existingPortalUser.Id;
            await context.SaveChangesAsync();
        }
    }

    private static async Task SeedSampleInvoicesAsync(
        MagiqueDbContext context,
        Guid buMediaId,
        Guid buLoungeId,
        Guid buEventsId)
    {
        var existingNums = (await context.Invoices.Select(i => i.InvoiceNumber).ToListAsync())
            .ToHashSet(StringComparer.OrdinalIgnoreCase);

        var clients = await context.ClientProfiles.ToListAsync();
        ClientProfile? FindClient(string name) =>
            clients.FirstOrDefault(c => c.Name.Contains(name, StringComparison.OrdinalIgnoreCase));

        var vodacom = FindClient("Vodacom") ?? clients.FirstOrDefault();
        var crdb = FindClient("CRDB") ?? clients.FirstOrDefault();
        var azam = FindClient("Azam") ?? clients.FirstOrDefault();
        var nmb = FindClient("NMB") ?? clients.FirstOrDefault();
        var serena = FindClient("Serena") ?? clients.FirstOrDefault();
        var adminUser = await context.Users.FirstOrDefaultAsync(u => u.Email == "amara@magicalnetwork.co.tz")
                        ?? await context.Users.FirstOrDefaultAsync();

        if (vodacom == null) return;

        var now = DateTime.UtcNow;

        Invoice BuildInvoice(
            string number,
            Guid buId,
            ClientProfile? client,
            DocumentType docType,
            InvoiceStatus status,
            DateTime issueDate,
            DateTime dueDate,
            string? poNumber,
            string notes,
            params (string desc, int qty, decimal price, bool vat)[] lines)
        {
            var inv = new Invoice
            {
                InvoiceNumber = number,
                BusinessUnitId = buId,
                ClientProfileId = client?.Id,
                DocumentType = docType,
                Status = status,
                CurrencyCode = "TZS",
                ExchangeRate = 1m,
                ClientPoNumber = poNumber,
                IssueDate = issueDate,
                DueDate = dueDate,
                Notes = notes,
                CreatedByUserId = adminUser?.Id,
                CreatedBy = adminUser?.FullName ?? "System"
            };

            foreach (var line in lines)
            {
                inv.Items.Add(new InvoiceLineItem
                {
                    Description = line.desc,
                    Quantity = line.qty,
                    UnitPrice = line.price,
                    ApplyVat = line.vat,
                    Discount = 0m
                });
            }

            inv.SyncPersistedTotals();
            return inv;
        }

        var seeds = new List<Invoice>();

        if (!existingNums.Contains("INV-MQ-2612-0001"))
        {
            var inv1 = BuildInvoice(
                "INV-MQ-2612-0001", buEventsId, vodacom, DocumentType.TaxInvoice, InvoiceStatus.Sent,
                now.AddDays(-20), now.AddDays(-6), "PO-VD-8821",
                "Bank transfer settled to CRDB Account 0150-8842-00.",
                ("Event Tent & Hall Chair Setup (200 Pax)", 1, 2500000m, true),
                ("Portable Generator Hire + Fuel (2 Days)", 2, 450000m, true));
            inv1.RegisterPayment(new PaymentRecord
            {
                BusinessUnitId = buEventsId,
                Amount = inv1.GrandTotal,
                PaymentDate = now.AddDays(-10),
                PaymentMethod = "Bank Transfer",
                ExternalReference = "CRDB-TXN-99412",
                ReferenceNote = "Full invoice settlement",
                RecordedByUserId = adminUser?.Id,
                CreatedBy = adminUser?.FullName ?? "Finance"
            });
            seeds.Add(inv1);
        }

        if (!existingNums.Contains("INV-MQ-2612-0002"))
        {
            var inv2 = BuildInvoice(
                "INV-MQ-2612-0002", buLoungeId, vodacom, DocumentType.TaxInvoice, InvoiceStatus.Sent,
                now.AddDays(-7), now.AddDays(7), "PO-VD-8904",
                "50% deposit received via Lipa M-Pesa. Balance due in 7 days.",
                ("VIP Corporate Lounge Catering Package", 1, 3200000m, true),
                ("Beverage & Refreshments Tab", 1, 1800000m, true));
            inv2.RegisterPayment(new PaymentRecord
            {
                BusinessUnitId = buLoungeId,
                Amount = Math.Round(inv2.GrandTotal / 2m, 0),
                PaymentDate = now.AddDays(-5),
                PaymentMethod = "M-Pesa",
                ExternalReference = "MPESA-BL82910",
                ReferenceNote = "50% advance payment",
                RecordedByUserId = adminUser?.Id,
                CreatedBy = adminUser?.FullName ?? "Finance"
            });
            seeds.Add(inv2);
        }

        if (!existingNums.Contains("INV-MQ-2612-0003"))
        {
            seeds.Add(BuildInvoice(
                "INV-MQ-2612-0003", buMediaId, vodacom, DocumentType.TaxInvoice, InvoiceStatus.Sent,
                now.AddDays(-2), now.AddDays(12), "PO-VD-9012",
                "Payment terms: Net 14 days from issue date.",
                ("Office Laptop & Projector Rental (Monthly)", 3, 600000m, true),
                ("On-site Technical Support", 2, 350000m, true)));
        }

        if (!existingNums.Contains("INV-MQ-2612-0004"))
        {
            seeds.Add(BuildInvoice(
                "INV-MQ-2612-0004", buEventsId, crdb, DocumentType.TaxInvoice, InvoiceStatus.Overdue,
                now.AddDays(-25), now.AddDays(-11), "CRDB-LPO-410",
                "Reminder sent to CRDB Events Office.",
                ("Annual Staff Award Dinner Production", 1, 4800000m, true),
                ("Transport & Field Crew Logistics", 1, 900000m, false)));
        }

        if (!existingNums.Contains("PI-MQ-2612-0001"))
        {
            seeds.Add(BuildInvoice(
                "PI-MQ-2612-0001", buEventsId, vodacom, DocumentType.ProForma, InvoiceStatus.ProForma,
                now.AddDays(-1), now.AddDays(15), "REQ-VD-Q1",
                "Pro-Forma valid for 15 days. 50% deposit confirms booking.",
                ("Q1 Executive Retreat Venue & Hospitality", 1, 6500000m, true),
                ("Barista & Coffee Station Setup", 2, 400000m, true)));
        }

        if (!existingNums.Contains("QT-MQ-2612-0001"))
        {
            seeds.Add(BuildInvoice(
                "QT-MQ-2612-0001", buMediaId, azam, DocumentType.Quotation, InvoiceStatus.Sent,
                now.AddDays(-3), now.AddDays(21), null,
                "Commercial estimate for weekend roadshow equipment.",
                ("Generator 5kVA + Extension Cable Reels", 2, 500000m, true),
                ("Display Projector & Screen Package", 1, 1200000m, true)));
        }

        if (!existingNums.Contains("INV-MQ-2612-0005"))
        {
            var inv5 = BuildInvoice(
                "INV-MQ-2612-0005", buLoungeId, nmb, DocumentType.TaxInvoice, InvoiceStatus.Sent,
                now.AddDays(-12), now.AddDays(-2), "NMB-PO-772",
                "Paid in full via NMB internal transfer.",
                ("Executive Boardroom Lunch & Drinks (35 Guests)", 35, 85000m, true));
            inv5.RegisterPayment(new PaymentRecord
            {
                BusinessUnitId = buLoungeId,
                Amount = inv5.GrandTotal,
                PaymentDate = now.AddDays(-4),
                PaymentMethod = "Bank Transfer",
                ExternalReference = "NMB-TRF-55201",
                ReferenceNote = "Full settlement",
                RecordedByUserId = adminUser?.Id,
                CreatedBy = adminUser?.FullName ?? "Finance"
            });
            seeds.Add(inv5);
        }

        if (!existingNums.Contains("INV-MQ-2612-0006"))
        {
            seeds.Add(BuildInvoice(
                "INV-MQ-2612-0006", buMediaId, serena, DocumentType.TaxInvoice, InvoiceStatus.Draft,
                now, now.AddDays(14), null,
                "Draft invoice ready for review in Invoice Composer.",
                ("Printer & Office Workstation Support", 4, 250000m, true)));
        }

        if (seeds.Count > 0)
        {
            await context.Invoices.AddRangeAsync(seeds);
            await context.SaveChangesAsync();
        }
    }

    private static async Task SeedSampleBarActivityAsync(
        MagiqueDbContext context,
        Guid buLoungeId)
    {
        var stations = await context.BarStations.Where(s => s.BusinessUnitId == buLoungeId).ToListAsync();
        var products = await context.BarProducts.Where(p => p.BusinessUnitId == buLoungeId).ToListAsync();
        var beerStation = stations.FirstOrDefault(s => s.StationType == BarStationType.LocalBeerAndSoda) ?? stations.FirstOrDefault();
        var kitchenStation = stations.FirstOrDefault(s => s.StationType == BarStationType.Kitchen) ?? beerStation;
        if (beerStation == null || products.Count == 0) return;

        // Add familiar simple drinks & snacks if missing
        var existingBarCodes = products.Select(p => p.Code).ToHashSet(StringComparer.OrdinalIgnoreCase);
        var extraBarItems = new List<BarProduct>
        {
            new()
            {
                BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                DefaultStationId = beerStation.Id, Code = "BEV-BER-003", Name = "Castle Lite 330ml", Category = "Beer", UnitType = "BTL",
                TrackingMode = BarProductTrackingMode.CrateAndUnit, VolumeMl = 330, UnitsPerCrate = 24, CostPriceTzs = 4200m, PriceTzs = 8000m,
                MainStoreUnits = 160, FrontBarUnits = 48, MinReorderPoint = 24
            },
            new()
            {
                BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                DefaultStationId = beerStation.Id, Code = "BEV-SDR-003", Name = "Coca-Cola Zero 350ml", Category = "SoftDrink", UnitType = "BTL",
                TrackingMode = BarProductTrackingMode.CrateAndUnit, VolumeMl = 350, UnitsPerCrate = 24, CostPriceTzs = 1500m, PriceTzs = 4000m,
                MainStoreUnits = 140, FrontBarUnits = 42, MinReorderPoint = 20
            },
            new()
            {
                BusinessUnitId = buLoungeId, BusinessUnitName = "Magique Luxury Lounge Ltd", OfficeLocation = "Oysterbay Promenade, Dar es Salaam",
                DefaultStationId = kitchenStation?.Id ?? beerStation.Id, Code = "FOD-JIK-003", Name = "Grilled Chicken & Chips", Category = "Food", UnitType = "PLATE",
                TrackingMode = BarProductTrackingMode.PortionOrService, VolumeMl = 0, UnitsPerCrate = 1, CostPriceTzs = 9500m, PriceTzs = 22000m,
                MainStoreUnits = 0, FrontBarUnits = 0, MinReorderPoint = 0
            }
        };

        foreach (var item in extraBarItems.Where(i => !existingBarCodes.Contains(i.Code)))
        {
            await context.BarProducts.AddAsync(item);
            products.Add(item);
        }
        await context.SaveChangesAsync();

        var waiter = await context.Users.FirstOrDefaultAsync(u => u.Role == UserRole.WaiterFloorStaff)
                     ?? await context.Users.FirstOrDefaultAsync();
        var cashier = await context.Users.FirstOrDefaultAsync(u => u.Role == UserRole.BarOperationsManager)
                      ?? waiter;
        if (waiter == null || cashier == null) return;

        // Seed 1 active open shift for Beer & Soda station if none exists
        if (!await context.BarShifts.AnyAsync())
        {
            await context.BarShifts.AddAsync(new BarShift
            {
                BusinessUnitId = buLoungeId,
                ShiftCode = "SHF-STG-0001",
                BarStationId = beerStation.Id,
                OutgoingUserId = cashier.Id,
                OutgoingUserName = cashier.FullName,
                Status = BarShiftStatus.Active,
                OpeningCashFloatTzs = 250000m,
                Notes = "Staging evening lounge shift active"
            });
            await context.SaveChangesAsync();
        }

        // Seed sample Bar Orders & BDS Tickets if none exist
        if (!await context.BarOrders.AnyAsync())
        {
            var table1 = await context.VenueTables.FirstOrDefaultAsync(t => t.BusinessUnitId == buLoungeId);
            var beer = products.FirstOrDefault(p => p.Category == "Beer") ?? products.First();
            var soda = products.FirstOrDefault(p => p.Category == "SoftDrink") ?? beer;
            var food = products.FirstOrDefault(p => p.Category == "Food" || p.Category == "Kitchen" || p.Category == "Chipsi") ?? beer;
            var now = DateTime.UtcNow;

            // 1. Completed & Issued Order (for Reports & Sales History)
            var ord1 = new BarOrder
            {
                OrderNumber = "BAR-STG-0001",
                BusinessUnitId = buLoungeId,
                VenueTableId = table1?.Id,
                TableOrTabLabel = table1?.Label ?? "Table 01",
                WaiterUserId = waiter.Id,
                WaiterName = waiter.FullName,
                BartenderUserId = cashier.Id,
                PaymentMode = BarPaymentMode.PayFirst,
                PaymentStatus = BarPaymentStatus.Paid,
                TotalAmountTzs = (beer.PriceTzs * 3) + (food.PriceTzs),
                PaidAmountTzs = (beer.PriceTzs * 3) + (food.PriceTzs),
                PaymentMethod = "M-Pesa",
                Status = BarOrderStatus.Completed,
                CreatedAt = now.AddMinutes(-35)
            };
            var tkt1 = new BarStationTicket
            {
                BusinessUnitId = buLoungeId,
                TicketNumber = "TKT-STG-0001",
                BarOrder = ord1,
                BarStationId = beerStation.Id,
                Status = BarTicketStatus.Issued,
                IssuedByUserId = cashier.Id,
                IssuedByName = cashier.FullName,
                CreatedAt = now.AddMinutes(-35),
                IssuedAt = now.AddMinutes(-31)
            };
            ord1.Tickets.Add(tkt1);
            ord1.Items.Add(new BarOrderItem
            {
                BarStationId = beerStation.Id,
                BarStationTicketId = tkt1.Id,
                BarProductId = beer.Id,
                ItemName = beer.Name,
                Quantity = 3,
                UnitPriceTzs = beer.PriceTzs,
                LineTotalTzs = beer.PriceTzs * 3
            });
            ord1.Items.Add(new BarOrderItem
            {
                BarStationId = kitchenStation?.Id ?? beerStation.Id,
                BarStationTicketId = tkt1.Id,
                BarProductId = food.Id,
                SaleMode = BarOrderItemSaleMode.Portion,
                ItemName = food.Name,
                Quantity = 1,
                UnitPriceTzs = food.PriceTzs,
                LineTotalTzs = food.PriceTzs
            });
            ord1.Payments.Add(new BarOrderPayment
            {
                BusinessUnitId = buLoungeId,
                PaymentMethod = "M-Pesa",
                ReferenceCode = "MP-BAR-1001",
                AmountTzs = ord1.TotalAmountTzs,
                CashierUserId = cashier.Id,
                CashierName = cashier.FullName,
                PaidAt = now.AddMinutes(-33)
            });

            // 2. Open Table Tab awaiting Cashier payment
            var ord2 = new BarOrder
            {
                OrderNumber = "BAR-STG-0002",
                BusinessUnitId = buLoungeId,
                TableOrTabLabel = "VIP Booth 2",
                WaiterUserId = waiter.Id,
                WaiterName = waiter.FullName,
                PaymentMode = BarPaymentMode.OpenTab,
                PaymentStatus = BarPaymentStatus.Unpaid,
                TotalAmountTzs = (beer.PriceTzs * 2) + (soda.PriceTzs * 2),
                PaidAmountTzs = 0m,
                PaymentMethod = "Pending",
                Status = BarOrderStatus.Open,
                CreatedAt = now.AddMinutes(-12)
            };
            var tkt2 = new BarStationTicket
            {
                BusinessUnitId = buLoungeId,
                TicketNumber = "TKT-STG-0002",
                BarOrder = ord2,
                BarStationId = beerStation.Id,
                Status = BarTicketStatus.AwaitingPayment,
                CreatedAt = now.AddMinutes(-12)
            };
            ord2.Tickets.Add(tkt2);
            ord2.Items.Add(new BarOrderItem
            {
                BarStationId = beerStation.Id,
                BarStationTicketId = tkt2.Id,
                BarProductId = beer.Id,
                ItemName = beer.Name,
                Quantity = 2,
                UnitPriceTzs = beer.PriceTzs,
                LineTotalTzs = beer.PriceTzs * 2
            });
            ord2.Items.Add(new BarOrderItem
            {
                BarStationId = beerStation.Id,
                BarStationTicketId = tkt2.Id,
                BarProductId = soda.Id,
                ItemName = soda.Name,
                Quantity = 2,
                UnitPriceTzs = soda.PriceTzs,
                LineTotalTzs = soda.PriceTzs * 2
            });

            // 3. Paid Order currently Queued at Counter BDS Queue (demonstrates SLA aging pill)
            var ord3 = new BarOrder
            {
                OrderNumber = "BAR-STG-0003",
                BusinessUnitId = buLoungeId,
                TableOrTabLabel = "Patio 4",
                WaiterUserId = waiter.Id,
                WaiterName = waiter.FullName,
                BartenderUserId = cashier.Id,
                PaymentMode = BarPaymentMode.PayFirst,
                PaymentStatus = BarPaymentStatus.Paid,
                TotalAmountTzs = food.PriceTzs + (soda.PriceTzs * 2),
                PaidAmountTzs = food.PriceTzs + (soda.PriceTzs * 2),
                PaymentMethod = "Cash",
                Status = BarOrderStatus.Open,
                CreatedAt = now.AddMinutes(-4)
            };
            var tkt3 = new BarStationTicket
            {
                BusinessUnitId = buLoungeId,
                TicketNumber = "TKT-STG-0003",
                BarOrder = ord3,
                BarStationId = beerStation.Id,
                Status = BarTicketStatus.Queued,
                CreatedAt = now.AddMinutes(-4)
            };
            ord3.Tickets.Add(tkt3);
            ord3.Items.Add(new BarOrderItem
            {
                BarStationId = beerStation.Id,
                BarStationTicketId = tkt3.Id,
                BarProductId = food.Id,
                SaleMode = BarOrderItemSaleMode.Portion,
                ItemName = food.Name,
                Quantity = 1,
                UnitPriceTzs = food.PriceTzs,
                LineTotalTzs = food.PriceTzs
            });
            ord3.Items.Add(new BarOrderItem
            {
                BarStationId = beerStation.Id,
                BarStationTicketId = tkt3.Id,
                BarProductId = soda.Id,
                ItemName = soda.Name,
                Quantity = 2,
                UnitPriceTzs = soda.PriceTzs,
                LineTotalTzs = soda.PriceTzs * 2
            });
            ord3.Payments.Add(new BarOrderPayment
            {
                BusinessUnitId = buLoungeId,
                PaymentMethod = "Cash",
                ReferenceCode = "CASH-BAR-1003",
                AmountTzs = ord3.TotalAmountTzs,
                CashierUserId = cashier.Id,
                CashierName = cashier.FullName,
                PaidAt = now.AddMinutes(-4)
            });

            await context.BarOrders.AddRangeAsync(ord1, ord2, ord3);
            await context.SaveChangesAsync();
        }
    }
}
