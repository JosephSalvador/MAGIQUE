using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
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

internal static class ClientQueryHelper
{
    public static IQueryable<ClientProfile> FilterClients(IMagiqueDbContext dbContext, string? search)
    {
        var query = dbContext.ClientProfiles.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = search.Trim().ToLower();
            query = query.Where(c =>
                c.Name.ToLower().Contains(term) ||
                (c.TinNumber != null && c.TinNumber.ToLower().Contains(term)) ||
                (c.Email != null && c.Email.ToLower().Contains(term)));
        }

        return query;
    }

    public static ClientSummaryDto MapSummary(ClientProfile c) => new(
        c.Id, c.Name, c.TinNumber, c.VrnNumber, c.BillingAddress, c.Email, c.Phone, c.MaxCreditLimit, c.CreatedAt);
}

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
        var clients = await ClientQueryHelper
            .FilterClients(_dbContext, request.Search)
            .OrderBy(c => c.Name)
            .ToListAsync(cancellationToken);

        return clients.Select(ClientQueryHelper.MapSummary).ToList();
    }
}

public record GetPagedClientsQuery(
    int Page = 1,
    int PageSize = 20,
    string? Search = null,
    string? SortBy = null,
    string? SortDir = "asc"
) : IRequest<PagedResult<ClientSummaryDto>>;

public class GetPagedClientsQueryHandler : IRequestHandler<GetPagedClientsQuery, PagedResult<ClientSummaryDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetPagedClientsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<PagedResult<ClientSummaryDto>> Handle(GetPagedClientsQuery request, CancellationToken cancellationToken)
    {
        var desc = string.Equals(request.SortDir, "desc", StringComparison.OrdinalIgnoreCase);
        var query = ClientQueryHelper.FilterClients(_dbContext, request.Search);

        query = (request.SortBy?.Trim().ToLowerInvariant()) switch
        {
            "createdat" => desc ? query.OrderByDescending(c => c.CreatedAt) : query.OrderBy(c => c.CreatedAt),
            "creditlimit" => desc ? query.OrderByDescending(c => c.MaxCreditLimit) : query.OrderBy(c => c.MaxCreditLimit),
            _ => desc ? query.OrderByDescending(c => c.Name) : query.OrderBy(c => c.Name),
        };

        return await query.ToPagedResultAsync(request.Page, request.PageSize, ClientQueryHelper.MapSummary, cancellationToken);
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

public record UpdateClientProfileCommand(
    Guid ClientId,
    string Name,
    string? TinNumber,
    string? VrnNumber,
    string? BillingAddress,
    string? Email,
    string? PhoneNumber,
    decimal? MaxCreditLimit,
    Guid ActorUserId
) : IRequest<ClientSummaryDto>;

public class UpdateClientProfileCommandHandler : IRequestHandler<UpdateClientProfileCommand, ClientSummaryDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateClientProfileCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<ClientSummaryDto> Handle(UpdateClientProfileCommand request, CancellationToken cancellationToken)
    {
        var client = await _dbContext.ClientProfiles.FirstOrDefaultAsync(c => c.Id == request.ClientId, cancellationToken);
        if (client == null) throw new KeyNotFoundException($"Client with ID '{request.ClientId}' not found.");

        client.Name = request.Name.Trim();
        client.TinNumber = request.TinNumber?.Trim();
        client.VrnNumber = request.VrnNumber?.Trim();
        client.BillingAddress = request.BillingAddress?.Trim() ?? string.Empty;
        client.Email = request.Email?.Trim().ToLowerInvariant();
        client.Phone = request.PhoneNumber?.Trim();
        client.MaxCreditLimit = request.MaxCreditLimit;
        client.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "CLIENT_PROFILE_UPDATED",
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
