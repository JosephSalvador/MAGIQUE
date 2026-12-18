using Magique.Api.Controllers;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Magique.Application.Tests;

public class LoungeCatalogTests
{
    [Fact]
    public async Task RepeatImportPreservesBalancesAndRoutesDifferentSizes()
    {
        await using var db = new MagiqueDbContext(new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);
        var lounge = new BusinessUnit { Code = "MQ-LOUNGE", IsActive = true };
        db.BusinessUnits.Add(lounge);
        foreach (var type in new[] { BarStationType.LocalBeerAndSoda, BarStationType.Spirits, BarStationType.Cocktail })
            db.BarStations.Add(new BarStation { BusinessUnitId = lounge.Id, StationType = type, Code = type.ToString() });
        db.BarProducts.Add(new BarProduct { BusinessUnitId = lounge.Id, Name = "Jameson Irish Whiskey 750ml",
            Code = "EXISTING", MainStoreUnits = 17, PriceTzs = 12345 });
        await db.SaveChangesAsync();
        var groups = MagicalItem.Rows.GroupBy(i => BarController.CatalogKey(i.Name)).ToList();
        Assert.Equal(338, MagicalItem.Rows.Length);
        // Catalog keys deliberately preserve spelling variants as separate SKUs.
        Assert.Equal(338, groups.Count);
        var prices = groups.Where(g => g.First().Price > 0 && g.Select(i => i.Price).Distinct().Count() == 1)
            .SelectMany(g => g).ToDictionary(i => i.Number, i => i.Price);
        await BarController.ImportLoungeAsync(db, lounge.Id, null, default);
        Assert.Single(db.BarProducts);
        for (var i = 0; i < 2; i++)
            await BarController.ImportLoungeAsync(db, lounge.Id, prices, default);
        Assert.Equal(336, db.BarProducts.Count());
        Assert.Equal(17, db.BarProducts.Sum(p => p.MainStoreUnits));
        Assert.Equal(12345, db.BarProducts.Single(p => p.Code == "EXISTING").PriceTzs);
        Assert.Contains(db.BarProducts, p => p.Name == "SMIRNOFF VODKA 200MLS");
        Assert.Equal(3, db.BarProducts.Count(p => p.Name.StartsWith("JAMESON ") && p.Name.Contains("MLS")));
        Assert.All(db.StationStockBalances, b => Assert.Equal(0, b.SealedUnits));
        foreach (var (name,type) in new[] { ("HEINEKEN",BarStationType.LocalBeerAndSoda),
            ("JAMESON 350MLS",BarStationType.Spirits), ("MOJITOS",BarStationType.Cocktail) })
            Assert.Equal(db.BarStations.Single(s => s.StationType == type).Id,
                db.BarProducts.Single(p => p.Name == name).DefaultStationId);
    }
}
