using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class ChartOfAccountConfiguration : IEntityTypeConfiguration<ChartOfAccount>
{
    public void Configure(EntityTypeBuilder<ChartOfAccount> builder)
    {
        builder.ToTable("chart_of_accounts", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.AccountCode).IsRequired().HasMaxLength(30);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(160);
        builder.Property(x => x.PlainLabel).HasMaxLength(160);
        builder.HasIndex(x => new { x.BusinessUnitId, x.AccountCode }).IsUnique();
    }
}

public class FiscalPeriodConfiguration : IEntityTypeConfiguration<FiscalPeriod>
{
    public void Configure(EntityTypeBuilder<FiscalPeriod> builder)
    {
        builder.ToTable("fiscal_periods", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(32);
        builder.HasIndex(x => new { x.BusinessUnitId, x.Year, x.Month }).IsUnique();
    }
}

public class TaxCodeConfiguration : IEntityTypeConfiguration<TaxCode>
{
    public void Configure(EntityTypeBuilder<TaxCode> builder)
    {
        builder.ToTable("tax_codes", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Code).IsRequired().HasMaxLength(32);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(120);
        builder.Property(x => x.RatePercent).HasPrecision(9, 4);
        builder.HasIndex(x => new { x.BusinessUnitId, x.Code }).IsUnique();
    }
}

public class FinancialAccountConfiguration : IEntityTypeConfiguration<FinancialAccount>
{
    public void Configure(EntityTypeBuilder<FinancialAccount> builder)
    {
        builder.ToTable("financial_accounts", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(160);
        builder.Property(x => x.AccountNumber).HasMaxLength(80);
        builder.Property(x => x.BankOrProvider).HasMaxLength(120);
        builder.Property(x => x.CurrencyCode).IsRequired().HasMaxLength(10);
        builder.Property(x => x.CurrentBalanceTzs).HasPrecision(18, 2);
        builder.HasIndex(x => new { x.BusinessUnitId, x.Name }).IsUnique();
    }
}

public class JournalEntryConfiguration : IEntityTypeConfiguration<JournalEntry>
{
    public void Configure(EntityTypeBuilder<JournalEntry> builder)
    {
        builder.ToTable("journal_entries", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.EntryNumber).IsRequired().HasMaxLength(60);
        builder.Property(x => x.SourceType).IsRequired().HasMaxLength(60);
        builder.Property(x => x.ReferenceNumber).HasMaxLength(80);
        builder.Property(x => x.Description).IsRequired().HasMaxLength(400);
        builder.Property(x => x.CurrencyCode).IsRequired().HasMaxLength(10);
        builder.Property(x => x.ExchangeRate).HasPrecision(18, 6);
        builder.HasIndex(x => x.EntryNumber).IsUnique();
        builder.HasIndex(x => new { x.BusinessUnitId, x.EntryDate });
        builder.HasIndex(x => new { x.SourceType, x.SourceEntityId });
        builder.HasMany(x => x.Lines)
            .WithOne(l => l.JournalEntry)
            .HasForeignKey(l => l.JournalEntryId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class JournalLineConfiguration : IEntityTypeConfiguration<JournalLine>
{
    public void Configure(EntityTypeBuilder<JournalLine> builder)
    {
        builder.ToTable("journal_lines", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Description).HasMaxLength(300);
        builder.Property(x => x.CostCenter).HasMaxLength(80);
        builder.Property(x => x.DebitTzs).HasPrecision(18, 2);
        builder.Property(x => x.CreditTzs).HasPrecision(18, 2);
        builder.HasOne(x => x.ChartOfAccount)
            .WithMany()
            .HasForeignKey(x => x.ChartOfAccountId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}

public class FinanceRequestConfiguration : IEntityTypeConfiguration<FinanceRequest>
{
    public void Configure(EntityTypeBuilder<FinanceRequest> builder)
    {
        builder.ToTable("finance_requests", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.RequestNumber).IsRequired().HasMaxLength(60);
        builder.Property(x => x.DepartmentName).IsRequired().HasMaxLength(120);
        builder.Property(x => x.RequesterName).IsRequired().HasMaxLength(160);
        builder.Property(x => x.Title).IsRequired().HasMaxLength(200);
        builder.Property(x => x.PlainCategory).IsRequired().HasMaxLength(120);
        builder.Property(x => x.Description).HasMaxLength(1000);
        builder.Property(x => x.PayeeName).HasMaxLength(180);
        builder.Property(x => x.CurrencyCode).IsRequired().HasMaxLength(10);
        builder.Property(x => x.AttachmentUrl).HasMaxLength(500);
        builder.Property(x => x.PaymentMethod).HasMaxLength(60);
        builder.Property(x => x.PaymentReference).HasMaxLength(120);
        builder.Property(x => x.RejectionReason).HasMaxLength(500);
        builder.Property(x => x.AmountTzs).HasPrecision(18, 2);
        builder.Property(x => x.RetiredAmountTzs).HasPrecision(18, 2);
        builder.Property(x => x.ReturnedCashTzs).HasPrecision(18, 2);
        builder.HasIndex(x => x.RequestNumber).IsUnique();
        builder.HasIndex(x => new { x.BusinessUnitId, x.Status, x.CreatedAt });
        builder.HasIndex(x => new { x.RequesterUserId, x.Status });
        builder.HasMany(x => x.RetirementLines)
            .WithOne(r => r.FinanceRequest)
            .HasForeignKey(r => r.FinanceRequestId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class ImprestRetirementLineConfiguration : IEntityTypeConfiguration<ImprestRetirementLine>
{
    public void Configure(EntityTypeBuilder<ImprestRetirementLine> builder)
    {
        builder.ToTable("imprest_retirement_lines", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Description).IsRequired().HasMaxLength(300);
        builder.Property(x => x.ReceiptNumber).HasMaxLength(80);
        builder.Property(x => x.AttachmentUrl).HasMaxLength(500);
        builder.Property(x => x.AmountTzs).HasPrecision(18, 2);
    }
}
