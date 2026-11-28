using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;

namespace Magique.Application.Features.Clients;

public record ClientSummaryDto(
    Guid Id,
    string Name,
    string? TinNumber,
    string? VrnNumber,
    string? BillingAddress,
    string? Email,
    string? PhoneNumber,
    decimal? MaxCreditLimit,
    DateTime CreatedAt
);

public record GetClientsQuery(string? Search = null) : IRequest<List<ClientSummaryDto>>;

public class GetClientsQueryHandler : IRequestHandler<GetClientsQuery, List<ClientSummaryDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetClientsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<ClientSummaryDto>> Handle(GetClientsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.ClientProfiles.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var term = request.Search.Trim().ToLower();
            query = query.Where(c =>
                c.Name.ToLower().Contains(term) ||
                (c.TinNumber != null && c.TinNumber.ToLower().Contains(term)) ||
                (c.Email != null && c.Email.ToLower().Contains(term)));
        }

        return await query
            .OrderBy(c => c.Name)
            .Select(c => new ClientSummaryDto(
                c.Id, c.Name, c.TinNumber, c.VrnNumber, c.BillingAddress, c.Email, c.Phone, c.MaxCreditLimit, c.CreatedAt))
            .ToListAsync(cancellationToken);
    }
}

public record CreateClientProfileCommand(
    string Name,
    string? TinNumber,
    string? VrnNumber,
    string? BillingAddress,
    string? Email,
    string? PhoneNumber,
    decimal? MaxCreditLimit,
    Guid ActorUserId
) : IRequest<ClientSummaryDto>;

public class CreateClientProfileCommandHandler : IRequestHandler<CreateClientProfileCommand, ClientSummaryDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public CreateClientProfileCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<ClientSummaryDto> Handle(CreateClientProfileCommand request, CancellationToken cancellationToken)
    {
        var client = new ClientProfile
        {
            Name = request.Name.Trim(),
            TinNumber = request.TinNumber?.Trim(),
            VrnNumber = request.VrnNumber?.Trim(),
            BillingAddress = request.BillingAddress?.Trim() ?? string.Empty,
            Email = request.Email?.Trim().ToLowerInvariant(),
            Phone = request.PhoneNumber?.Trim(),
            MaxCreditLimit = request.MaxCreditLimit
        };

        await _dbContext.ClientProfiles.AddAsync(client, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "CLIENT_PROFILE_CREATED",
            category: "FINANCE",
            resource: "ClientProfile",
            resourceId: client.Id.ToString(),
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"ClientName\":\"{client.Name}\",\"TIN\":\"{client.TinNumber ?? ""}\"}}",
            cancellationToken: cancellationToken);

        return new ClientSummaryDto(
            client.Id, client.Name, client.TinNumber, client.VrnNumber, client.BillingAddress,
            client.Email, client.Phone, client.MaxCreditLimit, client.CreatedAt);
    }
}
