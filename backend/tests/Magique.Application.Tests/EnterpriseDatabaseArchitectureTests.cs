using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Bar;
using Magique.Application.Features.Invoices.Commands;
using Magique.Application.Features.Invoices.Queries;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Seed;
using Magique.Infrastructure.Persistence.Services;
using Magique.Infrastructure.Security;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace Magique.Application.Tests;

public class EnterpriseDatabaseArchitectureTests
{
    private sealed class StubInvoiceSequenceGenerator : IInvoiceSequenceGenerator
    {
        private int _counter;
        public Task<string> GenerateNextSequenceAsync(Guid businessUnitId, string buCodePrefix, DocumentType docType, CancellationToken cancellationToken = default)
        {
            _counter++;
            return Task.FromResult($"INV-{buCodePrefix}-2611-{_counter:D4}");
        }
    }

    private static MagiqueDbContext CreateDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase($"EnterpriseDbTest_{Guid.NewGuid()}")
            .Options;
        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAuditService(MagiqueDbContext context) =>
        new(context, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    [Fact]
    public async Task BarOperations_ShouldPersistImmutableStockMovements_AndBarOrders()
    {
        using var db = CreateDbContext();
        var audit = CreateAuditService(db);

        var bu = new BusinessUnit { Code = "MQ-LOUNGE", Name = "Magique Lounge", BusinessType = "Hospitality", OfficeLocation = "Oysterbay" };
        var bartender = new EmployeeUser { EmployeeCode = "EMP-009", FullName = "Juma Bar", Initials = "JB", Email = "juma@test.tz", Role = UserRole.FrontBarBartender, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        var product = new BarProduct
        {
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "BEV-WKY-01",
            Name = "JW Black 750ml",
            Category = "Whisky",
            UnitType = "BTL",
            VolumeMl = 750,
            CostPriceTzs = 110000m,
            PriceTzs = 180000m,
            MainStoreUnits = 10,
            FrontBarUnits = 5,
            FrontBarOpenMl = 500,
            MinReorderPoint = 2
        };
        var recipe = new DrinkRecipe
        {
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            Code = "RCP-OLD",
            Name = "Old Fashioned",
            Category = "Cocktail",
            SellingPriceTzs = 28000m,
            Ingredients = new List<DrinkRecipeIngredient>
            {
                new() { BarProductId = product.Id, BarProduct = product, PortionMl = 60, ServingsCount = 1 }
            }
        };

        db.BusinessUnits.Add(bu);
        db.Users.Add(bartender);
        db.BarProducts.Add(product);
        db.DrinkRecipes.Add(recipe);
        await db.SaveChangesAsync();

        // 1. Receive GRN stock
        var receiveHandler = new ReceiveBarStockCommandHandler(db, audit);
        await receiveHandler.Handle(new ReceiveBarStockCommand(product.Id, 6, "GRN-001", bartender.Id), CancellationToken.None);

        // 2. Transfer to Front Bar
        var transferHandler = new TransferToFrontBarCommandHandler(db, audit);
        await transferHandler.Handle(new TransferToFrontBarCommand(product.Id, 2, bartender.Id), CancellationToken.None);

        // 3. Dispense 2 cocktails
        var dispenseHandler = new DispenseRecipeOrderCommandHandler(db, audit);
        await dispenseHandler.Handle(new DispenseRecipeOrderCommand(recipe.Id, 2, bartender.Id), CancellationToken.None);

        // Assert immutable movement ledger captured all 3 operations
        var movements = await db.BarStockMovements.OrderBy(m => m.CreatedAt).ToListAsync();
        Assert.Equal(3, movements.Count);
        Assert.Equal(BarStockMovementType.PurchaseReceive, movements[0].MovementType);
        Assert.Equal(6, movements[0].DeltaMainStoreUnits);
        Assert.Equal(110000m, movements[0].UnitCostTzs);

        Assert.Equal(BarStockMovementType.TransferToFrontBar, movements[1].MovementType);
        Assert.Equal(-2, movements[1].DeltaMainStoreUnits);
        Assert.Equal(2, movements[1].DeltaFrontBarUnits);

        Assert.Equal(BarStockMovementType.RecipeDepletion, movements[2].MovementType);
        Assert.Equal(-120, movements[2].DeltaOpenMl);

        // Assert persisted POS order & line item
        var orders = await db.BarOrders.Include(o => o.Items).ToListAsync();
        Assert.Single(orders);
        Assert.Equal(56000m, orders[0].TotalAmountTzs);
        Assert.Single(orders[0].Items, i => i.ItemName == "Old Fashioned" && i.Quantity == 2);
        Assert.Equal(orders[0].Id, movements[2].ReferenceEntityId);
    }

    [Fact]
    public async Task DamagedCheckIn_AndSettleRepair_ShouldTrackFullAssetMaintenanceIncidentLifecycle()
    {
        using var db = CreateDbContext();
        var audit = CreateAuditService(db);

        var bu = new BusinessUnit { Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Production", OfficeLocation = "Masaki" };
        var keeper = new EmployeeUser { EmployeeCode = "EMP-008", FullName = "Keeper", Initials = "KP", Email = "keeper@test.tz", Role = UserRole.AssetStoreKeeper, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        var asset = new AssetItem
        {
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = "AST-CAM-001",
            ShortTag = "MQ-0099",
            Name = "Sony FX6",
            Category = "Cameras",
            Status = AssetStatus.OnLocationGig,
            TotalQuantity = 1,
            AvailableQuantity = 0,
            ValueTzs = 14000000m
        };

        db.BusinessUnits.Add(bu);
        db.Users.Add(keeper);
        db.Assets.Add(asset);
        await db.SaveChangesAsync();

        // Check in damaged -> creates AssetMaintenanceIncident
        var checkInHandler = new PragmaticCheckInCommandHandler(db, audit);
        var checkInRes = await checkInHandler.Handle(new PragmaticCheckInCommand(
            AssetTagOrCode: "MQ-0099",
            StoreKeeperUserId: keeper.Id,
            IsDamaged: true,
            DamageNotes: "Cracked SDI port",
            EstimatedCostTzs: 450000m,
            BillToCustodian: true
        ), CancellationToken.None);

        Assert.True(checkInRes.IsSuccess);
        var incident = await db.AssetMaintenanceIncidents.SingleAsync();
        Assert.Equal(MaintenanceIncidentStatus.Reported, incident.Status);
        Assert.Equal("Cracked SDI port", incident.DamageDescription);
        Assert.Equal(450000m, incident.EstimatedRepairCostTzs);

        // Settle repair -> resolves incident cleanly
        var settleHandler = new SettleRepairInvoiceCommandHandler(db, audit);
        var settleRes = await settleHandler.Handle(new SettleRepairInvoiceCommand(
            AssetTagOrCode: "MQ-0099",
            ActualRepairCostTzs: 420000m,
            InvoiceRef: "WRK-2026-88",
            Notes: "Replaced SDI board",
            SettledByUserId: keeper.Id
        ), CancellationToken.None);

        Assert.True(settleRes.IsSuccess);
        var updatedIncident = await db.AssetMaintenanceIncidents.SingleAsync();
        Assert.Equal(MaintenanceIncidentStatus.Repaired, updatedIncident.Status);
        Assert.Equal(420000m, updatedIncident.ActualRepairCostTzs);
        Assert.Equal("WRK-2026-88", updatedIncident.RepairInvoiceRef);
        Assert.NotNull(updatedIncident.SettledAt);
    }

    [Fact]
    public async Task InvoiceAndPayment_ShouldPersistTotals_AndAuditUserForeignKeys()
    {
        using var db = CreateDbContext();
        var seqGen = new StubInvoiceSequenceGenerator();

        var bu = new BusinessUnit { Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Production", OfficeLocation = "Masaki" };
        var accountant = new EmployeeUser { EmployeeCode = "EMP-010", FullName = "Acc", Initials = "AC", Email = "acc@test.tz", Role = UserRole.AccountantBilling, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        db.BusinessUnits.Add(bu);
        db.Users.Add(accountant);
        await db.SaveChangesAsync();

        var createHandler = new CreateInvoiceCommandHandler(db, seqGen);
        var invoiceId = await createHandler.Handle(new CreateInvoiceCommand(
            BusinessUnitId: bu.Id,
            ActorUserId: accountant.Id,
            ClientProfileId: null,
            WalkInClientName: "Walk-In Studio Client",
            WalkInClientTin: null,
            WalkInClientAddress: "Masaki",
            CurrencyCode: "TZS",
            ExchangeRate: 1m,
            ClientPoNumber: "PO-77",
            DocumentType: DocumentType.TaxInvoice,
            Items: new List<CreateInvoiceLineItemCommand>
            {
                new("Camera Rental", 2, 500000m, true, 0m)
            },
            Notes: null
        ), CancellationToken.None);

        var created = await db.Invoices.SingleAsync(i => i.Id == invoiceId);
        Assert.Equal(accountant.Id, created.CreatedByUserId);
        Assert.Equal(1000000m, created.PersistedSubtotal);
        Assert.Equal(180000m, created.PersistedVat);
        Assert.Equal(1180000m, created.PersistedGrandTotal);
        Assert.Equal(0m, created.PersistedAmountPaid);

        var payHandler = new RegisterPaymentCommandHandler(db);
        await payHandler.Handle(new RegisterPaymentCommand(invoiceId, accountant.Id, 600000m, "BankTransfer", "CRDB-9981"), CancellationToken.None);

        var updated = await db.Invoices.Include(i => i.Payments).SingleAsync(i => i.Id == invoiceId);
        Assert.Equal(InvoiceStatus.PartiallyPaid, updated.Status);
        Assert.Equal(600000m, updated.PersistedAmountPaid);
        var payment = Assert.Single(updated.Payments);
        Assert.Equal(bu.Id, payment.BusinessUnitId);
        Assert.Equal(accountant.Id, payment.RecordedByUserId);
    }

    [Fact]
    public async Task InvoiceLifecycle_ShouldGuardVoidAndDraftPayments_AndReturnEnrichedDtos()
    {
        using var db = CreateDbContext();
        var audit = CreateAuditService(db);
        var seqGen = new StubInvoiceSequenceGenerator();

        var bu = new BusinessUnit { Code = "MQ-EVENTS", Name = "Magique Events", BusinessType = "Events", OfficeLocation = "Masaki" };
        var accountant = new EmployeeUser { EmployeeCode = "EMP-011", FullName = "Billing Lead", Initials = "BL", Email = "billing@test.tz", Role = UserRole.AccountantBilling, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        db.BusinessUnits.Add(bu);
        db.Users.Add(accountant);
        await db.SaveChangesAsync();

        var createHandler = new CreateInvoiceCommandHandler(db, seqGen, audit);
        var draftId = await createHandler.Handle(new CreateInvoiceCommand(
            BusinessUnitId: bu.Id,
            ActorUserId: accountant.Id,
            ClientProfileId: null,
            WalkInClientName: "Draft Client",
            WalkInClientTin: "111-222-333",
            WalkInClientAddress: "Oysterbay",
            CurrencyCode: "TZS",
            ExchangeRate: 1m,
            ClientPoNumber: "PO-DRAFT",
            DocumentType: DocumentType.TaxInvoice,
            Items: new List<CreateInvoiceLineItemCommand> { new("Stage Canopy", 1, 1000000m, true, 100000m) },
            Notes: "Initial draft note",
            DueDate: DateTime.UtcNow.AddDays(-2),
            SaveAsDraft: true
        ), CancellationToken.None);

        // Payment must be rejected while invoice is Draft
        var payHandler = new RegisterPaymentCommandHandler(db, audit);
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            payHandler.Handle(new RegisterPaymentCommand(draftId, accountant.Id, 500000m, "Cash"), CancellationToken.None));

        // Void draft and verify subsequent payment and duplicate void are blocked
        var voidHandler = new VoidInvoiceCommandHandler(db, audit);
        Assert.True(await voidHandler.Handle(new VoidInvoiceCommand(draftId, accountant.Id, "Cancelled by client"), CancellationToken.None));
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            voidHandler.Handle(new VoidInvoiceCommand(draftId, accountant.Id, "Again"), CancellationToken.None));
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            payHandler.Handle(new RegisterPaymentCommand(draftId, accountant.Id, 500000m, "Cash"), CancellationToken.None));

        // Verify query DTO returns enriched fields and IsOverdue == false on cancelled invoice
        var queryHandler = new GetInvoicesByBusinessUnitQueryHandler(db);
        var dtos = await queryHandler.Handle(new GetInvoicesByBusinessUnitQuery(accountant.Id, bu.Id), CancellationToken.None);
        var dto = Assert.Single(dtos);
        Assert.Equal("Cancelled", dto.Status);
        Assert.False(dto.IsOverdue);
        Assert.Equal("111-222-333", dto.WalkInClientTin);
        Assert.Contains("Initial draft note", dto.Notes);
        Assert.Equal(900000m, dto.Subtotal);
        Assert.Equal(162000m, dto.TotalVat);
    }

    [Fact]
    public async Task ActivateStaff_ShouldUpsertMultiCompanyRoleAssignment_AndDatabaseSeederIsIdempotent()
    {
        using var db = CreateDbContext();
        var pwdHasher = new Pbkdf2PasswordHasher();
        var pinHasher = new Argon2PinHasher();

        // Run full enterprise seeder twice to verify idempotency across all 6 schemas
        await DatabaseSeeder.SeedInitialUsersAsync(db, pwdHasher, pinHasher, "Password123!", "1234");
        await DatabaseSeeder.SeedInitialUsersAsync(db, pwdHasher, pinHasher, "Password123!", "1234");

        Assert.True(await db.Locations.CountAsync() >= 5);
        Assert.True(await db.AssetCategories.CountAsync() >= 6);
        Assert.True(await db.Vendors.CountAsync() >= 3);
        Assert.Equal(Enum.GetValues<UserRole>().Length, await db.Roles.CountAsync());
        Assert.True(await db.Permissions.CountAsync() > 15);
        Assert.True(await db.RolePermissions.CountAsync() > 30);
        Assert.True(await db.UserBusinessUnitRoles.CountAsync() > 0);
        Assert.True(await db.ClientProfiles.AllAsync(c => !string.IsNullOrEmpty(c.ClientCode)));

        // Verify non-login HR profile (UserId = null) coexists cleanly
        var nonLoginDriver = new EmployeeProfile
        {
            UserId = null,
            EmployeeCode = "EMP-1099",
            EmploymentType = UserType.Employee,
            DepartmentName = "Operations",
            JobTitle = "Event Truck Driver"
        };
        db.EmployeeProfiles.Add(nonLoginDriver);
        await db.SaveChangesAsync();
        Assert.True(await db.EmployeeProfiles.AnyAsync(p => p.EmployeeCode == "EMP-1099" && p.UserId == null));

        // Activate a pending staff user and verify iam.user_business_unit_roles is populated
        var admin = await db.Users.FirstAsync(u => u.Role == UserRole.ManagingDirector);
        var bu = await db.BusinessUnits.FirstAsync(b => b.Code == "MQ-EVENTS");
        var dept = await db.Departments.FirstAsync(d => d.BusinessUnitId == bu.Id);
        var pending = new EmployeeUser
        {
            EmployeeCode = "REG-2026-999",
            FullName = "Joseph Test",
            Initials = "JT",
            Email = "joseph.enterprise@test.tz",
            AccountStatus = AccountStatus.PendingActivation
        };
        db.Users.Add(pending);
        await db.SaveChangesAsync();

        var audit = CreateAuditService(db);
        var codeGen = new EmployeeCodeGenerator(db);
        var activateHandler = new ActivateStaffCommandHandler(db, audit, pinHasher, null, codeGen);

        var result = await activateHandler.Handle(new ActivateStaffCommand(
            StaffUserId: pending.Id,
            AdminUserId: admin.Id,
            OfficialEmployeeCode: null,
            AssignedRole: UserRole.AssetStoreKeeper,
            Department: dept.Name,
            BusinessUnitId: bu.Id,
            Scope: UserScope.BusinessUnit,
            AdminPin: "1234",
            DepartmentId: dept.Id,
            UserType: UserType.Employee
        ), CancellationToken.None);

        Assert.Equal("EMP-1001", result.EmployeeCode);
        var assignment = await db.UserBusinessUnitRoles.SingleAsync(a => a.UserId == pending.Id);
        Assert.Equal(bu.Id, assignment.BusinessUnitId);
        Assert.Equal(dept.Id, assignment.DepartmentId);
        Assert.Equal(UserRole.AssetStoreKeeper, assignment.Role);
        Assert.NotNull(assignment.RoleId);
    }
}
