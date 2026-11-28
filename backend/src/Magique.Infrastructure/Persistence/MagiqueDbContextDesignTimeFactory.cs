using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace Magique.Infrastructure.Persistence;

public class MagiqueDbContextDesignTimeFactory : IDesignTimeDbContextFactory<MagiqueDbContext>
{
    public MagiqueDbContext CreateDbContext(string[] args)
    {
        AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

        var optionsBuilder = new DbContextOptionsBuilder<MagiqueDbContext>();
        optionsBuilder.UseNpgsql(
            "Host=localhost;Port=5432;Database=magique_business_os;Username=postgres;Password=postgres",
            b => b.MigrationsAssembly(typeof(MagiqueDbContext).Assembly.FullName));
        return new MagiqueDbContext(optionsBuilder.Options);
    }
}
