using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence.Seed;

public static class FinanceSeeder
{
    public static async Task SeedForAllBusinessUnitsAsync(MagiqueDbContext context, CancellationToken cancellationToken = default)
    {
        var businessUnits = await context.BusinessUnits.Where(b => b.IsActive).ToListAsync(cancellationToken);
        foreach (var bu in businessUnits)
        {
            await SeedBusinessUnitAsync(context, bu.Id, bu.Code, cancellationToken);
        }
    }

    public static async Task SeedBusinessUnitAsync(
        MagiqueDbContext context,
        Guid businessUnitId,
        string businessUnitCode,
        CancellationToken cancellationToken = default)
    {
        if (!await context.ChartOfAccounts.AnyAsync(c => c.BusinessUnitId == businessUnitId, cancellationToken))
        {
            var accounts = new List<ChartOfAccount>
            {
                Coa(businessUnitId, "1000", "Cash on Hand", "Cash Till / Vault", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1010", "Petty Cash", "Petty Cash", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1020", "Bank Account - Main", "Bank Transfer", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1030", "Mobile Money Clearing", "M-Pesa / Mobile Money", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1100", "Accounts Receivable", "Customer Receivables", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1150", "Staff Imprest & Advances", "Staff Cash Advances", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1200", "Withholding Tax Receivable", "WHT Certificates", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1300", "Inventory Asset", "Bar & Stock Inventory", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1400", "Fixed Assets - Cost", "Equipment & Property", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "1410", "Accumulated Depreciation", "Accumulated Depreciation", AccountCategory.Asset, NormalBalance.Credit, true),
                Coa(businessUnitId, "2000", "Accounts Payable", "Supplier Payables", AccountCategory.Liability, NormalBalance.Credit, true),
                Coa(businessUnitId, "2100", "VAT Output Payable", "VAT Collected", AccountCategory.Liability, NormalBalance.Credit, true),
                Coa(businessUnitId, "2110", "VAT Input Claimable", "VAT Paid on Purchases", AccountCategory.Asset, NormalBalance.Debit, true),
                Coa(businessUnitId, "2120", "Withholding Tax Payable", "WHT Payable to TRA", AccountCategory.Liability, NormalBalance.Credit, true),
                Coa(businessUnitId, "2200", "Customer Unapplied Credits", "Customer Deposits", AccountCategory.Liability, NormalBalance.Credit, true),
                Coa(businessUnitId, "2300", "Payroll & Statutory Payable", "Salaries, PAYE & NSSF Payable", AccountCategory.Liability, NormalBalance.Credit, true),
                Coa(businessUnitId, "3000", "Retained Earnings", "Owner Equity & Retained Earnings", AccountCategory.Equity, NormalBalance.Credit, true),
                Coa(businessUnitId, "4000", "General & Service Revenue", "Service & General Sales", AccountCategory.Revenue, NormalBalance.Credit, true),
                Coa(businessUnitId, "4100", "Bar & Hospitality Revenue", "Bar & Lounge Sales", AccountCategory.Revenue, NormalBalance.Credit, true),
                Coa(businessUnitId, "4200", "Equipment & Asset Rental Revenue", "Equipment Rental", AccountCategory.Revenue, NormalBalance.Credit, true),
                Coa(businessUnitId, "4300", "Damage & Repair Recovery", "Damage & Repair Recovery", AccountCategory.Revenue, NormalBalance.Credit, true),
                Coa(businessUnitId, "5000", "Cost of Goods Sold", "Stock & Bar COGS", AccountCategory.Expense, NormalBalance.Debit, true),
                Coa(businessUnitId, "6000", "Office & General Supplies", "Office & General Supplies", AccountCategory.Expense, NormalBalance.Debit, false),
                Coa(businessUnitId, "6100", "Fuel, Travel & Logistics", "Fuel & Transport", AccountCategory.Expense, NormalBalance.Debit, false),
                Coa(businessUnitId, "6200", "Repairs & Maintenance", "Repairs & Maintenance", AccountCategory.Expense, NormalBalance.Debit, false),
                Coa(businessUnitId, "6300", "Utilities, Rent & Internet", "Utilities & Rent", AccountCategory.Expense, NormalBalance.Debit, false),
                Coa(businessUnitId, "6400", "Staff Welfare & Salaries", "Staff Welfare & Payroll", AccountCategory.Expense, NormalBalance.Debit, false),
                Coa(businessUnitId, "6500", "Depreciation Expense", "Asset Depreciation", AccountCategory.Expense, NormalBalance.Debit, true)
            };

            await context.ChartOfAccounts.AddRangeAsync(accounts, cancellationToken);
            await context.SaveChangesAsync(cancellationToken);

            var cashCoa = accounts.First(a => a.AccountCode == "1000");
            var pettyCoa = accounts.First(a => a.AccountCode == "1010");
            var bankCoa = accounts.First(a => a.AccountCode == "1020");
            var momoCoa = accounts.First(a => a.AccountCode == "1030");
            var vatOutCoa = accounts.First(a => a.AccountCode == "2100");
            var vatInCoa = accounts.First(a => a.AccountCode == "2110");
            var whtCoa = accounts.First(a => a.AccountCode == "1200");

            if (!await context.TaxCodes.AnyAsync(t => t.BusinessUnitId == businessUnitId, cancellationToken))
            {
                await context.TaxCodes.AddRangeAsync(new List<TaxCode>
                {
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Code = "VAT18",
                        Name = "Standard VAT (18%)",
                        TaxType = TaxType.Vat,
                        RatePercent = 18m,
                        OutputAccountId = vatOutCoa.Id,
                        InputAccountId = vatInCoa.Id,
                        IsDefault = true
                    },
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Code = "EXEMPT",
                        Name = "VAT Exempt (0%)",
                        TaxType = TaxType.Exempt,
                        RatePercent = 0m,
                        IsDefault = false
                    },
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Code = "WHT5",
                        Name = "Withholding Tax (5%)",
                        TaxType = TaxType.WithholdingTax,
                        RatePercent = 5m,
                        InputAccountId = whtCoa.Id,
                        IsDefault = false
                    }
                }, cancellationToken);
            }

            if (!await context.FinancialAccounts.AnyAsync(f => f.BusinessUnitId == businessUnitId, cancellationToken))
            {
                await context.FinancialAccounts.AddRangeAsync(new List<FinancialAccount>
                {
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Name = $"{businessUnitCode} Cash Till",
                        AccountType = FinancialAccountType.CashTill,
                        ChartOfAccountId = cashCoa.Id
                    },
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Name = $"{businessUnitCode} Petty Cash",
                        AccountType = FinancialAccountType.PettyCash,
                        ChartOfAccountId = pettyCoa.Id
                    },
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Name = $"{businessUnitCode} CRDB Bank",
                        AccountType = FinancialAccountType.BankAccount,
                        BankOrProvider = "CRDB Bank",
                        ChartOfAccountId = bankCoa.Id
                    },
                    new()
                    {
                        BusinessUnitId = businessUnitId,
                        Name = $"{businessUnitCode} M-Pesa Lipa",
                        AccountType = FinancialAccountType.MobileMoney,
                        BankOrProvider = "Vodacom M-Pesa",
                        ChartOfAccountId = momoCoa.Id
                    }
                }, cancellationToken);
            }
        }

        var now = DateTime.UtcNow;
        if (!await context.FiscalPeriods.AnyAsync(p => p.BusinessUnitId == businessUnitId && p.Year == now.Year && p.Month == now.Month, cancellationToken))
        {
            var start = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc);
            var end = start.AddMonths(1).AddTicks(-1);
            await context.FiscalPeriods.AddAsync(new FiscalPeriod
            {
                BusinessUnitId = businessUnitId,
                Year = now.Year,
                Month = now.Month,
                Name = $"{now.Year:D4}-{now.Month:D2}",
                StartDate = start,
                EndDate = end,
                Status = FiscalPeriodStatus.Open
            }, cancellationToken);
        }

        await context.SaveChangesAsync(cancellationToken);
    }

    private static ChartOfAccount Coa(
        Guid buId,
        string code,
        string name,
        string plainLabel,
        AccountCategory category,
        NormalBalance normal,
        bool isSystem) => new()
        {
            BusinessUnitId = buId,
            AccountCode = code,
            Name = name,
            PlainLabel = plainLabel,
            Category = category,
            NormalBalance = normal,
            IsSystemAccount = isSystem,
            IsActive = true
        };
}
