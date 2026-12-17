using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Services;

public class GeneralLedgerService : IGeneralLedgerService
{
    private readonly IMagiqueDbContext _context;

    public GeneralLedgerService(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<JournalEntry?> PostTaxInvoiceAsync(Invoice invoice, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (invoice.DocumentType != DocumentType.TaxInvoice || invoice.Status == InvoiceStatus.Draft)
            return null;

        var rate = invoice.ExchangeRate > 0 ? invoice.ExchangeRate : 1m;
        var grandTotalTzs = Math.Round(invoice.GrandTotal * rate, 2, MidpointRounding.AwayFromZero);
        if (grandTotalTzs <= 0) return null;

        await EnsureCoaForBusinessUnitAsync(invoice.BusinessUnitId, cancellationToken);
        var period = await EnsureOpenPeriodAsync(invoice.BusinessUnitId, invoice.IssueDate, cancellationToken);

        var arAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "1100", cancellationToken);
        var vatOutAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "2100", cancellationToken);
        var defaultRevAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "4000", cancellationToken);

        var lines = new List<JournalLine>
        {
            new()
            {
                ChartOfAccountId = arAccount.Id,
                Description = $"AR - {invoice.InvoiceNumber}",
                DebitTzs = grandTotalTzs,
                CreditTzs = 0m
            }
        };

        var subtotalTzs = Math.Round(invoice.TotalSubtotal * rate, 2, MidpointRounding.AwayFromZero);
        var vatTzs = grandTotalTzs - subtotalTzs;

        if (subtotalTzs > 0)
        {
            // Route revenue by line SourceType when present
            var groupedRev = invoice.Items
                .GroupBy(i => MapRevenueAccountCode(i.SourceType))
                .Select(g => new { Code = g.Key, Amount = Math.Round(g.Sum(x => x.Subtotal) * rate, 2, MidpointRounding.AwayFromZero) })
                .Where(x => x.Amount > 0)
                .ToList();

            if (groupedRev.Count == 0)
            {
                lines.Add(new JournalLine
                {
                    ChartOfAccountId = defaultRevAccount.Id,
                    Description = $"Revenue - {invoice.InvoiceNumber}",
                    DebitTzs = 0m,
                    CreditTzs = subtotalTzs
                });
            }
            else
            {
                foreach (var rev in groupedRev)
                {
                    var revAcc = await GetAccountByCodeAsync(invoice.BusinessUnitId, rev.Code, cancellationToken);
                    lines.Add(new JournalLine
                    {
                        ChartOfAccountId = revAcc.Id,
                        Description = $"Revenue ({rev.Code}) - {invoice.InvoiceNumber}",
                        DebitTzs = 0m,
                        CreditTzs = rev.Amount
                    });
                }
            }
        }

        if (vatTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = vatOutAccount.Id,
                Description = $"VAT Output - {invoice.InvoiceNumber}",
                DebitTzs = 0m,
                CreditTzs = vatTzs
            });
        }

        var entry = await CreateBalancedEntryAsync(
            invoice.BusinessUnitId,
            invoice.IssueDate,
            period.Id,
            "TaxInvoice",
            invoice.Id,
            invoice.InvoiceNumber,
            $"Tax Invoice issued: {invoice.InvoiceNumber}",
            actorUserId,
            actorUserId,
            lines,
            cancellationToken);

        invoice.JournalEntryId = entry.Id;
        return entry;
    }

    public async Task<JournalEntry?> PostPaymentAsync(Invoice invoice, PaymentRecord payment, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        var rate = invoice.ExchangeRate > 0 ? invoice.ExchangeRate : 1m;
        var totalSettledTzs = Math.Round(payment.Amount * rate, 2, MidpointRounding.AwayFromZero);
        var whtTzs = Math.Round(payment.WithholdingTaxTzs * rate, 2, MidpointRounding.AwayFromZero);
        var cashReceivedTzs = Math.Max(0m, totalSettledTzs - whtTzs);
        if (totalSettledTzs <= 0) return null;

        await EnsureCoaForBusinessUnitAsync(invoice.BusinessUnitId, cancellationToken);
        var period = await EnsureOpenPeriodAsync(invoice.BusinessUnitId, payment.PaymentDate, cancellationToken);

        var arAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "1100", cancellationToken);
        var cashAccount = await ResolvePaymentCoaAsync(invoice.BusinessUnitId, payment.FinancialAccountId, payment.PaymentMethod, cancellationToken);

        var lines = new List<JournalLine>();
        if (cashReceivedTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = cashAccount.Id,
                Description = $"Receipt ({payment.PaymentMethod}) - {invoice.InvoiceNumber}",
                DebitTzs = cashReceivedTzs,
                CreditTzs = 0m
            });
        }

        if (whtTzs > 0)
        {
            var whtAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "1200", cancellationToken);
            lines.Add(new JournalLine
            {
                ChartOfAccountId = whtAccount.Id,
                Description = $"WHT Certificate - {invoice.InvoiceNumber}",
                DebitTzs = whtTzs,
                CreditTzs = 0m
            });
        }

        lines.Add(new JournalLine
        {
            ChartOfAccountId = arAccount.Id,
            Description = $"AR Settlement - {invoice.InvoiceNumber}",
            DebitTzs = 0m,
            CreditTzs = totalSettledTzs
        });

        var entry = await CreateBalancedEntryAsync(
            invoice.BusinessUnitId,
            payment.PaymentDate,
            period.Id,
            "PaymentRecord",
            payment.Id,
            payment.ExternalReference ?? invoice.InvoiceNumber,
            $"Payment received for {invoice.InvoiceNumber} via {payment.PaymentMethod}",
            actorUserId,
            actorUserId,
            lines,
            cancellationToken);

        payment.JournalEntryId = entry.Id;

        if (payment.FinancialAccountId.HasValue)
        {
            var finAcc = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == payment.FinancialAccountId.Value, cancellationToken);
            if (finAcc != null) finAcc.CurrentBalanceTzs += cashReceivedTzs;
        }

        return entry;
    }

    public async Task<JournalEntry?> PostPaymentVoidAsync(Invoice invoice, PaymentRecord payment, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        var rate = invoice.ExchangeRate > 0 ? invoice.ExchangeRate : 1m;
        var totalSettledTzs = Math.Round(payment.Amount * rate, 2, MidpointRounding.AwayFromZero);
        var whtTzs = Math.Round(payment.WithholdingTaxTzs * rate, 2, MidpointRounding.AwayFromZero);
        var cashReversedTzs = Math.Max(0m, totalSettledTzs - whtTzs);
        if (totalSettledTzs <= 0) return null;

        await EnsureCoaForBusinessUnitAsync(invoice.BusinessUnitId, cancellationToken);
        var now = DateTime.UtcNow;
        var period = await EnsureOpenPeriodAsync(invoice.BusinessUnitId, now, cancellationToken);

        var arAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "1100", cancellationToken);
        var cashAccount = await ResolvePaymentCoaAsync(invoice.BusinessUnitId, payment.FinancialAccountId, payment.PaymentMethod, cancellationToken);

        var lines = new List<JournalLine>
        {
            new()
            {
                ChartOfAccountId = arAccount.Id,
                Description = $"Void Payment Reversal - {invoice.InvoiceNumber}",
                DebitTzs = totalSettledTzs,
                CreditTzs = 0m
            }
        };

        if (cashReversedTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = cashAccount.Id,
                Description = $"Reverse Receipt ({payment.PaymentMethod}) - {invoice.InvoiceNumber}",
                DebitTzs = 0m,
                CreditTzs = cashReversedTzs
            });
        }

        if (whtTzs > 0)
        {
            var whtAccount = await GetAccountByCodeAsync(invoice.BusinessUnitId, "1200", cancellationToken);
            lines.Add(new JournalLine
            {
                ChartOfAccountId = whtAccount.Id,
                Description = $"Reverse WHT - {invoice.InvoiceNumber}",
                DebitTzs = 0m,
                CreditTzs = whtTzs
            });
        }

        var entry = await CreateBalancedEntryAsync(
            invoice.BusinessUnitId,
            now,
            period.Id,
            "PaymentVoid",
            payment.Id,
            invoice.InvoiceNumber,
            $"Payment voided on {invoice.InvoiceNumber}: {payment.VoidReason}",
            actorUserId,
            actorUserId,
            lines,
            cancellationToken);

        if (payment.FinancialAccountId.HasValue)
        {
            var finAcc = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == payment.FinancialAccountId.Value, cancellationToken);
            if (finAcc != null) finAcc.CurrentBalanceTzs -= cashReversedTzs;
        }

        return entry;
    }

    public async Task<JournalEntry?> PostCreditNoteAsync(Invoice creditNote, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (creditNote.DocumentType != DocumentType.CreditNote) return null;

        var rate = creditNote.ExchangeRate > 0 ? creditNote.ExchangeRate : 1m;
        var grandTotalTzs = Math.Round(creditNote.GrandTotal * rate, 2, MidpointRounding.AwayFromZero);
        if (grandTotalTzs <= 0) return null;

        await EnsureCoaForBusinessUnitAsync(creditNote.BusinessUnitId, cancellationToken);
        var period = await EnsureOpenPeriodAsync(creditNote.BusinessUnitId, creditNote.IssueDate, cancellationToken);

        var arAccount = await GetAccountByCodeAsync(creditNote.BusinessUnitId, "1100", cancellationToken);
        var vatOutAccount = await GetAccountByCodeAsync(creditNote.BusinessUnitId, "2100", cancellationToken);
        var defaultRevAccount = await GetAccountByCodeAsync(creditNote.BusinessUnitId, "4000", cancellationToken);

        var subtotalTzs = Math.Round(creditNote.TotalSubtotal * rate, 2, MidpointRounding.AwayFromZero);
        var vatTzs = grandTotalTzs - subtotalTzs;

        var lines = new List<JournalLine>();
        if (subtotalTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = defaultRevAccount.Id,
                Description = $"Credit Note Revenue Reversal - {creditNote.InvoiceNumber}",
                DebitTzs = subtotalTzs,
                CreditTzs = 0m
            });
        }
        if (vatTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = vatOutAccount.Id,
                Description = $"Credit Note VAT Reversal - {creditNote.InvoiceNumber}",
                DebitTzs = vatTzs,
                CreditTzs = 0m
            });
        }
        lines.Add(new JournalLine
        {
            ChartOfAccountId = arAccount.Id,
            Description = $"AR Credit Note - {creditNote.InvoiceNumber}",
            DebitTzs = 0m,
            CreditTzs = grandTotalTzs
        });

        var entry = await CreateBalancedEntryAsync(
            creditNote.BusinessUnitId,
            creditNote.IssueDate,
            period.Id,
            "CreditNote",
            creditNote.Id,
            creditNote.InvoiceNumber,
            $"Credit Note issued: {creditNote.InvoiceNumber}",
            actorUserId,
            actorUserId,
            lines,
            cancellationToken);

        creditNote.JournalEntryId = entry.Id;
        return entry;
    }

    public async Task<JournalEntry?> PostFinanceRequestDisbursementAsync(FinanceRequest request, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (request.AmountTzs <= 0) return null;

        await EnsureCoaForBusinessUnitAsync(request.BusinessUnitId, cancellationToken);
        var postDate = request.DisbursedAt ?? DateTime.UtcNow;
        var period = await EnsureOpenPeriodAsync(request.BusinessUnitId, postDate, cancellationToken);

        ChartOfAccount debitAccount;
        if (request.RequestType == FinanceRequestType.ImprestAdvance || request.RequestType == FinanceRequestType.SalaryAdvance)
        {
            debitAccount = await GetAccountByCodeAsync(request.BusinessUnitId, "1150", cancellationToken);
        }
        else if (request.ChartOfAccountId.HasValue)
        {
            debitAccount = await _context.ChartOfAccounts.FirstOrDefaultAsync(c => c.Id == request.ChartOfAccountId.Value, cancellationToken)
                ?? await GetAccountByCodeAsync(request.BusinessUnitId, "6000", cancellationToken);
        }
        else
        {
            debitAccount = await GetAccountByCodeAsync(request.BusinessUnitId, MapExpenseAccountCode(request.PlainCategory), cancellationToken);
        }

        var creditAccount = await ResolvePaymentCoaAsync(request.BusinessUnitId, request.FinancialAccountId, request.PaymentMethod ?? "Cash", cancellationToken);

        var lines = new List<JournalLine>
        {
            new()
            {
                ChartOfAccountId = debitAccount.Id,
                Description = $"{request.RequestType} - {request.Title}",
                DebitTzs = request.AmountTzs,
                CreditTzs = 0m,
                DepartmentId = request.DepartmentId
            },
            new()
            {
                ChartOfAccountId = creditAccount.Id,
                Description = $"Disbursement ({request.PaymentMethod ?? "Cash"}) - {request.RequestNumber}",
                DebitTzs = 0m,
                CreditTzs = request.AmountTzs,
                DepartmentId = request.DepartmentId
            }
        };

        var entry = await CreateBalancedEntryAsync(
            request.BusinessUnitId,
            postDate,
            period.Id,
            "FinanceRequest",
            request.Id,
            request.RequestNumber,
            $"Disbursed {request.RequestType} {request.RequestNumber}: {request.Title}",
            request.RequesterUserId,
            actorUserId,
            lines,
            cancellationToken);

        request.JournalEntryId = entry.Id;

        if (request.FinancialAccountId.HasValue)
        {
            var finAcc = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == request.FinancialAccountId.Value, cancellationToken);
            if (finAcc != null) finAcc.CurrentBalanceTzs -= request.AmountTzs;
        }

        return entry;
    }

    public async Task<JournalEntry?> PostImprestRetirementAsync(FinanceRequest request, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (request.RequestType != FinanceRequestType.ImprestAdvance) return null;

        await EnsureCoaForBusinessUnitAsync(request.BusinessUnitId, cancellationToken);
        var postDate = request.RetiredAt ?? DateTime.UtcNow;
        var period = await EnsureOpenPeriodAsync(request.BusinessUnitId, postDate, cancellationToken);

        var imprestAccount = await GetAccountByCodeAsync(request.BusinessUnitId, "1150", cancellationToken);
        var cashAccount = await ResolvePaymentCoaAsync(request.BusinessUnitId, request.FinancialAccountId, request.PaymentMethod ?? "Cash", cancellationToken);

        var lines = new List<JournalLine>();
        foreach (var item in request.RetirementLines)
        {
            if (item.AmountTzs <= 0) continue;
            var expAcc = item.ChartOfAccountId.HasValue
                ? await _context.ChartOfAccounts.FirstOrDefaultAsync(c => c.Id == item.ChartOfAccountId.Value, cancellationToken)
                  ?? await GetAccountByCodeAsync(request.BusinessUnitId, "6000", cancellationToken)
                : await GetAccountByCodeAsync(request.BusinessUnitId, MapExpenseAccountCode(request.PlainCategory), cancellationToken);

            lines.Add(new JournalLine
            {
                ChartOfAccountId = expAcc.Id,
                Description = $"Imprest Receipt: {item.Description} ({item.ReceiptNumber ?? "N/A"})",
                DebitTzs = item.AmountTzs,
                CreditTzs = 0m,
                DepartmentId = request.DepartmentId
            });
        }

        if (request.ReturnedCashTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = cashAccount.Id,
                Description = $"Unspent Imprest Cash Returned - {request.RequestNumber}",
                DebitTzs = request.ReturnedCashTzs,
                CreditTzs = 0m,
                DepartmentId = request.DepartmentId
            });

            if (request.FinancialAccountId.HasValue)
            {
                var finAcc = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == request.FinancialAccountId.Value, cancellationToken);
                if (finAcc != null) finAcc.CurrentBalanceTzs += request.ReturnedCashTzs;
            }
        }

        var totalCredit = lines.Sum(l => l.DebitTzs);
        if (totalCredit <= 0) return null;

        lines.Add(new JournalLine
        {
            ChartOfAccountId = imprestAccount.Id,
            Description = $"Retire Imprest {request.RequestNumber}",
            DebitTzs = 0m,
            CreditTzs = totalCredit,
            DepartmentId = request.DepartmentId
        });

        return await CreateBalancedEntryAsync(
            request.BusinessUnitId,
            postDate,
            period.Id,
            "ImprestRetirement",
            request.Id,
            request.RequestNumber,
            $"Imprest Retired: {request.RequestNumber}",
            request.RequesterUserId,
            actorUserId,
            lines,
            cancellationToken);
    }

    public async Task<JournalEntry?> PostCashTransferAsync(CashTransfer transfer, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (transfer.AmountTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(transfer.BusinessUnitId, cancellationToken);
        var period = await EnsureOpenPeriodAsync(transfer.BusinessUnitId, transfer.TransferDate, cancellationToken);

        var fromFin = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == transfer.FromFinancialAccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Source financial account not found.");
        var toFin = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == transfer.ToFinancialAccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Destination financial account not found.");

        var lines = new List<JournalLine>
        {
            new() { ChartOfAccountId = toFin.ChartOfAccountId, Description = $"Transfer In from {fromFin.Name}", DebitTzs = transfer.AmountTzs, CreditTzs = 0m },
            new() { ChartOfAccountId = fromFin.ChartOfAccountId, Description = $"Transfer Out to {toFin.Name}", DebitTzs = 0m, CreditTzs = transfer.AmountTzs }
        };

        var entry = await CreateBalancedEntryAsync(
            transfer.BusinessUnitId, transfer.TransferDate, period.Id, "CashTransfer", transfer.Id,
            transfer.TransferNumber, $"Internal Cash Transfer: {fromFin.Name} -> {toFin.Name}",
            actorUserId, actorUserId, lines, cancellationToken);

        fromFin.CurrentBalanceTzs -= transfer.AmountTzs;
        toFin.CurrentBalanceTzs += transfer.AmountTzs;
        transfer.JournalEntryId = entry.Id;
        return entry;
    }

    public async Task<JournalEntry?> PostVendorBillAsync(VendorBill bill, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (bill.GrandTotalTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(bill.BusinessUnitId, cancellationToken);
        var period = await EnsureOpenPeriodAsync(bill.BusinessUnitId, bill.IssueDate, cancellationToken);

        var apAccount = await GetAccountByCodeAsync(bill.BusinessUnitId, "2000", cancellationToken);
        var vatInAccount = await GetAccountByCodeAsync(bill.BusinessUnitId, "2110", cancellationToken);
        var whtPayAccount = await GetAccountByCodeAsync(bill.BusinessUnitId, "2120", cancellationToken);
        var defaultExp = await GetAccountByCodeAsync(bill.BusinessUnitId, "6000", cancellationToken);

        var lines = new List<JournalLine>();
        foreach (var l in bill.Lines)
        {
            if (l.SubtotalTzs <= 0) continue;
            var accId = l.ChartOfAccountId ?? defaultExp.Id;
            lines.Add(new JournalLine
            {
                ChartOfAccountId = accId,
                Description = $"Vendor Bill {bill.BillNumber}: {l.Description}",
                DebitTzs = l.SubtotalTzs,
                CreditTzs = 0m
            });
        }

        if (bill.InputVatTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = vatInAccount.Id,
                Description = $"Input VAT - {bill.BillNumber}",
                DebitTzs = bill.InputVatTzs,
                CreditTzs = 0m
            });
        }

        var netPayable = bill.GrandTotalTzs - bill.WhtTzs;
        if (netPayable > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = apAccount.Id,
                Description = $"AP Payable - {bill.BillNumber}",
                DebitTzs = 0m,
                CreditTzs = netPayable
            });
        }

        if (bill.WhtTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = whtPayAccount.Id,
                Description = $"WHT Payable - {bill.BillNumber}",
                DebitTzs = 0m,
                CreditTzs = bill.WhtTzs
            });
        }

        var entry = await CreateBalancedEntryAsync(
            bill.BusinessUnitId, bill.IssueDate, period.Id, "VendorBill", bill.Id,
            bill.BillNumber, $"Vendor Bill approved: {bill.BillNumber}",
            bill.CreatedByUserId, actorUserId, lines, cancellationToken);

        bill.JournalEntryId = entry.Id;
        return entry;
    }

    public async Task<JournalEntry?> PostVendorPaymentAsync(VendorBill bill, VendorPayment payment, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (payment.AmountTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(bill.BusinessUnitId, cancellationToken);
        var period = await EnsureOpenPeriodAsync(bill.BusinessUnitId, payment.PaymentDate, cancellationToken);

        var apAccount = await GetAccountByCodeAsync(bill.BusinessUnitId, "2000", cancellationToken);
        var cashAccount = await ResolvePaymentCoaAsync(bill.BusinessUnitId, payment.FinancialAccountId, payment.PaymentMethod, cancellationToken);

        var lines = new List<JournalLine>
        {
            new() { ChartOfAccountId = apAccount.Id, Description = $"Pay Vendor Bill {bill.BillNumber}", DebitTzs = payment.AmountTzs, CreditTzs = 0m },
            new() { ChartOfAccountId = cashAccount.Id, Description = $"Payout ({payment.PaymentMethod}) - {bill.BillNumber}", DebitTzs = 0m, CreditTzs = payment.AmountTzs }
        };

        var entry = await CreateBalancedEntryAsync(
            bill.BusinessUnitId, payment.PaymentDate, period.Id, "VendorPayment", payment.Id,
            payment.Reference ?? bill.BillNumber, $"Vendor payout for {bill.BillNumber}",
            actorUserId, actorUserId, lines, cancellationToken);

        payment.JournalEntryId = entry.Id;
        if (payment.FinancialAccountId.HasValue)
        {
            var finAcc = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == payment.FinancialAccountId.Value, cancellationToken);
            if (finAcc != null) finAcc.CurrentBalanceTzs -= payment.AmountTzs;
        }
        return entry;
    }

    public async Task<JournalEntry?> PostDepreciationRunAsync(Guid businessUnitId, int year, int month, decimal totalDepreciationTzs, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (totalDepreciationTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(businessUnitId, cancellationToken);
        var entryDate = new DateTime(year, month, DateTime.DaysInMonth(year, month), 23, 59, 0, DateTimeKind.Utc);
        var period = await EnsureOpenPeriodAsync(businessUnitId, entryDate, cancellationToken);

        var depExp = await GetAccountByCodeAsync(businessUnitId, "6500", cancellationToken);
        var accDep = await GetAccountByCodeAsync(businessUnitId, "1410", cancellationToken);

        var lines = new List<JournalLine>
        {
            new() { ChartOfAccountId = depExp.Id, Description = $"Monthly Asset Depreciation {year:D4}-{month:D2}", DebitTzs = totalDepreciationTzs, CreditTzs = 0m },
            new() { ChartOfAccountId = accDep.Id, Description = $"Accumulated Depreciation {year:D4}-{month:D2}", DebitTzs = 0m, CreditTzs = totalDepreciationTzs }
        };

        return await CreateBalancedEntryAsync(
            businessUnitId, entryDate, period.Id, "AssetDepreciation", null,
            $"DEP-{year:D4}{month:D2}", $"Asset Depreciation Run {year:D4}-{month:D2}",
            actorUserId, actorUserId, lines, cancellationToken);
    }

    public async Task<JournalEntry?> PostInventoryCogsAsync(Guid businessUnitId, string reference, decimal amountTzs, bool isPurchaseReceipt, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (amountTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(businessUnitId, cancellationToken);
        var now = DateTime.UtcNow;
        var period = await EnsureOpenPeriodAsync(businessUnitId, now, cancellationToken);

        var invAcc = await GetAccountByCodeAsync(businessUnitId, "1300", cancellationToken);
        var cogsAcc = await GetAccountByCodeAsync(businessUnitId, "5000", cancellationToken);
        var apAcc = await GetAccountByCodeAsync(businessUnitId, "2000", cancellationToken);

        var lines = isPurchaseReceipt
            ? new List<JournalLine>
            {
                new() { ChartOfAccountId = invAcc.Id, Description = $"Stock Receipt {reference}", DebitTzs = amountTzs, CreditTzs = 0m },
                new() { ChartOfAccountId = apAcc.Id, Description = $"GRN Payable {reference}", DebitTzs = 0m, CreditTzs = amountTzs }
            }
            : new List<JournalLine>
            {
                new() { ChartOfAccountId = cogsAcc.Id, Description = $"Bar COGS / Depletion {reference}", DebitTzs = amountTzs, CreditTzs = 0m },
                new() { ChartOfAccountId = invAcc.Id, Description = $"Inventory Reduction {reference}", DebitTzs = 0m, CreditTzs = amountTzs }
            };

        return await CreateBalancedEntryAsync(
            businessUnitId, now, period.Id, isPurchaseReceipt ? "BarGRN" : "BarCOGS", null,
            reference, isPurchaseReceipt ? $"Inventory GRN: {reference}" : $"Bar COGS: {reference}",
            actorUserId, actorUserId, lines, cancellationToken);
    }

    public async Task<JournalEntry?> PostAssetRepairExpenseAsync(Guid businessUnitId, string reference, decimal costTzs, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (costTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(businessUnitId, cancellationToken);
        var now = DateTime.UtcNow;
        var period = await EnsureOpenPeriodAsync(businessUnitId, now, cancellationToken);

        var repAcc = await GetAccountByCodeAsync(businessUnitId, "6200", cancellationToken);
        var apAcc = await GetAccountByCodeAsync(businessUnitId, "2000", cancellationToken);

        var lines = new List<JournalLine>
        {
            new() { ChartOfAccountId = repAcc.Id, Description = $"Asset Repair {reference}", DebitTzs = costTzs, CreditTzs = 0m },
            new() { ChartOfAccountId = apAcc.Id, Description = $"Workshop Payable {reference}", DebitTzs = 0m, CreditTzs = costTzs }
        };

        return await CreateBalancedEntryAsync(
            businessUnitId, now, period.Id, "AssetRepair", null,
            reference, $"Asset Repair settled: {reference}",
            actorUserId, actorUserId, lines, cancellationToken);
    }

    public async Task<JournalEntry?> PostAssetRetirementAsync(AssetItem asset, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (asset.ValueTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(asset.BusinessUnitId, cancellationToken);
        var now = DateTime.UtcNow;
        var period = await EnsureOpenPeriodAsync(asset.BusinessUnitId, now, cancellationToken);

        var assetCostAcc = await GetAccountByCodeAsync(asset.BusinessUnitId, "1400", cancellationToken);
        var accDepAcc = await GetAccountByCodeAsync(asset.BusinessUnitId, "1410", cancellationToken);
        var lossAcc = await GetAccountByCodeAsync(asset.BusinessUnitId, "6500", cancellationToken);

        var accDep = Math.Min(asset.AccumulatedDepreciationTzs, asset.ValueTzs);
        var netBookLoss = Math.Max(0m, asset.ValueTzs - accDep);

        var lines = new List<JournalLine>();
        if (accDep > 0)
            lines.Add(new JournalLine { ChartOfAccountId = accDepAcc.Id, Description = $"Clear Acc. Dep - {asset.Code}", DebitTzs = accDep, CreditTzs = 0m });
        if (netBookLoss > 0)
            lines.Add(new JournalLine { ChartOfAccountId = lossAcc.Id, Description = $"Write-off NBV - {asset.Code}", DebitTzs = netBookLoss, CreditTzs = 0m });
        lines.Add(new JournalLine { ChartOfAccountId = assetCostAcc.Id, Description = $"Retire Asset {asset.Code}", DebitTzs = 0m, CreditTzs = asset.ValueTzs });

        return await CreateBalancedEntryAsync(
            asset.BusinessUnitId, now, period.Id, "AssetRetirement", asset.Id,
            asset.Code, $"Asset Retired: {asset.Code} ({asset.Name})",
            actorUserId, actorUserId, lines, cancellationToken);
    }

    public async Task<JournalEntry?> PostPayrollRunAsync(PayrollRun run, Guid actorUserId, CancellationToken cancellationToken = default)
    {
        if (run.TotalGrossTzs <= 0) return null;
        await EnsureCoaForBusinessUnitAsync(run.BusinessUnitId, cancellationToken);
        var entryDate = new DateTime(run.Year, run.Month, DateTime.DaysInMonth(run.Year, run.Month), 23, 59, 0, DateTimeKind.Utc);
        var period = await EnsureOpenPeriodAsync(run.BusinessUnitId, entryDate, cancellationToken);

        var salExp = await GetAccountByCodeAsync(run.BusinessUnitId, "6400", cancellationToken);
        var payrollPay = await GetAccountByCodeAsync(run.BusinessUnitId, "2300", cancellationToken);
        var advAcc = await GetAccountByCodeAsync(run.BusinessUnitId, "1150", cancellationToken);

        var totalExpense = run.TotalGrossTzs + run.TotalNssfEmployerTzs + run.TotalSdlTzs;
        var totalPayable = totalExpense - run.TotalAdvanceDeductionsTzs;

        var lines = new List<JournalLine>
        {
            new() { ChartOfAccountId = salExp.Id, Description = $"Payroll Gross + Employer NSSF/SDL ({run.RunNumber})", DebitTzs = totalExpense, CreditTzs = 0m }
        };

        if (run.TotalAdvanceDeductionsTzs > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = advAcc.Id,
                Description = $"Salary Advance Recovery ({run.RunNumber})",
                DebitTzs = 0m,
                CreditTzs = run.TotalAdvanceDeductionsTzs
            });
        }

        if (totalPayable > 0)
        {
            lines.Add(new JournalLine
            {
                ChartOfAccountId = payrollPay.Id,
                Description = $"Net Pay, PAYE, NSSF & SDL Payable ({run.RunNumber})",
                DebitTzs = 0m,
                CreditTzs = totalPayable
            });
        }

        var entry = await CreateBalancedEntryAsync(
            run.BusinessUnitId, entryDate, period.Id, "PayrollRun", run.Id,
            run.RunNumber, $"Monthly Payroll Run {run.RunNumber}",
            run.CreatedByUserId, actorUserId, lines, cancellationToken);

        run.JournalEntryId = entry.Id;
        return entry;
    }

    public async Task<JournalEntry> PostManualJournalAsync(
        Guid businessUnitId,
        DateTime entryDate,
        string description,
        string? referenceNumber,
        IReadOnlyList<(Guid AccountId, decimal DebitTzs, decimal CreditTzs, string? LineDescription, Guid? DepartmentId)> lines,
        Guid createdByUserId,
        Guid postedByUserId,
        CancellationToken cancellationToken = default)
    {
        if (createdByUserId == postedByUserId)
        {
            throw new InvalidOperationException("Maker-Checker control: The user who creates a manual journal cannot be the same user who posts it.");
        }

        var period = await EnsureOpenPeriodAsync(businessUnitId, entryDate, cancellationToken);
        var journalLines = lines.Select(l => new JournalLine
        {
            ChartOfAccountId = l.AccountId,
            DebitTzs = l.DebitTzs,
            CreditTzs = l.CreditTzs,
            Description = l.LineDescription,
            DepartmentId = l.DepartmentId
        }).ToList();

        return await CreateBalancedEntryAsync(
            businessUnitId,
            entryDate,
            period.Id,
            "Manual",
            null,
            referenceNumber,
            description,
            createdByUserId,
            postedByUserId,
            journalLines,
            cancellationToken);
    }

    private async Task<JournalEntry> CreateBalancedEntryAsync(
        Guid businessUnitId,
        DateTime entryDate,
        Guid fiscalPeriodId,
        string sourceType,
        Guid? sourceEntityId,
        string? referenceNumber,
        string description,
        Guid createdByUserId,
        Guid postedByUserId,
        List<JournalLine> lines,
        CancellationToken cancellationToken)
    {
        var totalDebit = lines.Sum(l => l.DebitTzs);
        var totalCredit = lines.Sum(l => l.CreditTzs);
        if (totalDebit <= 0 || Math.Abs(totalDebit - totalCredit) > 0.01m)
        {
            throw new InvalidOperationException($"Unbalanced Journal Entry: Debits ({totalDebit:N2}) must equal Credits ({totalCredit:N2}).");
        }

        var count = await _context.JournalEntries.CountAsync(j => j.BusinessUnitId == businessUnitId, cancellationToken) + 1;
        var entry = new JournalEntry
        {
            BusinessUnitId = businessUnitId,
            EntryNumber = $"JV-{entryDate:yyMM}-{count:D5}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
            EntryDate = entryDate,
            FiscalPeriodId = fiscalPeriodId,
            SourceType = sourceType,
            SourceEntityId = sourceEntityId,
            ReferenceNumber = referenceNumber,
            Description = description,
            Status = JournalEntryStatus.Posted,
            CreatedByUserId = createdByUserId,
            PostedByUserId = postedByUserId,
            PostedAt = DateTime.UtcNow,
            Lines = lines
        };

        _context.JournalEntries.Add(entry);
        return entry;
    }

    private async Task<FiscalPeriod> EnsureOpenPeriodAsync(Guid businessUnitId, DateTime entryDate, CancellationToken cancellationToken)
    {
        var period = await _context.FiscalPeriods
            .FirstOrDefaultAsync(p => p.BusinessUnitId == businessUnitId && p.Year == entryDate.Year && p.Month == entryDate.Month, cancellationToken);

        if (period == null)
        {
            var start = new DateTime(entryDate.Year, entryDate.Month, 1, 0, 0, 0, DateTimeKind.Utc);
            period = new FiscalPeriod
            {
                BusinessUnitId = businessUnitId,
                Year = entryDate.Year,
                Month = entryDate.Month,
                Name = $"{entryDate.Year:D4}-{entryDate.Month:D2}",
                StartDate = start,
                EndDate = start.AddMonths(1).AddTicks(-1),
                Status = FiscalPeriodStatus.Open
            };
            _context.FiscalPeriods.Add(period);
            await _context.SaveChangesAsync(cancellationToken);
        }
        else if (period.Status == FiscalPeriodStatus.Locked)
        {
            throw new InvalidOperationException($"Fiscal period {period.Name} is LOCKED. Post a Credit Note or adjusting entry in an open period.");
        }

        return period;
    }

    private async Task<ChartOfAccount> GetAccountByCodeAsync(Guid businessUnitId, string code, CancellationToken cancellationToken)
    {
        var account = await _context.ChartOfAccounts
            .FirstOrDefaultAsync(c => c.BusinessUnitId == businessUnitId && c.AccountCode == code, cancellationToken);
        if (account == null)
            throw new InvalidOperationException($"Chart of Account '{code}' not configured for Business Unit {businessUnitId}.");
        return account;
    }

    private async Task<ChartOfAccount> ResolvePaymentCoaAsync(Guid businessUnitId, Guid? financialAccountId, string paymentMethod, CancellationToken cancellationToken)
    {
        if (financialAccountId.HasValue)
        {
            var finAcc = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == financialAccountId.Value, cancellationToken);
            if (finAcc != null)
            {
                var coa = await _context.ChartOfAccounts.FirstOrDefaultAsync(c => c.Id == finAcc.ChartOfAccountId, cancellationToken);
                if (coa != null) return coa;
            }
        }

        var lower = paymentMethod.ToLowerInvariant();
        if (lower.Contains("mpesa") || lower.Contains("m-pesa") || lower.Contains("tigo") || lower.Contains("airtel") || lower.Contains("mobile"))
            return await GetAccountByCodeAsync(businessUnitId, "1030", cancellationToken);
        if (lower.Contains("bank") || lower.Contains("transfer") || lower.Contains("eft") || lower.Contains("card") || lower.Contains("cheque"))
            return await GetAccountByCodeAsync(businessUnitId, "1020", cancellationToken);

        return await GetAccountByCodeAsync(businessUnitId, "1000", cancellationToken);
    }

    private static string MapRevenueAccountCode(string? sourceType) => sourceType switch
    {
        "BarOrder" => "4100",
        "AssetRental" => "4200",
        "DamageClaim" => "4300",
        _ => "4000"
    };

    private static string MapExpenseAccountCode(string? plainCategory)
    {
        var c = (plainCategory ?? string.Empty).ToLowerInvariant();
        if (c.Contains("fuel") || c.Contains("travel") || c.Contains("transport")) return "6100";
        if (c.Contains("repair") || c.Contains("maint")) return "6200";
        if (c.Contains("util") || c.Contains("rent") || c.Contains("internet") || c.Contains("power")) return "6300";
        if (c.Contains("staff") || c.Contains("salary") || c.Contains("welfare")) return "6400";
        return "6000";
    }

    private async Task EnsureCoaForBusinessUnitAsync(Guid businessUnitId, CancellationToken cancellationToken)
    {
        if (await _context.ChartOfAccounts.AnyAsync(c => c.BusinessUnitId == businessUnitId, cancellationToken))
            return;

        var defaults = new List<ChartOfAccount>
        {
            new() { BusinessUnitId = businessUnitId, AccountCode = "1000", Name = "Cash on Hand", PlainLabel = "Cash Till / Vault", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1010", Name = "Petty Cash", PlainLabel = "Petty Cash", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1020", Name = "Bank Account - Main", PlainLabel = "Bank Transfer", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1030", Name = "Mobile Money Clearing", PlainLabel = "M-Pesa / Mobile Money", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1100", Name = "Accounts Receivable", PlainLabel = "Customer Receivables", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1150", Name = "Staff Imprest & Advances", PlainLabel = "Staff Cash Advances", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1200", Name = "Withholding Tax Receivable", PlainLabel = "WHT Certificates", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1300", Name = "Inventory Asset", PlainLabel = "Bar & Stock Inventory", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1400", Name = "Fixed Assets - Cost", PlainLabel = "Equipment & Property", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "1410", Name = "Accumulated Depreciation", PlainLabel = "Accumulated Depreciation", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "2000", Name = "Accounts Payable", PlainLabel = "Supplier Payables", Category = AccountCategory.Liability, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "2100", Name = "VAT Output Payable", PlainLabel = "VAT Collected", Category = AccountCategory.Liability, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "2110", Name = "VAT Input Claimable", PlainLabel = "VAT Paid on Purchases", Category = AccountCategory.Asset, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "2120", Name = "Withholding Tax Payable", PlainLabel = "WHT Payable to TRA", Category = AccountCategory.Liability, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "2300", Name = "Payroll & Statutory Payable", PlainLabel = "Salaries, PAYE & NSSF Payable", Category = AccountCategory.Liability, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "3000", Name = "Retained Earnings", PlainLabel = "Owner Equity & Retained Earnings", Category = AccountCategory.Equity, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "4000", Name = "General & Service Revenue", PlainLabel = "Service & General Sales", Category = AccountCategory.Revenue, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "4100", Name = "Bar & Hospitality Revenue", PlainLabel = "Bar & Lounge Sales", Category = AccountCategory.Revenue, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "4200", Name = "Equipment & Asset Rental Revenue", PlainLabel = "Equipment Rental", Category = AccountCategory.Revenue, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "4300", Name = "Damage & Repair Recovery", PlainLabel = "Damage & Repair Recovery", Category = AccountCategory.Revenue, NormalBalance = NormalBalance.Credit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "5000", Name = "Cost of Goods Sold", PlainLabel = "Stock & Bar COGS", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit, IsSystemAccount = true },
            new() { BusinessUnitId = businessUnitId, AccountCode = "6000", Name = "Office & General Supplies", PlainLabel = "Office & General Supplies", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit },
            new() { BusinessUnitId = businessUnitId, AccountCode = "6100", Name = "Fuel, Travel & Logistics", PlainLabel = "Fuel & Transport", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit },
            new() { BusinessUnitId = businessUnitId, AccountCode = "6200", Name = "Repairs & Maintenance", PlainLabel = "Repairs & Maintenance", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit },
            new() { BusinessUnitId = businessUnitId, AccountCode = "6300", Name = "Utilities, Rent & Internet", PlainLabel = "Utilities & Rent", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit },
            new() { BusinessUnitId = businessUnitId, AccountCode = "6400", Name = "Staff Welfare & Salaries", PlainLabel = "Staff Welfare & Payroll", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit },
            new() { BusinessUnitId = businessUnitId, AccountCode = "6500", Name = "Depreciation Expense", PlainLabel = "Asset Depreciation", Category = AccountCategory.Expense, NormalBalance = NormalBalance.Debit, IsSystemAccount = true }
        };

        foreach (var acc in defaults)
        {
            _context.ChartOfAccounts.Add(acc);
        }
        await _context.SaveChangesAsync(cancellationToken);
    }
}
