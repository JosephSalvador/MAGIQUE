using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence;

public class MagiqueDbContext : DbContext, IMagiqueDbContext
{
    public MagiqueDbContext(DbContextOptions<MagiqueDbContext> options) : base(options)
    {
    }

    public DbSet<BusinessUnit> BusinessUnits => Set<BusinessUnit>();
    public DbSet<EmployeeUser> Users => Set<EmployeeUser>();
    public DbSet<AssetItem> Assets => Set<AssetItem>();
    public DbSet<AssetRequest> AssetRequests => Set<AssetRequest>();
    public DbSet<AssetCheckoutLog> AssetCheckoutLogs => Set<AssetCheckoutLog>();
    public DbSet<SecurityAuditLog> SecurityAuditLogs => Set<SecurityAuditLog>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(MagiqueDbContext).Assembly);
    }
}
