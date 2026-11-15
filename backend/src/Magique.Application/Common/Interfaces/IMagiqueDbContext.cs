using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Common.Interfaces;

public interface IMagiqueDbContext
{
    DbSet<BusinessUnit> BusinessUnits { get; }
    DbSet<EmployeeUser> Users { get; }
    DbSet<AssetItem> Assets { get; }
    DbSet<AssetRequest> AssetRequests { get; }
    DbSet<AssetCheckoutLog> AssetCheckoutLogs { get; }
    DbSet<SecurityAuditLog> SecurityAuditLogs { get; }
    DbSet<RefreshToken> RefreshTokens { get; }

    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);
}
