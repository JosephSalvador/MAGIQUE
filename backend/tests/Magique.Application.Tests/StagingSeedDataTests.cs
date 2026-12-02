using Microsoft.EntityFrameworkCore;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Seed;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class StagingSeedDataTests
{
    private static MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task StagingSampleSeeder_Populates_SimpleTools_Clients_Invoices_And_Bar_Idempotently()
    {
        using var context = CreateInMemoryDbContext();
        var pwdHasher = new Pbkdf2PasswordHasher();
        var pinHasher = new Argon2PinHasher();

        await DatabaseSeeder.SeedInitialUsersAsync(context, pwdHasher, pinHasher, "Magique@2026!", "4829");
        await StagingSampleSeeder.SeedAsync(context, pwdHasher);
        // Second call must remain idempotent without duplicating records
        await StagingSampleSeeder.SeedAsync(context, pwdHasher);

        Assert.Contains(await context.Assets.Select(a => a.Name).ToListAsync(), n => n.Contains("Laptop"));
        Assert.Contains(await context.Assets.Select(a => a.Name).ToListAsync(), n => n.Contains("Drill"));
        Assert.Contains(await context.Assets.Select(a => a.Name).ToListAsync(), n => n.Contains("Ladder"));
        Assert.True(await context.Assets.CountAsync() >= 25);

        Assert.True(await context.ClientProfiles.CountAsync() >= 7);
        var vodacom = await context.ClientProfiles.FirstAsync(c => c.Name == "Vodacom Tanzania PLC");
        Assert.NotNull(vodacom.PortalUserId);
        var portalUser = await context.Users.FirstAsync(u => u.Id == vodacom.PortalUserId);
        Assert.Equal(UserType.ClientPortal, portalUser.UserType);

        Assert.Equal(8, await context.Invoices.CountAsync());
        Assert.True(await context.Invoices.SelectMany(i => i.Payments).CountAsync() >= 3);

        Assert.True(await context.BarProducts.CountAsync() >= 15);
        Assert.Equal(1, await context.BarShifts.CountAsync());
        Assert.Equal(3, await context.BarOrders.CountAsync());
        Assert.Equal(3, await context.BarStationTickets.CountAsync());
    }
}
