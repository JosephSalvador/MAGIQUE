using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Bar;
using Magique.Application.Features.Notifications;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Notifications;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class NotificationSystemTests
{
    [Fact]
    public async Task GlobalAnnouncement_ReachesActiveAccountsAcrossRolesAndUnits()
    {
        using var context = CreateInMemoryDbContext();
        var (service, broadcaster, _) = CreateNotificationStack(context);
        var active = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "A", Email = "a@example.com",
            FullName = "Active", Role = UserRole.ManagingDirector, Scope = UserScope.Global, AccountStatus = AccountStatus.Active };
        var staff = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "B", Email = "b@example.com",
            FullName = "Staff", Role = UserRole.WaiterFloorStaff, Scope = UserScope.BusinessUnit, AccountStatus = AccountStatus.Active };
        var locked = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "C", Email = "c@example.com",
            FullName = "Locked", Role = UserRole.WaiterFloorStaff, AccountStatus = AccountStatus.Active, IsLocked = true };
        context.Users.AddRange(active, staff, locked);
        await context.SaveChangesAsync();
        var (connection, reader) = broadcaster.Subscribe(staff.Id);
        var count = await service.NotifyRolesAsync(Enum.GetValues<UserRole>(), null, "SYSTEM_ANNOUNCEMENT",
            NotificationSeverity.Info, "Notice", "Maintenance tonight", AppModule.SystemHub);
        Assert.Equal(2, count);
        Assert.Equal(2, await context.Notifications.CountAsync());
        Assert.True(reader.TryRead(out var notification));
        Assert.Equal("SYSTEM_ANNOUNCEMENT", notification!.Type);
        broadcaster.Unsubscribe(staff.Id, connection);
    }

    private sealed class CapturingExternalDispatcher : IExternalNotificationDispatcher
    {
        public List<(NotificationDto Notification, string? Email, IReadOnlyList<string> Tokens)> Sent { get; } = new();

        public Task DispatchAsync(
            NotificationDto notification,
            string? recipientEmail,
            IReadOnlyList<string> deviceTokens,
            CancellationToken cancellationToken = default)
        {
            lock (Sent)
            {
                Sent.Add((notification, recipientEmail, deviceTokens));
            }
            return Task.CompletedTask;
        }
    }

    private static MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;
        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAuditService(MagiqueDbContext context) =>
        new(context, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    private static (NotificationService Service, NotificationBroadcaster Broadcaster, CapturingExternalDispatcher External)
        CreateNotificationStack(MagiqueDbContext context)
    {
        var broadcaster = new NotificationBroadcaster();
        var external = new CapturingExternalDispatcher();
        var service = new NotificationService(context, broadcaster, external, NullLogger<NotificationService>.Instance);
        return (service, broadcaster, external);
    }

    [Fact]
    public async Task RegisterStaff_PersistsNotification_AndStreamsLiveToAdminsOnly()
    {
        using var context = CreateInMemoryDbContext();
        var (notifService, broadcaster, _) = CreateNotificationStack(context);

        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Amara Mushi",
            Email = "amara@magicalnetwork.co.tz",
            Role = UserRole.ManagingDirector,
            Scope = UserScope.Global,
            AccountStatus = AccountStatus.Active
        };
        var waiter = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-010",
            FullName = "Amina Bakari",
            Email = "amina@magicalnetwork.co.tz",
            Role = UserRole.WaiterFloorStaff,
            Scope = UserScope.BusinessUnit,
            AccountStatus = AccountStatus.Active
        };
        await context.Users.AddRangeAsync(admin, waiter);
        await context.SaveChangesAsync();

        var (connId, reader) = broadcaster.Subscribe(admin.Id);

        var handler = new RegisterStaffCommandHandler(
            context,
            new Pbkdf2PasswordHasher(),
            new Argon2PinHasher(),
            CreateAuditService(context),
            notifService);

        var registered = await handler.Handle(new RegisterStaffCommand(
            FullName: "Joseph Salvador",
            Email: "josephsalvador662@gmail.com",
            PhoneNumber: "+255712345678",
            DesiredDepartment: null,
            DesiredBusinessUnitId: null,
            Password: "Password123!",
            Pin: null), CancellationToken.None);

        // Persisted in DB strictly for Admin, not Waiter
        var adminFeed = await new GetMyNotificationsQueryHandler(context)
            .Handle(new GetMyNotificationsQuery(admin.Id), CancellationToken.None);
        var waiterFeed = await new GetMyNotificationsQueryHandler(context)
            .Handle(new GetMyNotificationsQuery(waiter.Id), CancellationToken.None);

        Assert.Equal(1, adminFeed.UnreadCount);
        Assert.Single(adminFeed.Items);
        Assert.Equal("STAFF_REGISTERED", adminFeed.Items[0].Type);
        Assert.Equal("holding_queue", adminFeed.Items[0].TargetTab);
        Assert.Equal(registered.Id.ToString(), adminFeed.Items[0].EntityId);
        Assert.Empty(waiterFeed.Items);

        // Phase 2 Real-Time SSE stream immediately received the live event
        Assert.True(reader.TryRead(out var liveNotification));
        Assert.NotNull(liveNotification);
        Assert.Equal("STAFF_REGISTERED", liveNotification!.Type);

        broadcaster.Unsubscribe(admin.Id, connId);
    }

    [Fact]
    public async Task VerifyPin_ThirdFailure_CreatesCriticalLockoutNotification_AndEnforcesReadIsolation()
    {
        using var context = CreateInMemoryDbContext();
        var (notifService, _, _) = CreateNotificationStack(context);
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("4829");

        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Admin User",
            Email = "admin@magicalnetwork.co.tz",
            Role = UserRole.SystemAdministrator,
            Scope = UserScope.Global,
            AccountStatus = AccountStatus.Active
        };
        var staff = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-031",
            FullName = "Peter Msuya",
            Email = "peter@magicalnetwork.co.tz",
            Role = UserRole.FrontBarBartender,
            Scope = UserScope.BusinessUnit,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };
        await context.Users.AddRangeAsync(admin, staff);
        await context.SaveChangesAsync();

        var verifyHandler = new VerifyPinCommandHandler(context, pinHasher, CreateAuditService(context), notifService);
        await verifyHandler.Handle(new VerifyPinCommand(staff.Id, "9999"), CancellationToken.None);
        await verifyHandler.Handle(new VerifyPinCommand(staff.Id, "9999"), CancellationToken.None);
        var third = await verifyHandler.Handle(new VerifyPinCommand(staff.Id, "9999"), CancellationToken.None);

        Assert.True(third.IsLocked);

        var feed = await new GetMyNotificationsQueryHandler(context)
            .Handle(new GetMyNotificationsQuery(admin.Id), CancellationToken.None);
        Assert.Single(feed.Items);
        Assert.Equal("ACCOUNT_LOCKED", feed.Items[0].Type);
        Assert.Equal(NotificationSeverity.Critical, feed.Items[0].Severity);

        // Cross-user isolation: staff cannot mark admin's notification as read
        var markHandler = new MarkNotificationReadCommandHandler(context);
        var wrongUserMark = await markHandler.Handle(new MarkNotificationReadCommand(feed.Items[0].Id, staff.Id), CancellationToken.None);
        Assert.False(wrongUserMark);

        var rightUserMark = await markHandler.Handle(new MarkNotificationReadCommand(feed.Items[0].Id, admin.Id), CancellationToken.None);
        Assert.True(rightUserMark);

        var feedAfter = await new GetMyNotificationsQueryHandler(context)
            .Handle(new GetMyNotificationsQuery(admin.Id), CancellationToken.None);
        Assert.Equal(0, feedAfter.UnreadCount);
        Assert.True(feedAfter.Items[0].IsRead);
    }

    [Fact]
    public async Task DamagedCheckIn_NotifiesScopedBusinessUnitOnly_AndLowBarStockDeduplicatesDaily()
    {
        using var context = CreateInMemoryDbContext();
        var (notifService, _, _) = CreateNotificationStack(context);

        var buMedia = Guid.NewGuid();
        var buLounge = Guid.NewGuid();

        var mediaKeeper = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-004",
            FullName = "Media Keeper",
            Email = "keeper@media.co.tz",
            Role = UserRole.AssetStoreKeeper,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = buMedia,
            AccountStatus = AccountStatus.Active
        };
        var loungeKeeper = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-005",
            FullName = "Lounge Keeper",
            Email = "keeper@lounge.co.tz",
            Role = UserRole.AssetStoreKeeper,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = buLounge,
            AccountStatus = AccountStatus.Active
        };
        var barManager = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-006",
            FullName = "Rehema Salum",
            Email = "rehema@lounge.co.tz",
            Role = UserRole.BarOperationsManager,
            Scope = UserScope.BusinessUnit,
            BusinessUnitId = buLounge,
            AccountStatus = AccountStatus.Active
        };
        await context.Users.AddRangeAsync(mediaKeeper, loungeKeeper, barManager);

        var asset = new AssetItem
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = buMedia,
            BusinessUnitName = "Magique Media",
            Code = "AST-CAM-001",
            ShortTag = "MQ-0001",
            Name = "Sony A7 IV",
            Category = "Cameras",
            ValueTzs = 7_500_000m,
            TotalQuantity = 1,
            AvailableQuantity = 0,
            Status = AssetStatus.OnLocationGig
        };
        await context.Assets.AddAsync(asset);

        var vodka = new BarProduct
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = buLounge,
            BusinessUnitName = "Magique Lounge",
            Code = "BAR-VOD-01",
            Name = "Absolut Vodka 750ml",
            Category = "Spirits",
            UnitType = "Bottle",
            VolumeMl = 750,
            PriceTzs = 85_000m,
            MainStoreUnits = 10,
            FrontBarUnits = 3,
            MinReorderPoint = 5
        };
        var recipe = new DrinkRecipe
        {
            Id = Guid.NewGuid(),
            BusinessUnitId = buLounge,
            BusinessUnitName = "Magique Lounge",
            Code = "REC-01",
            Name = "Vodka Tonic",
            Category = "Cocktails",
            SellingPriceTzs = 18_000m,
            IsActive = true
        };
        var ingredient = new DrinkRecipeIngredient
        {
            DrinkRecipeId = recipe.Id,
            BarProductId = vodka.Id,
            PortionMl = 50,
            ServingsCount = 1
        };
        await context.BarProducts.AddAsync(vodka);
        await context.DrinkRecipes.AddAsync(recipe);
        await context.DrinkRecipeIngredients.AddAsync(ingredient);
        await context.SaveChangesAsync();

        // 1. Damaged check-in in Media BU -> Media Keeper notified, Lounge Keeper NOT notified
        var checkInHandler = new PragmaticCheckInCommandHandler(context, CreateAuditService(context), notifService);
        var checkInRes = await checkInHandler.Handle(new PragmaticCheckInCommand(
            AssetTagOrCode: "MQ-0001",
            StoreKeeperUserId: mediaKeeper.Id,
            IsDamaged: true,
            DamageNotes: "Cracked lens mount"), CancellationToken.None);

        Assert.True(checkInRes.IsSuccess);
        Assert.Equal(1, await context.Notifications.CountAsync(n => n.RecipientUserId == mediaKeeper.Id && n.Type == "ASSET_DAMAGED"));
        Assert.Equal(0, await context.Notifications.CountAsync(n => n.RecipientUserId == loungeKeeper.Id));

        // 2. Dispense twice on same day -> Low bar stock alert deduplicated to 1 notification
        var dispenseHandler = new DispenseRecipeOrderCommandHandler(context, CreateAuditService(context), notifService);
        await dispenseHandler.Handle(new DispenseRecipeOrderCommand(recipe.Id, 1, barManager.Id), CancellationToken.None);
        await dispenseHandler.Handle(new DispenseRecipeOrderCommand(recipe.Id, 1, barManager.Id), CancellationToken.None);

        var barAlerts = await context.Notifications
            .Where(n => n.RecipientUserId == barManager.Id && n.Type == "BAR_LOW_STOCK")
            .ToListAsync();
        Assert.Single(barAlerts);
    }

    [Fact]
    public async Task Phase3_DeviceTokenRegistration_AndSchedulerOverdueSweep_WorkEndToEnd()
    {
        var dbName = Guid.NewGuid().ToString();
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(dbName)
            .Options;

        var accountantId = Guid.NewGuid();
        using (var seedCtx = new MagiqueDbContext(options))
        {
            var accountant = new EmployeeUser
            {
                Id = accountantId,
                EmployeeCode = "EMP-009",
                FullName = "Neema Joseph",
                Email = "neema@magicalnetwork.co.tz",
                Role = UserRole.AccountantBilling,
                Scope = UserScope.Global,
                AccountStatus = AccountStatus.Active
            };
            await seedCtx.Users.AddAsync(accountant);

            var overdueInvoice = new Invoice
            {
                Id = Guid.NewGuid(),
                InvoiceNumber = "INV-2026-099",
                BusinessUnitId = Guid.NewGuid(),
                WalkInClientName = "Kibo Safaris Ltd",
                DocumentType = DocumentType.TaxInvoice,
                Status = InvoiceStatus.Sent,
                CurrencyCode = "TZS",
                IssueDate = DateTime.UtcNow.AddDays(-20),
                DueDate = DateTime.UtcNow.AddDays(-5),
                Items = new List<InvoiceLineItem>
                {
                    new() { Description = "LED Wall Rental", Quantity = 1, UnitPrice = 2_000_000m, ApplyVat = true }
                }
            };
            await seedCtx.Invoices.AddAsync(overdueInvoice);
            await seedCtx.SaveChangesAsync();

            // Register FCM device token
            var regHandler = new RegisterDeviceTokenCommandHandler(seedCtx);
            await regHandler.Handle(new RegisterDeviceTokenCommand(accountantId, "fcm-token-xyz-123", "android", "Pixel 9"), CancellationToken.None);
            Assert.Equal(1, await seedCtx.UserDeviceTokens.CountAsync(t => t.UserId == accountantId && t.IsActive));
        }

        // Run scheduled sweeper twice with proper per-scope DbContexts
        var services = new ServiceCollection();
        services.AddDbContext<MagiqueDbContext>(o => o.UseInMemoryDatabase(dbName));
        services.AddScoped<IMagiqueDbContext>(sp => sp.GetRequiredService<MagiqueDbContext>());
        services.AddSingleton<INotificationBroadcaster, NotificationBroadcaster>();
        services.AddSingleton<IExternalNotificationDispatcher>(new CapturingExternalDispatcher());
        services.AddScoped<INotificationService>(sp => new NotificationService(
            sp.GetRequiredService<IMagiqueDbContext>(),
            sp.GetRequiredService<INotificationBroadcaster>(),
            sp.GetRequiredService<IExternalNotificationDispatcher>(),
            NullLogger<NotificationService>.Instance));
        using var provider = services.BuildServiceProvider();

        var scheduler = new NotificationSchedulerService(
            provider.GetRequiredService<IServiceScopeFactory>(),
            NullLogger<NotificationSchedulerService>.Instance);

        await scheduler.RunSweepAsync(CancellationToken.None);
        await scheduler.RunSweepAsync(CancellationToken.None); // Second sweep same day must dedupe

        using var verifyCtx = new MagiqueDbContext(options);
        var overdueAlerts = await verifyCtx.Notifications
            .Where(n => n.RecipientUserId == accountantId && n.Type == "INVOICE_OVERDUE")
            .ToListAsync();
        Assert.Single(overdueAlerts);
        Assert.Contains("INV-2026-099", overdueAlerts[0].Title);

        // Unregister device token
        var unregHandler = new UnregisterDeviceTokenCommandHandler(verifyCtx);
        await unregHandler.Handle(new UnregisterDeviceTokenCommand(accountantId, "fcm-token-xyz-123"), CancellationToken.None);
        Assert.Equal(0, await verifyCtx.UserDeviceTokens.CountAsync(t => t.UserId == accountantId && t.IsActive));
    }
}
