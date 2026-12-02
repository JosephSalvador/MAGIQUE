using Magique.Domain.Enums;

namespace Magique.Application.Features.Invoices.DTOs;

public record InvoiceDto(
    Guid Id,
    string InvoiceNumber,
    Guid BusinessUnitId,
    string DocumentType,
    string Status,
    string ClientDisplayName,
    string CurrencyCode,
    decimal ExchangeRate,
    string? ClientPoNumber,
    DateTime IssueDate,
    DateTime DueDate,
    decimal GrandTotal,
    decimal BalanceDue,
    bool IsOverdue,
    List<InvoiceLineItemDto> Items,
    List<PaymentRecordDto> Payments,
    Guid? ClientProfileId = null,
    string? WalkInClientTin = null,
    string? WalkInClientAddress = null,
    string? Notes = null,
    Guid? ParentInvoiceId = null,
    decimal Subtotal = 0m,
    decimal TotalVat = 0m,
    decimal AmountPaid = 0m
);

public record InvoiceLineItemDto(
    Guid Id,
    string Description,
    int Quantity,
    decimal UnitPrice,
    bool ApplyVat,
    decimal Discount,
    decimal DiscountPercentage,
    bool IsDiscountPercentage,
    decimal Subtotal,
    decimal VatAmount,
    decimal Total
);

public record PaymentRecordDto(
    Guid Id,
    decimal Amount,
    DateTime PaymentDate,
    string PaymentMethod,
    string? ReferenceNote
);

public record ClientProfileDto(
    Guid Id,
    string Name,
    string? TinNumber,
    string? VrnNumber,
    string BillingAddress,
    string? ContactPerson,
    string? Email,
    string? Phone
);
