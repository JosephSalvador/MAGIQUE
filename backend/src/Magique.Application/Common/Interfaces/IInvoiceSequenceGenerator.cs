using Magique.Domain.Enums;

namespace Magique.Application.Common.Interfaces;

public interface IInvoiceSequenceGenerator
{
    Task<string> GenerateNextSequenceAsync(Guid businessUnitId, string buCode, DocumentType documentType, CancellationToken cancellationToken);
}
