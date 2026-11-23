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

    // Universal Asset Extensions (Depreciation & CMMS)
    DbSet<AssetDepreciationLedger> AssetDepreciationLedgers { get; }
    DbSet<PreventiveMaintenanceSchedule> PreventiveMaintenanceSchedules { get; }

    // Invoice Management
    DbSet<ClientProfile> ClientProfiles { get; }
    DbSet<Invoice> Invoices { get; }
    DbSet<InvoiceLineItem> InvoiceLineItems { get; }
    DbSet<PaymentRecord> PaymentRecords { get; }
    DbSet<InvoiceSequence> InvoiceSequences { get; }

    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);
}
