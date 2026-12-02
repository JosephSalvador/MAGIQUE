using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
using Magique.Application.Features.Invoices.DTOs;
using Magique.Application.Features.Invoices.Queries;
using Magique.Domain.Common;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.ClientPortal;

internal static class ClientPortalMapper
{
    public static async Task<ClientProfile> ResolveActiveClientAsync(
        IMagiqueDbContext context,
        Guid actorUserId,
        CancellationToken cancellationToken)
    {
        if (actorUserId == Guid.Empty)
        {
            throw new UnauthorizedAccessException("Client Portal authentication required.");
        }

        var user = await context.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == actorUserId, cancellationToken);

        if (user == null ||
            user.UserType != UserType.ClientPortal ||
            user.AccountStatus != AccountStatus.Active ||
            user.IsLocked)
        {
            throw new UnauthorizedAccessException("Account is not an active Client Portal user.");
        }

        var client = await context.ClientProfiles
            .AsNoTracking()
            .FirstOrDefaultAsync(c => c.PortalUserId == actorUserId && !c.IsDeleted && c.IsActive, cancellationToken);

        if (client == null)
        {
            throw new UnauthorizedAccessException("No active corporate client profile is linked to this account.");
        }

        return client;
    }

    public static InvoiceDto MapInvoiceDto(Invoice i)
    {
        return new InvoiceDto(
            Id: i.Id,
            InvoiceNumber: i.InvoiceNumber,
            BusinessUnitId: i.BusinessUnitId,
            DocumentType: i.DocumentType.ToString(),
            Status: i.Status.ToString(),
            ClientDisplayName: i.ClientProfile?.Name ?? i.WalkInClientName ?? "Client",
            CurrencyCode: i.CurrencyCode,
            ExchangeRate: i.ExchangeRate,
            ClientPoNumber: i.ClientPoNumber,
            IssueDate: i.IssueDate,
            DueDate: i.DueDate,
            GrandTotal: i.GrandTotal,
            BalanceDue: i.BalanceDue,
            IsOverdue: i.BalanceDue > 0 &&
                DateTime.UtcNow > i.DueDate &&
                i.Status != InvoiceStatus.Draft &&
                i.Status != InvoiceStatus.ProForma &&
                i.Status != InvoiceStatus.Cancelled &&
                i.DocumentType != DocumentType.Quotation &&
                i.DocumentType != DocumentType.DeliveryNote &&
                i.DocumentType != DocumentType.CreditNote &&
                i.DocumentType != DocumentType.Receipt,
            Items: i.Items.Select(item => new InvoiceLineItemDto(
                Id: item.Id,
                Description: item.Description,
                Quantity: item.Quantity,
                UnitPrice: item.UnitPrice,
                ApplyVat: item.ApplyVat,
                Discount: item.Discount,
                DiscountPercentage: item.DiscountPercentage,
                IsDiscountPercentage: item.IsDiscountPercentage,
                Subtotal: item.Subtotal,
                VatAmount: item.VatAmount,
                Total: item.Total
            )).ToList(),
            Payments: i.Payments.Where(p => !p.IsVoided).Select(p => new PaymentRecordDto(
                Id: p.Id,
                Amount: p.Amount,
                PaymentDate: p.PaymentDate,
                PaymentMethod: p.PaymentMethod,
                ReferenceNote: p.ReferenceNote
            )).ToList(),
            ClientProfileId: i.ClientProfileId,
            WalkInClientTin: i.WalkInClientTin,
            WalkInClientAddress: i.WalkInClientAddress,
            Notes: i.Notes,
            ParentInvoiceId: i.ParentInvoiceId,
            Subtotal: i.TotalSubtotal,
            TotalVat: i.TotalVat,
            AmountPaid: i.AmountPaid
        );
    }
}

public record GetClientPortalProfileQuery(Guid ActorUserId) : IRequest<ClientProfileDto>;

public class GetClientPortalProfileQueryHandler : IRequestHandler<GetClientPortalProfileQuery, ClientProfileDto>
{
    private readonly IMagiqueDbContext _context;

    public GetClientPortalProfileQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<ClientProfileDto> Handle(GetClientPortalProfileQuery request, CancellationToken cancellationToken)
    {
        var client = await ClientPortalMapper.ResolveActiveClientAsync(_context, request.ActorUserId, cancellationToken);
        return new ClientProfileDto(
            Id: client.Id,
            Name: client.Name,
            TinNumber: client.TinNumber,
            VrnNumber: client.VrnNumber,
            BillingAddress: client.BillingAddress,
            ContactPerson: client.ContactPerson,
            Email: client.Email,
            Phone: client.Phone
        );
    }
}

public record GetClientPortalInvoicesQuery(Guid ActorUserId) : IRequest<List<InvoiceDto>>;

public class GetClientPortalInvoicesQueryHandler : IRequestHandler<GetClientPortalInvoicesQuery, List<InvoiceDto>>
{
    private readonly IMagiqueDbContext _context;

    public GetClientPortalInvoicesQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<List<InvoiceDto>> Handle(GetClientPortalInvoicesQuery request, CancellationToken cancellationToken)
    {
        var client = await ClientPortalMapper.ResolveActiveClientAsync(_context, request.ActorUserId, cancellationToken);

        var invoices = await _context.Invoices
            .Where(i => i.ClientProfileId == client.Id && !i.IsDeleted && i.Status != InvoiceStatus.Draft)
            .Include(i => i.ClientProfile)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .AsNoTracking()
            .OrderByDescending(i => i.IssueDate)
            .ToListAsync(cancellationToken);

        return invoices.Select(ClientPortalMapper.MapInvoiceDto).ToList();
    }
}

public record GetPagedClientPortalInvoicesQuery(
    Guid ActorUserId,
    int Page = 1,
    int PageSize = 20,
    DocumentType? DocumentType = null,
    InvoiceStatus? Status = null,
    string? Search = null,
    string? SortBy = null,
    string? SortDir = "desc"
) : IRequest<PagedResult<InvoiceDto>>;

public class GetPagedClientPortalInvoicesQueryHandler : IRequestHandler<GetPagedClientPortalInvoicesQuery, PagedResult<InvoiceDto>>
{
    private readonly IMagiqueDbContext _context;

    public GetPagedClientPortalInvoicesQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<InvoiceDto>> Handle(GetPagedClientPortalInvoicesQuery request, CancellationToken cancellationToken)
    {
        var client = await ClientPortalMapper.ResolveActiveClientAsync(_context, request.ActorUserId, cancellationToken);

        var query = _context.Invoices
            .Where(i => i.ClientProfileId == client.Id && !i.IsDeleted && i.Status != InvoiceStatus.Draft)
            .Include(i => i.ClientProfile)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .AsNoTracking();

        if (request.DocumentType.HasValue)
        {
            query = query.Where(i => i.DocumentType == request.DocumentType.Value);
        }

        if (request.Status.HasValue && request.Status.Value != InvoiceStatus.Draft)
        {
            query = query.Where(i => i.Status == request.Status.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var term = request.Search.Trim().ToLower();
            query = query.Where(i =>
                i.InvoiceNumber.ToLower().Contains(term) ||
                (i.ClientPoNumber != null && i.ClientPoNumber.ToLower().Contains(term)));
        }

        var desc = !string.Equals(request.SortDir, "asc", StringComparison.OrdinalIgnoreCase);
        query = (request.SortBy?.Trim().ToLowerInvariant()) switch
        {
            "invoicenumber" or "number" => desc ? query.OrderByDescending(i => i.InvoiceNumber) : query.OrderBy(i => i.InvoiceNumber),
            "duedate" => desc ? query.OrderByDescending(i => i.DueDate) : query.OrderBy(i => i.DueDate),
            "amount" or "total" => desc ? query.OrderByDescending(i => i.PersistedGrandTotal) : query.OrderBy(i => i.PersistedGrandTotal),
            _ => desc ? query.OrderByDescending(i => i.IssueDate) : query.OrderBy(i => i.IssueDate),
        };

        return await query.ToPagedResultAsync(request.Page, request.PageSize, ClientPortalMapper.MapInvoiceDto, cancellationToken);
    }
}

public record GetClientPortalInvoiceByIdQuery(Guid ActorUserId, Guid InvoiceId) : IRequest<InvoiceDto>;

public class GetClientPortalInvoiceByIdQueryHandler : IRequestHandler<GetClientPortalInvoiceByIdQuery, InvoiceDto>
{
    private readonly IMagiqueDbContext _context;

    public GetClientPortalInvoiceByIdQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<InvoiceDto> Handle(GetClientPortalInvoiceByIdQuery request, CancellationToken cancellationToken)
    {
        var client = await ClientPortalMapper.ResolveActiveClientAsync(_context, request.ActorUserId, cancellationToken);

        var invoice = await _context.Invoices
            .Where(i => i.Id == request.InvoiceId &&
                        i.ClientProfileId == client.Id &&
                        !i.IsDeleted &&
                        i.Status != InvoiceStatus.Draft)
            .Include(i => i.ClientProfile)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .AsNoTracking()
            .FirstOrDefaultAsync(cancellationToken);

        if (invoice == null)
        {
            throw new KeyNotFoundException("Invoice not found for this client account.");
        }

        return ClientPortalMapper.MapInvoiceDto(invoice);
    }
}

public record GetClientPortalStatementQuery(
    Guid ActorUserId,
    DateTime StartDate,
    DateTime EndDate
) : IRequest<ClientStatementDto>;

public class GetClientPortalStatementQueryHandler : IRequestHandler<GetClientPortalStatementQuery, ClientStatementDto>
{
    private readonly IMagiqueDbContext _context;
    private readonly IMediator _mediator;

    public GetClientPortalStatementQueryHandler(IMagiqueDbContext context, IMediator mediator)
    {
        _context = context;
        _mediator = mediator;
    }

    public async Task<ClientStatementDto> Handle(GetClientPortalStatementQuery request, CancellationToken cancellationToken)
    {
        var client = await ClientPortalMapper.ResolveActiveClientAsync(_context, request.ActorUserId, cancellationToken);
        return await _mediator.Send(
            new GetClientStatementQuery(client.Id, request.StartDate, request.EndDate, request.ActorUserId),
            cancellationToken
        );
    }
}

public record EnableClientPortalAccessResult(
    Guid ClientProfileId,
    Guid PortalUserId,
    string Email,
    string ClientCode
);

public record EnableClientPortalAccessCommand(
    Guid ClientProfileId,
    string Email,
    string FullName,
    string Password,
    Guid ActorUserId,
    string? AdminPin = null
) : IRequest<EnableClientPortalAccessResult>;

public class EnableClientPortalAccessCommandHandler : IRequestHandler<EnableClientPortalAccessCommand, EnableClientPortalAccessResult>
{
    private readonly IMagiqueDbContext _context;
    private readonly IPasswordHasher _passwordHasher;
    private readonly ISecurityAuditService _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public EnableClientPortalAccessCommandHandler(
        IMagiqueDbContext context,
        IPasswordHasher passwordHasher,
        ISecurityAuditService auditService,
        IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _passwordHasher = passwordHasher;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
    }

    public async Task<EnableClientPortalAccessResult> Handle(EnableClientPortalAccessCommand request, CancellationToken cancellationToken)
    {
        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                request.ActorUserId,
                request.AdminPin,
                "CLIENT_PORTAL_ACCESS_GRANT",
                "FINANCE_SECURITY",
                "ClientProfile",
                request.ClientProfileId.ToString(),
                cancellationToken: cancellationToken
            );
        }

        var client = await _context.ClientProfiles
            .FirstOrDefaultAsync(c => c.Id == request.ClientProfileId && !c.IsDeleted, cancellationToken);
        if (client == null)
        {
            throw new KeyNotFoundException("Client profile not found.");
        }

        var normalizedEmail = request.Email.Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(normalizedEmail))
        {
            throw new ArgumentException("Client portal login email is required.");
        }

        var existingUser = await _context.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == normalizedEmail, cancellationToken);

        EmployeeUser portalUser;
        if (existingUser != null)
        {
            if (existingUser.UserType != UserType.ClientPortal)
            {
                throw new InvalidOperationException("Email is already used by an internal staff account.");
            }
            portalUser = existingUser;
            if (!string.IsNullOrWhiteSpace(request.Password))
            {
                var (ok, err) = PasswordValidator.ValidatePassword(request.Password);
                if (!ok) throw new ArgumentException(err);
                var (hash, salt) = _passwordHasher.HashPassword(request.Password);
                portalUser.PasswordHash = hash;
                portalUser.PasswordSalt = salt;
            }
            portalUser.UnlockUser();
        }
        else
        {
            var (ok, err) = PasswordValidator.ValidatePassword(request.Password);
            if (!ok) throw new ArgumentException(err);

            var (hash, salt) = _passwordHasher.HashPassword(request.Password);
            var fullName = string.IsNullOrWhiteSpace(request.FullName) ? client.Name : request.FullName.Trim();
            var parts = fullName.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            var initials = parts.Length > 1
                ? $"{parts[0][0]}{parts[1][0]}".ToUpperInvariant()
                : fullName.Substring(0, Math.Min(2, fullName.Length)).ToUpperInvariant();

            portalUser = new EmployeeUser
            {
                EmployeeCode = client.ClientCode ?? $"CLT-{Random.Shared.Next(1000, 9999)}",
                FullName = fullName,
                Initials = initials,
                Email = normalizedEmail,
                Department = "External Client",
                UserType = UserType.ClientPortal,
                Role = UserRole.EmployeeRequester, // Never granted internal permissions because UserType == ClientPortal
                AccountStatus = AccountStatus.Active,
                Scope = UserScope.BusinessUnit,
                BusinessUnitId = client.BusinessUnitId,
                PasswordHash = hash,
                PasswordSalt = salt,
                IsLocked = false,
                PinResetDue = false,
                ActivatedByUserId = request.ActorUserId,
                ActivatedAt = DateTime.UtcNow,
                CreatedAt = DateTime.UtcNow
            };
            await _context.Users.AddAsync(portalUser, cancellationToken);
        }

        client.PortalUserId = portalUser.Id;
        client.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "CLIENT_PORTAL_ACCESS_ENABLED",
            category: "FINANCE_SECURITY",
            resource: "ClientProfile",
            resourceId: client.Id.ToString(),
            actorUserId: request.ActorUserId,
            businessUnitId: client.BusinessUnitId,
            isSuccess: true,
            metadataJson: $"{{\"PortalUserId\":\"{portalUser.Id}\",\"Email\":\"{normalizedEmail}\"}}",
            cancellationToken: cancellationToken
        );

        return new EnableClientPortalAccessResult(
            client.Id,
            portalUser.Id,
            portalUser.Email,
            client.ClientCode ?? portalUser.EmployeeCode
        );
    }
}
