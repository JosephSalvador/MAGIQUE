using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class CashTransferConfiguration : IEntityTypeConfiguration<CashTransfer>
{
    public void Configure(EntityTypeBuilder<CashTransfer> builder)
    {
        builder.ToTable("cash_transfers", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.TransferNumber).IsRequired().HasMaxLength(60);
        builder.Property(x => x.AmountTzs).HasPrecision(18, 2);
        builder.Property(x => x.ReferenceNote).HasMaxLength(300);
        builder.HasIndex(x => x.TransferNumber).IsUnique();
    }
}

public class BankReconciliationConfiguration : IEntityTypeConfiguration<BankReconciliation>
{
    public void Configure(EntityTypeBuilder<BankReconciliation> builder)
    {
        builder.ToTable("bank_reconciliations", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.StatementClosingBalanceTzs).HasPrecision(18, 2);
        builder.Property(x => x.BookBalanceTzs).HasPrecision(18, 2);
        builder.Property(x => x.VarianceTzs).HasPrecision(18, 2);
        builder.Property(x => x.Notes).HasMaxLength(500);
        builder.HasMany(x => x.Lines).WithOne(l => l.BankReconciliation).HasForeignKey(l => l.BankReconciliationId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class BankReconciliationLineConfiguration : IEntityTypeConfiguration<BankReconciliationLine>
{
    public void Configure(EntityTypeBuilder<BankReconciliationLine> builder)
    {
        builder.ToTable("bank_reconciliation_lines", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Description).IsRequired().HasMaxLength(300);
        builder.Property(x => x.Reference).HasMaxLength(120);
        builder.Property(x => x.AmountTzs).HasPrecision(18, 2);
        builder.Property(x => x.MatchedEntityType).HasMaxLength(60);
    }
}

public class PurchaseOrderConfiguration : IEntityTypeConfiguration<PurchaseOrder>
{
    public void Configure(EntityTypeBuilder<PurchaseOrder> builder)
    {
        builder.ToTable("purchase_orders", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.PoNumber).IsRequired().HasMaxLength(60);
        builder.Property(x => x.TotalTzs).HasPrecision(18, 2);
        builder.Property(x => x.Notes).HasMaxLength(500);
        builder.HasIndex(x => x.PoNumber).IsUnique();
        builder.HasMany(x => x.Lines).WithOne(l => l.PurchaseOrder).HasForeignKey(l => l.PurchaseOrderId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class PurchaseOrderLineConfiguration : IEntityTypeConfiguration<PurchaseOrderLine>
{
    public void Configure(EntityTypeBuilder<PurchaseOrderLine> builder)
    {
        builder.ToTable("purchase_order_lines", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Description).IsRequired().HasMaxLength(300);
        builder.Property(x => x.UnitCostTzs).HasPrecision(18, 2);
    }
}

public class VendorBillConfiguration : IEntityTypeConfiguration<VendorBill>
{
    public void Configure(EntityTypeBuilder<VendorBill> builder)
    {
        builder.ToTable("vendor_bills", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.BillNumber).IsRequired().HasMaxLength(60);
        builder.Property(x => x.SubtotalTzs).HasPrecision(18, 2);
        builder.Property(x => x.InputVatTzs).HasPrecision(18, 2);
        builder.Property(x => x.WhtTzs).HasPrecision(18, 2);
        builder.Property(x => x.GrandTotalTzs).HasPrecision(18, 2);
        builder.Property(x => x.AmountPaidTzs).HasPrecision(18, 2);
        builder.Property(x => x.Notes).HasMaxLength(500);
        builder.HasIndex(x => x.BillNumber).IsUnique();
        builder.HasMany(x => x.Lines).WithOne(l => l.VendorBill).HasForeignKey(l => l.VendorBillId).OnDelete(DeleteBehavior.Cascade);
        builder.HasMany(x => x.Payments).WithOne(p => p.VendorBill).HasForeignKey(p => p.VendorBillId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class VendorBillLineConfiguration : IEntityTypeConfiguration<VendorBillLine>
{
    public void Configure(EntityTypeBuilder<VendorBillLine> builder)
    {
        builder.ToTable("vendor_bill_lines", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Description).IsRequired().HasMaxLength(300);
        builder.Property(x => x.UnitCostTzs).HasPrecision(18, 2);
        builder.Property(x => x.WhtRatePercent).HasPrecision(9, 4);
    }
}

public class VendorPaymentConfiguration : IEntityTypeConfiguration<VendorPayment>
{
    public void Configure(EntityTypeBuilder<VendorPayment> builder)
    {
        builder.ToTable("vendor_payments", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.AmountTzs).HasPrecision(18, 2);
        builder.Property(x => x.PaymentMethod).IsRequired().HasMaxLength(60);
        builder.Property(x => x.Reference).HasMaxLength(120);
    }
}

public class EmployeeCompensationProfileConfiguration : IEntityTypeConfiguration<EmployeeCompensationProfile>
{
    public void Configure(EntityTypeBuilder<EmployeeCompensationProfile> builder)
    {
        builder.ToTable("employee_compensation_profiles", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.EmployeeName).IsRequired().HasMaxLength(160);
        builder.Property(x => x.BasicSalaryTzs).HasPrecision(18, 2);
        builder.Property(x => x.HousingAllowanceTzs).HasPrecision(18, 2);
        builder.Property(x => x.TransportAllowanceTzs).HasPrecision(18, 2);
        builder.Property(x => x.OtherAllowanceTzs).HasPrecision(18, 2);
        builder.Property(x => x.NssfEmployeePercent).HasPrecision(9, 4);
        builder.Property(x => x.NssfEmployerPercent).HasPrecision(9, 4);
        builder.Property(x => x.SdlPercent).HasPrecision(9, 4);
        builder.HasIndex(x => new { x.BusinessUnitId, x.EmployeeUserId }).IsUnique();
    }
}

public class PayrollRunConfiguration : IEntityTypeConfiguration<PayrollRun>
{
    public void Configure(EntityTypeBuilder<PayrollRun> builder)
    {
        builder.ToTable("payroll_runs", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.RunNumber).IsRequired().HasMaxLength(60);
        builder.Property(x => x.TotalGrossTzs).HasPrecision(18, 2);
        builder.Property(x => x.TotalPayeTzs).HasPrecision(18, 2);
        builder.Property(x => x.TotalNssfEmployeeTzs).HasPrecision(18, 2);
        builder.Property(x => x.TotalNssfEmployerTzs).HasPrecision(18, 2);
        builder.Property(x => x.TotalSdlTzs).HasPrecision(18, 2);
        builder.Property(x => x.TotalAdvanceDeductionsTzs).HasPrecision(18, 2);
        builder.Property(x => x.TotalNetPayTzs).HasPrecision(18, 2);
        builder.HasIndex(x => x.RunNumber).IsUnique();
        builder.HasIndex(x => new { x.BusinessUnitId, x.Year, x.Month }).IsUnique();
        builder.HasMany(x => x.Payslips).WithOne(p => p.PayrollRun).HasForeignKey(p => p.PayrollRunId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class PayrollPayslipConfiguration : IEntityTypeConfiguration<PayrollPayslip>
{
    public void Configure(EntityTypeBuilder<PayrollPayslip> builder)
    {
        builder.ToTable("payroll_payslips", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.EmployeeName).IsRequired().HasMaxLength(160);
        builder.Property(x => x.BasicSalaryTzs).HasPrecision(18, 2);
        builder.Property(x => x.AllowancesTzs).HasPrecision(18, 2);
        builder.Property(x => x.GrossPayTzs).HasPrecision(18, 2);
        builder.Property(x => x.NssfEmployeeTzs).HasPrecision(18, 2);
        builder.Property(x => x.TaxablePayTzs).HasPrecision(18, 2);
        builder.Property(x => x.PayeTzs).HasPrecision(18, 2);
        builder.Property(x => x.SalaryAdvanceDeductionTzs).HasPrecision(18, 2);
        builder.Property(x => x.NetPayTzs).HasPrecision(18, 2);
    }
}

public class BudgetConfiguration : IEntityTypeConfiguration<Budget>
{
    public void Configure(EntityTypeBuilder<Budget> builder)
    {
        builder.ToTable("budgets", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(160);
        builder.HasMany(x => x.Lines).WithOne(l => l.Budget).HasForeignKey(l => l.BudgetId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class BudgetLineConfiguration : IEntityTypeConfiguration<BudgetLine>
{
    public void Configure(EntityTypeBuilder<BudgetLine> builder)
    {
        builder.ToTable("budget_lines", DbSchemas.Finance);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.AnnualLimitTzs).HasPrecision(18, 2);
    }
}
