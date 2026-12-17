using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence.Services;

public class InvoiceSequenceGenerator : IInvoiceSequenceGenerator
{
    private readonly IMagiqueDbContext _context;

    public InvoiceSequenceGenerator(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<string> GenerateNextSequenceAsync(Guid businessUnitId, string buCode, DocumentType documentType, CancellationToken cancellationToken)
    {
        var docTypeCode = documentType switch
        {
            DocumentType.TaxInvoice => "INV",
            DocumentType.ProForma => "PRO",
            DocumentType.CreditNote => "CRN",
            DocumentType.Receipt => "REC",
            DocumentType.Quotation => "QT",
            DocumentType.DeliveryNote => "DN",
            _ => "DOC"
        };

        var yearMonth = DateTime.UtcNow.ToString("yyMM");

        var maxRetries = 5;
        for (int i = 0; i < maxRetries; i++)
        {
            try
            {
                var sequence = await _context.InvoiceSequences
                    .FirstOrDefaultAsync(s => s.BusinessUnitId == businessUnitId &&
                                              s.DocumentType == docTypeCode &&
                                              s.YearMonth == yearMonth, cancellationToken);

                if (sequence == null)
                {
                    sequence = new InvoiceSequence
                    {
                        BusinessUnitId = businessUnitId,
                        DocumentType = docTypeCode,
                        YearMonth = yearMonth,
                        CurrentSequence = 1
                    };
                    _context.InvoiceSequences.Add(sequence);
                }
                else
                {
                    sequence.CurrentSequence++;
                    _context.InvoiceSequences.Update(sequence);
                }

                await _context.SaveChangesAsync(cancellationToken);

                // Notation: [DOC_TYPE]-[BU_CODE]-[YEAR][MONTH]-[SEQUENCE]
                return $"{docTypeCode}-{buCode}-{yearMonth}-{sequence.CurrentSequence:D6}";
            }
            catch (DbUpdateConcurrencyException)
            {
                // Another thread updated the sequence at the exact same millisecond.
                // Clear tracker and retry.
                _context.InvoiceSequences.Local.Clear();
                if (i == maxRetries - 1) throw;
            }
        }

        throw new InvalidOperationException("Failed to generate invoice sequence due to high concurrency.");
    }
}
