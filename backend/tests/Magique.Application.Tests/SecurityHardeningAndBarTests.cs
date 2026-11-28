using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.AspNetCore.Http;
using Magique.Application.Common.Validators;
using Magique.Application.Features.Audit.Queries;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Bar;
using Magique.Application.Features.Invoices.Commands;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Seed;
using Magique.Infrastructure.Persistence.Services;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class SecurityHardeningAndBarTests
{
    private static MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAuditService(MagiqueDbContext context) =>
        new(context, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    [Fact]
    public async Task Login_Must_Reject_Former_Master_Password_Backdoor()
    {
        using var context = CreateInMemoryDbContext();
        var passwordHasher = new Pbkdf2PasswordHasher();
        var (hash, salt) = passwordHasher.HashPassword("UltraSecure!2026#Prod");

        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Amara Mushi",
            Email = "amara@magicalnetwork.co.tz",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active,
            PasswordHash = hash,
            PasswordSalt = salt
        };
        await context.Users.AddAsync(user);
        await context.SaveChangesAsync();

        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?> { ["JwtSettings:Secret"] = "UnitTestSecretKey_AtLeast64CharactersLongForSecurityVerification123!" })
            .Build();
        var handler = new LoginCommandHandler(context, passwordHasher, new JwtTokenGenerator(config), CreateAuditService(context));

        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new LoginCommand(user.Email, "Password123!"), CancellationToken.None));

        Assert.Equal(1, user.FailedLoginAttempts);
    }

    [Fact]
    public async Task StepUp_AdminPin_Cannot_Be_Bypassed_By_Omitting_Pin()
    {
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("5829");
        var auditService = CreateAuditService(context);

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Media", OfficeLocation = "Masaki" };
        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Amara Mushi",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };
        var applicant = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "REG-2026-010",
            FullName = "Test Applicant",
            Email = "applicant@magicalnetwork.co.tz",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.PendingActivation
        };
        await context.BusinessUnits.AddAsync(bu);
        await context.Users.AddRangeAsync(admin, applicant);
        await context.SaveChangesAsync();

        var activateHandler = new ActivateStaffCommandHandler(context, auditService, pinHasher);
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            activateHandler.Handle(
                new ActivateStaffCommand(applicant.Id, admin.Id, "EMP-099", UserRole.AssetStoreKeeper, "Ops", bu.Id, AdminPin: null),
                CancellationToken.None));

        var unlockHandler = new UnlockUserCommandHandler(context, auditService, pinHasher);
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            unlockHandler.Handle(new UnlockUserCommand(applicant.Id, admin.Id, AdminPin: ""), CancellationToken.None));

        Assert.Equal(AccountStatus.PendingActivation, applicant.AccountStatus);
        Assert.Contains(await context.SecurityAuditLogs.ToListAsync(), l => l.Action == "STEP_UP_PIN_MISSING");
    }

    [Fact]
    public async Task VerifyPin_Must_Not_Accept_Fallback_1234_When_Hash_Missing()
    {
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-077",
            FullName = "No Pin User",
            Role = UserRole.WaiterFloorStaff,
            AccountStatus = AccountStatus.Active,
            PinHash = "",
            PinSalt = ""
        };
        await context.Users.AddAsync(user);
        await context.SaveChangesAsync();

        var handler = new VerifyPinCommandHandler(context, pinHasher, CreateAuditService(context));
        var response = await handler.Handle(new VerifyPinCommand(user.Id, "1234"), CancellationToken.None);

        Assert.False(response.IsSuccess);
    }

    [Fact]
    public async Task ChangePin_Must_Reject_Trivial_Pins()
    {
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("5829");
        var user = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-078",
            FullName = "Pin Rotate User",
            Role = UserRole.AssetStoreKeeper,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };
        await context.Users.AddAsync(user);
        await context.SaveChangesAsync();

        var handler = new ChangePinCommandHandler(context, pinHasher, CreateAuditService(context));
        await Assert.ThrowsAsync<ArgumentException>(() =>
            handler.Handle(new ChangePinCommand(user.Id, "5829", "1234"), CancellationToken.None));
    }

    [Fact]
    public async Task Invoice_Lifecycle_Preserves_SHA256_Audit_Ledger_Integrity()
    {
        using var context = CreateInMemoryDbContext();
        var auditService = CreateAuditService(context);
        var sequenceGenerator = new InvoiceSequenceGenerator(context);

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media", BusinessType = "Media", OfficeLocation = "Masaki" };
        var accountant = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-005",
            FullName = "Neema Joseph",
            Email = "neema@magicalnetwork.co.tz",
            Role = UserRole.AccountantBilling,
            Scope = UserScope.Global,
            AccountStatus = AccountStatus.Active
        };
        await context.BusinessUnits.AddAsync(bu);
        await context.Users.AddAsync(accountant);
        await context.SaveChangesAsync();

        var createHandler = new CreateInvoiceCommandHandler(context, sequenceGenerator, auditService);
        var invoiceId = await createHandler.Handle(new CreateInvoiceCommand(
            bu.Id,
            accountant.Id,
            null,
            "Walk-In Corporate Client",
            "100-555-777",
            "Dar es Salaam",
            "TZS",
            1.0m,
            "PO-2026-01",
            DocumentType.TaxInvoice,
            new List<CreateInvoiceLineItemCommand> { new("LED Wall Rental", 1, 5000000m, true, 0m) },
            null
        ), CancellationToken.None);

        var payHandler = new RegisterPaymentCommandHandler(context, auditService);
        await payHandler.Handle(new RegisterPaymentCommand(invoiceId, accountant.Id, 2000000m, "Bank Transfer", "TXN-001"), CancellationToken.None);

        var verifyHandler = new VerifyAuditLedgerQueryHandler(context);
        var integrity = await verifyHandler.Handle(new VerifyAuditLedgerQuery(), CancellationToken.None);

        Assert.True(integrity.IsTamperFree);
        Assert.Equal(2, integrity.VerifiedRecordsCount);
        Assert.Null(integrity.CorruptedSequenceNumber);
    }

    [Fact]
    public async Task DatabaseSeeder_Seeds_All_Master_Data_With_Unique_Salts_And_Bar_Recipe_Depletion_Works()
    {
        using var context = CreateInMemoryDbContext();
        var passwordHasher = new Pbkdf2PasswordHasher();
        var pinHasher = new Argon2PinHasher();

        await DatabaseSeeder.SeedInitialUsersAsync(context, passwordHasher, pinHasher, "SeedPass!2026", "4829");

        var users = await context.Users.ToListAsync();
        Assert.True(users.Count >= 12);
        // Every user must have a distinct cryptographic password salt and PIN salt
        Assert.Equal(users.Count, users.Select(u => u.PasswordSalt).Distinct().Count());
        Assert.Equal(users.Count, users.Select(u => u.PinSalt).Distinct().Count());
        Assert.All(users, u => Assert.True(u.PinResetDue));

        // Verify all 4 master data domains seeded
        Assert.Equal(3, await context.BusinessUnits.CountAsync());
        Assert.True(await context.Assets.CountAsync() >= 12);
        Assert.Equal(3, await context.ClientProfiles.CountAsync());
        Assert.True(await context.BarProducts.CountAsync() >= 5);
        Assert.True(await context.DrinkRecipes.CountAsync() >= 4);

        // Verify recipe auto-depletion & blind shift audit shrinkage detection
        var auditService = CreateAuditService(context);
        var bartender = users.First(u => u.Role == UserRole.FrontBarBartender);
        var ginTonicRecipe = await context.DrinkRecipes.Include(r => r.Ingredients).FirstAsync(r => r.Code == "RCP-GIN-TON");
        var tanquerayBefore = await context.BarProducts.FirstAsync(p => p.Code == "BEV-GIN-001");
        int openMlBefore = tanquerayBefore.FrontBarOpenMl;

        var dispenseHandler = new DispenseRecipeOrderCommandHandler(context, auditService);
        var dispenseResult = await dispenseHandler.Handle(new DispenseRecipeOrderCommand(ginTonicRecipe.Id, 2, bartender.Id), CancellationToken.None);

        Assert.True(dispenseResult.IsSuccess);
        Assert.Equal(openMlBefore - 120, tanquerayBefore.FrontBarOpenMl);

        var blindAuditHandler = new SubmitBlindShiftAuditCommandHandler(context, auditService);
        var variance = await blindAuditHandler.Handle(
            new SubmitBlindShiftAuditCommand(tanquerayBefore.Id, tanquerayBefore.FrontBarUnits - 2, bartender.Id),
            CancellationToken.None);

        Assert.Equal(-2, variance.VarianceUnits);
        Assert.True(variance.VarianceValueTzs < 0);
    }

    [Fact]
    public void FluentValidators_Catch_Invalid_Inputs()
    {
        var loginValidator = new LoginCommandValidator();
        Assert.False(loginValidator.Validate(new LoginCommand("not-an-email", "")).IsValid);

        var invoiceValidator = new CreateInvoiceCommandValidator();
        var invalidInvoice = new CreateInvoiceCommand(
            Guid.Empty, Guid.NewGuid(), null, null, null, null, "TZ", 0m, null, DocumentType.TaxInvoice, new(), null);
        Assert.False(invoiceValidator.Validate(invalidInvoice).IsValid);
    }

    [Fact]
    public async Task SelfRegistration_Without_Role_Company_Or_Pin_Allows_FirstTime_Pin_Setup_After_Activation()
    {
        using var context = CreateInMemoryDbContext();
        var passwordHasher = new Pbkdf2PasswordHasher();
        var pinHasher = new Argon2PinHasher();
        var auditService = CreateAuditService(context);

        var bu = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-EVENTS",
            Name = "Magique Events Ltd",
            BusinessType = "Events",
            OfficeLocation = "Mikocheni"
        };
        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Admin Director",
            Email = "admin@gmail.com",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active
        };
        var (adminPinHash, adminPinSalt) = pinHasher.HashPin("7492");
        admin.PinHash = adminPinHash;
        admin.PinSalt = adminPinSalt;
        await context.BusinessUnits.AddAsync(bu);
        await context.Users.AddAsync(admin);
        await context.SaveChangesAsync();

        // 1. Staff registers using personal Gmail — NO department, NO company, NO PIN
        var regHandler = new RegisterStaffCommandHandler(context, passwordHasher, pinHasher, auditService);
        var registered = await regHandler.Handle(new RegisterStaffCommand(
            FullName: "Juma Ally",
            Email: "juma.ally@gmail.com",
            PhoneNumber: "+255712345678",
            DesiredDepartment: null,
            DesiredBusinessUnitId: null,
            Password: "StrongPassword@2026!",
            Pin: null
        ), CancellationToken.None);

        Assert.Equal(AccountStatus.PendingActivation, registered.AccountStatus);
        Assert.False(registered.HasPin);
        Assert.True(registered.PinResetDue);
        Assert.Null(registered.BusinessUnitId);
        Assert.Equal("Unassigned", registered.Department);

        // 2. Admin activates and assigns Role + Company + Department
        var activateHandler = new ActivateStaffCommandHandler(context, auditService, pinHasher);
        var activated = await activateHandler.Handle(new ActivateStaffCommand(
            registered.Id, admin.Id, "EMP-042", UserRole.AssetStoreKeeper, "Warehouse", bu.Id, UserScope.BusinessUnit, "Mikocheni", "7492"
        ), CancellationToken.None);
        Assert.Equal(AccountStatus.Active, activated.AccountStatus);
        Assert.Equal(bu.Id, activated.BusinessUnitId);

        // 3. After successful login, user sets their 4-digit PIN for the first time (no OldPin required)
        var changePinHandler = new ChangePinCommandHandler(context, pinHasher, auditService);
        await Assert.ThrowsAsync<ArgumentException>(() =>
            changePinHandler.Handle(new ChangePinCommand(registered.Id, null, "1234"), CancellationToken.None));

        var initialSetupOk = await changePinHandler.Handle(
            new ChangePinCommand(registered.Id, null, "6284"), CancellationToken.None);
        Assert.True(initialSetupOk);

        // 4. Subsequent PIN change without OldPin must now be rejected
        var withoutOldPinAfterSetup = await changePinHandler.Handle(
            new ChangePinCommand(registered.Id, null, "9371"), CancellationToken.None);
        Assert.False(withoutOldPinAfterSetup);

        // 5. VerifyPin succeeds with the newly configured PIN
        var verifyHandler = new VerifyPinCommandHandler(context, pinHasher, auditService);
        var verifyRes = await verifyHandler.Handle(new VerifyPinCommand(registered.Id, "6284"), CancellationToken.None);
        Assert.True(verifyRes.IsSuccess);
    }
}
