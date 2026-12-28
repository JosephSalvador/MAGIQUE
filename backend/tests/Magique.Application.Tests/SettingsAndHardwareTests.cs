using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Invoices.Commands;
using Magique.Application.Features.Settings;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Services;
using Magique.Infrastructure.Security;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace Magique.Application.Tests;

public class SettingsAndHardwareTests
{
    private sealed class StubJwtGenerator : IJwtTokenGenerator
    {
        public string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules) => $"token-{user.Id}";
    }

    private sealed class StubInvoiceSeq : IInvoiceSequenceGenerator
    {
        private int _c;
        public Task<string> GenerateNextSequenceAsync(Guid businessUnitId, string buCodePrefix, DocumentType docType, CancellationToken cancellationToken = default)
            => Task.FromResult($"INV-{buCodePrefix}-{++_c:D4}");
    }

    private static MagiqueDbContext CreateDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase($"SettingsHwTest_{Guid.NewGuid()}")
            .Options;
        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAuditService(MagiqueDbContext db) =>
        new(db, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    private static EmployeeUser CreateUserWithPinAndPassword(
        string code,
        string email,
        UserRole role,
        UserScope scope,
        Guid? buId,
        string plainPassword,
        string plainPin)
    {
        var pwHasher = new Pbkdf2PasswordHasher();
        var (pwHash, pwSalt) = pwHasher.HashPassword(plainPassword);
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin(plainPin);

        return new EmployeeUser
        {
            EmployeeCode = code,
            FullName = $"User {code}",
            Initials = code.Length >= 2 ? code[..2] : "US",
            Email = email,
            Role = role,
            Scope = scope,
            BusinessUnitId = buId,
            AccountStatus = AccountStatus.Active,
            PasswordHash = pwHash,
            PasswordSalt = pwSalt,
            PinHash = pinHash,
            PinSalt = pinSalt
        };
    }

    [Fact]
    public async Task GetEnterpriseSettings_ScopesVisibleSectionsByRolePermissions()
    {
        using var db = CreateDbContext();
        var bu = new BusinessUnit { Code = "MQ-BAR", Name = "Magique Lounge", BusinessType = "Hospitality", OfficeLocation = "DSM" };
        var waiter = CreateUserWithPinAndPassword("EMP-101", "waiter@mg.tz", UserRole.WaiterFloorStaff, UserScope.BusinessUnit, bu.Id, "Pass123!", "1111");
        var accountant = CreateUserWithPinAndPassword("EMP-102", "acc@mg.tz", UserRole.AccountantBilling, UserScope.BusinessUnit, bu.Id, "Pass123!", "2222");
        var md = CreateUserWithPinAndPassword("EMP-001", "md@mg.tz", UserRole.ManagingDirector, UserScope.Global, null, "Pass123!", "1234");

        db.BusinessUnits.Add(bu);
        db.Users.AddRange(waiter, accountant, md);
        await db.SaveChangesAsync();

        var handler = new GetEnterpriseSettingsQueryHandler(db);

        // Waiter: NO policies, NO finance, NO notifications, NO hardware registry manage
        var waiterSettings = await handler.Handle(new GetEnterpriseSettingsQuery(waiter.Id), CancellationToken.None);
        Assert.NotNull(waiterSettings.Organization);
        Assert.Null(waiterSettings.Policies);
        Assert.Null(waiterSettings.Finance);
        Assert.Null(waiterSettings.Notifications);
        Assert.False(waiterSettings.Capabilities.CanManageOrganization);
        Assert.False(waiterSettings.Capabilities.CanManageHardwareRegistry);

        // Accountant: YES finance, NO security policies, YES local hardware bind
        var accSettings = await handler.Handle(new GetEnterpriseSettingsQuery(accountant.Id), CancellationToken.None);
        Assert.NotNull(accSettings.Finance);
        Assert.Null(accSettings.Policies);
        Assert.Null(accSettings.Notifications);
        Assert.True(accSettings.Capabilities.CanManageFinance);
        Assert.True(accSettings.Capabilities.CanBindLocalHardware);
        Assert.False(accSettings.Capabilities.CanManageSecurityPolicies);

        // Managing Director (Owner Watcher): read-only governance view
        var mdSettings = await handler.Handle(new GetEnterpriseSettingsQuery(md.Id), CancellationToken.None);
        Assert.NotNull(mdSettings.Organization);
        Assert.False(mdSettings.Capabilities.CanManageOrganization);
        Assert.False(mdSettings.Capabilities.CanManageSecurityPolicies);
        Assert.False(mdSettings.Capabilities.CanManageFinance);
        Assert.False(mdSettings.Capabilities.CanManageNotifications);
        Assert.False(mdSettings.Capabilities.CanManageHardwareRegistry);
    }

    [Fact]
    public async Task UpdatePolicyAndFinanceSettings_RequiresValidStepUpPin_AndPersistsWithAudit()
    {
        using var db = CreateDbContext();
        var audit = CreateAuditService(db);
        var pinHasher = new Argon2PinHasher();
        var admin = CreateUserWithPinAndPassword("EMP-001", "admin@mg.tz", UserRole.SystemAdministrator, UserScope.Global, null, "Pass123!", "7788");
        var acc = CreateUserWithPinAndPassword("EMP-002", "acc@mg.tz", UserRole.AccountantBilling, UserScope.Global, null, "Pass123!", "6655");
        db.Users.AddRange(admin, acc);
        await db.SaveChangesAsync();

        var policyHandler = new UpdatePolicySettingsCommandHandler(db, pinHasher, audit);

        // 1. Bad PIN rejected + audit violation logged
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => policyHandler.Handle(
            new UpdatePolicySettingsCommand(admin.Id, "0000", true, true, 4, 2, true, true, false),
            CancellationToken.None));

        Assert.True(await db.SecurityAuditLogs.AnyAsync(a => a.Action == "SETTINGS_POLICIES_UPDATE_PIN_FAILED"));

        // 2. Valid PIN succeeds & persists settings
        var updatedPolicies = await policyHandler.Handle(
            new UpdatePolicySettingsCommand(admin.Id, "7788", false, true, 4, 2, false, true, false),
            CancellationToken.None);

        Assert.False(updatedPolicies.RequireDualPinCheckout);
        Assert.Equal(4, updatedPolicies.MaxLoginAttempts);
        Assert.Equal(2, updatedPolicies.MaxPinAttempts);
        Assert.False(updatedPolicies.EnforceCreditLimitHold);
        Assert.True(await db.SecurityAuditLogs.AnyAsync(a => a.Action == "SETTINGS_POLICIES_UPDATED"));

        // 3. Finance update requires valid PIN and persists VAT / payment terms
        var financeHandler = new UpdateFinanceSettingsCommandHandler(db, pinHasher, audit);
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => financeHandler.Handle(
            new UpdateFinanceSettingsCommand(acc.Id, "9999", 16m, 30, "USD", true, "Footer"),
            CancellationToken.None));

        var updatedFinance = await financeHandler.Handle(
            new UpdateFinanceSettingsCommand(acc.Id, "6655", 16m, 30, "USD", true, "Net 30 Terms"),
            CancellationToken.None);

        Assert.Equal(16m, updatedFinance.DefaultVatPercent);
        Assert.Equal(30, updatedFinance.DefaultPaymentTermsDays);
        Assert.Equal("USD", updatedFinance.BaseCurrency);
        Assert.True(updatedFinance.TraEfdEnabled);
        Assert.True(await db.SecurityAuditLogs.AnyAsync(a => a.Action == "SETTINGS_FINANCE_UPDATED"));
    }

    [Fact]
    public async Task UpsertHardwareDevice_AutoMintsDeviceCode_AndBlocksCrossCompanyEdits()
    {
        using var db = CreateDbContext();
        var audit = CreateAuditService(db);
        var buA = new BusinessUnit { Code = "MQ-EVENTS", Name = "Magique Events", BusinessType = "Events", OfficeLocation = "Mikocheni" };
        var buB = new BusinessUnit { Code = "MQ-LOUNGE", Name = "Magique Lounge", BusinessType = "Hospitality", OfficeLocation = "Oysterbay" };
        var buAManager = CreateUserWithPinAndPassword("EMP-200", "mgrA@mg.tz", UserRole.BarOperationsManager, UserScope.BusinessUnit, buA.Id, "Pass123!", "1234");
        db.BusinessUnits.AddRange(buA, buB);
        db.Users.Add(buAManager);
        await db.SaveChangesAsync();

        var upsertHandler = new UpsertHardwareDeviceCommandHandler(db, audit);

        // Allowed for own company -> auto-mints DEV-1001
        var created = await upsertHandler.Handle(new UpsertHardwareDeviceCommand(
            Id: null,
            ActorUserId: buAManager.Id,
            BusinessUnitId: buA.Id,
            LocationId: null,
            Name: "Counter Receipt Printer",
            DeviceType: HardwareDeviceType.ReceiptPrinter,
            ConnectionType: HardwareConnectionType.WindowsSpooler,
            ConnectionTarget: "POS-58",
            Port: null,
            PaperWidthMm: 58,
            LabelHeightMm: null,
            Protocol: HardwareProtocol.EscPos,
            AutoCut: true,
            OpenCashDrawerOnCash: true,
            IsDefaultForLocation: true,
            IsActive: true,
            Notes: "Front counter"
        ), CancellationToken.None);

        Assert.Equal("DEV-1001", created.DeviceCode);
        Assert.Equal(buA.Id, created.BusinessUnitId);

        // Cross-company registration blocked + CROSS_BUSINESS_BLOCKED audit logged
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => upsertHandler.Handle(new UpsertHardwareDeviceCommand(
            Id: null,
            ActorUserId: buAManager.Id,
            BusinessUnitId: buB.Id,
            LocationId: null,
            Name: "Rogue Lounge Printer",
            DeviceType: HardwareDeviceType.ReceiptPrinter,
            ConnectionType: HardwareConnectionType.NetworkTcp,
            ConnectionTarget: "192.168.1.99",
            Port: 9100,
            PaperWidthMm: 80,
            LabelHeightMm: null,
            Protocol: HardwareProtocol.EscPos,
            AutoCut: true,
            OpenCashDrawerOnCash: false,
            IsDefaultForLocation: false,
            IsActive: true,
            Notes: null
        ), CancellationToken.None));

        Assert.True(await db.SecurityAuditLogs.AnyAsync(a => a.Action == "CROSS_BUSINESS_BLOCKED"));
    }

    [Fact]
    public async Task LiveSystemSettings_EnforcesCustomLoginLockout_AndCreditHoldToggle()
    {
        using var db = CreateDbContext();
        var audit = CreateAuditService(db);
        var settingsProvider = new SystemSettingsProvider(db);
        var pwHasher = new Pbkdf2PasswordHasher();

        var bu = new BusinessUnit { Code = "MQ-EVENTS", Name = "Magique Events", BusinessType = "Events", OfficeLocation = "Mikocheni" };
        var user = CreateUserWithPinAndPassword("EMP-300", "staff@mg.tz", UserRole.AccountantBilling, UserScope.BusinessUnit, bu.Id, "CorrectPass1!", "1234");
        var client = new ClientProfile { BusinessUnitId = bu.Id, Name = "Credit Test Ltd", MaxCreditLimit = 100000m };

        // Configure custom max_login_attempts = 3 and enforce_credit_limit_hold = false
        db.SystemSettings.AddRange(
            new SystemSetting { Category = "Security", Key = "security.max_login_attempts", Value = "3", DataType = "Int" },
            new SystemSetting { Category = "Operations", Key = "operations.enforce_credit_limit_hold", Value = "false", DataType = "Bool" },
            new SystemSetting { Category = "Finance", Key = "finance.default_payment_terms_days", Value = "30", DataType = "Int" }
        );
        db.BusinessUnits.Add(bu);
        db.Users.Add(user);
        db.ClientProfiles.Add(client);
        await db.SaveChangesAsync();

        // 1. LoginCommand locks on 3rd failed attempt (instead of hardcoded 5)
        var loginHandler = new LoginCommandHandler(db, pwHasher, new StubJwtGenerator(), audit, settingsProvider);
        for (int i = 0; i < 3; i++)
        {
            await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
                loginHandler.Handle(new LoginCommand("staff@mg.tz", "WrongPassword"), CancellationToken.None));
        }
        var reloadedUser = await db.Users.FirstAsync(u => u.Id == user.Id);
        Assert.True(reloadedUser.IsLocked);
        Assert.Equal(3, reloadedUser.FailedLoginAttempts);

        // 2. CreateInvoiceCommand respects enforce_credit_limit_hold = false and payment_terms_days = 30
        var invoiceHandler = new CreateInvoiceCommandHandler(db, new StubInvoiceSeq(), audit, settingsProvider);
        var invId = await invoiceHandler.Handle(new CreateInvoiceCommand(
            BusinessUnitId: bu.Id,
            ActorUserId: user.Id,
            ClientProfileId: client.Id,
            WalkInClientName: null,
            WalkInClientTin: null,
            WalkInClientAddress: null,
            CurrencyCode: "TZS",
            ExchangeRate: 1m,
            ClientPoNumber: null,
            DocumentType: DocumentType.TaxInvoice,
            Items: new List<CreateInvoiceLineItemCommand> { new("Stage Rigging", 1, 500000m, true, 0m) },
            Notes: "Exceeds 100k limit, allowed because credit hold policy is OFF"
        ), CancellationToken.None);

        var savedInvoice = await db.Invoices.FirstAsync(i => i.Id == invId);
        Assert.InRange((savedInvoice.DueDate - savedInvoice.IssueDate).TotalDays, 29.5, 30.5);
    }
}
