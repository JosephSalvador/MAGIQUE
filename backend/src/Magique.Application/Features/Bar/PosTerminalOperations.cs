using System.Security.Cryptography;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Bar;

public record PosTerminalDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    Guid? BarStationId,
    string TerminalCode,
    string Name,
    bool IsPaired,
    bool IsActive,
    string? PairingCode,
    DateTime? PairingCodeExpiresAt,
    DateTime? PairedAt,
    DateTime? LastSeenAt
);

public record PosTerminalPairingResultDto(
    Guid TerminalId,
    Guid BusinessUnitId,
    string BusinessUnitName,
    Guid? BarStationId,
    string TerminalCode,
    string Name,
    string DeviceToken
);

public record GetPosTerminalsQuery(Guid BusinessUnitId) : IRequest<List<PosTerminalDto>>;

public class GetPosTerminalsQueryHandler : IRequestHandler<GetPosTerminalsQuery, List<PosTerminalDto>>
{
    private readonly IMagiqueDbContext _db;
    public GetPosTerminalsQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<PosTerminalDto>> Handle(GetPosTerminalsQuery request, CancellationToken ct)
    {
        var bu = await _db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, ct);
        var buName = bu?.Name ?? "Venue";
        var list = await _db.PosTerminals
            .AsNoTracking()
            .Where(t => t.BusinessUnitId == request.BusinessUnitId)
            .OrderByDescending(t => t.CreatedAt)
            .ToListAsync(ct);

        return list.Select(t => new PosTerminalDto(
            t.Id, t.BusinessUnitId, buName, t.BarStationId, t.TerminalCode, t.Name,
            t.IsPaired, t.IsActive,
            t.IsPaired ? null : t.PairingCode,
            t.IsPaired ? null : t.PairingCodeExpiresAt,
            t.PairedAt, t.LastSeenAt
        )).ToList();
    }
}

public record CreatePosTerminalPairingCodeCommand(
    Guid BusinessUnitId,
    string Name,
    Guid? BarStationId,
    Guid ActorUserId
) : IRequest<PosTerminalDto>;

public class CreatePosTerminalPairingCodeCommandHandler : IRequestHandler<CreatePosTerminalPairingCodeCommand, PosTerminalDto>
{
    private readonly IMagiqueDbContext _db;
    public CreatePosTerminalPairingCodeCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<PosTerminalDto> Handle(CreatePosTerminalPairingCodeCommand request, CancellationToken ct)
    {
        var bu = await _db.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId && b.IsActive && !b.IsDeleted, ct)
            ?? throw new KeyNotFoundException("Target venue / business unit not found.");

        if (!bu.HasModule(AppModule.BarInventory))
            throw new InvalidOperationException($"Bar & POS module is not enabled for '{bu.Name}'.");

        var count = await _db.PosTerminals.CountAsync(t => t.BusinessUnitId == request.BusinessUnitId, ct);
        var code = $"{bu.Code}-POS-{count + 1:00}";
        var pairingCode = RandomNumberGenerator.GetInt32(100000, 999999).ToString();
        var deviceToken = Convert.ToHexString(RandomNumberGenerator.GetBytes(32)).ToLowerInvariant();

        var terminal = new PosTerminal
        {
            BusinessUnitId = bu.Id,
            BarStationId = request.BarStationId,
            TerminalCode = code,
            Name = string.IsNullOrWhiteSpace(request.Name) ? $"POS Terminal {count + 1}" : request.Name.Trim(),
            DeviceToken = deviceToken,
            PairingCode = pairingCode,
            PairingCodeExpiresAt = DateTime.UtcNow.AddMinutes(15),
            IsPaired = false,
            IsActive = true,
            RegisteredByUserId = request.ActorUserId,
            CreatedAt = DateTime.UtcNow
        };

        await _db.PosTerminals.AddAsync(terminal, ct);
        await _db.SaveChangesAsync(ct);

        return new PosTerminalDto(
            terminal.Id, terminal.BusinessUnitId, bu.Name, terminal.BarStationId,
            terminal.TerminalCode, terminal.Name, terminal.IsPaired, terminal.IsActive,
            terminal.PairingCode, terminal.PairingCodeExpiresAt, terminal.PairedAt, terminal.LastSeenAt
        );
    }
}

public record RedeemPosTerminalPairingCodeCommand(string PairingCode) : IRequest<PosTerminalPairingResultDto>;

public class RedeemPosTerminalPairingCodeCommandHandler : IRequestHandler<RedeemPosTerminalPairingCodeCommand, PosTerminalPairingResultDto>
{
    private readonly IMagiqueDbContext _db;
    public RedeemPosTerminalPairingCodeCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<PosTerminalPairingResultDto> Handle(RedeemPosTerminalPairingCodeCommand request, CancellationToken ct)
    {
        var clean = (request.PairingCode ?? string.Empty).Trim();
        if (clean.Length != 6)
            throw new ArgumentException("A valid 6-digit pairing code is required.");

        var terminal = await _db.PosTerminals
            .FirstOrDefaultAsync(t => t.PairingCode == clean && t.IsActive && !t.IsPaired, ct)
            ?? throw new UnauthorizedAccessException("Invalid or already used pairing code.");

        if (terminal.PairingCodeExpiresAt.HasValue && terminal.PairingCodeExpiresAt.Value < DateTime.UtcNow)
            throw new UnauthorizedAccessException("Pairing code has expired. Generate a new code from the Web Portal.");

        var bu = await _db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == terminal.BusinessUnitId, ct)
            ?? throw new InvalidOperationException("Associated venue no longer exists.");

        if (!bu.HasModule(AppModule.BarInventory))
            throw new InvalidOperationException($"Bar & POS module is not enabled for '{bu.Name}'.");

        terminal.IsPaired = true;
        terminal.PairingCode = null;
        terminal.PairingCodeExpiresAt = null;
        terminal.PairedAt = DateTime.UtcNow;
        terminal.LastSeenAt = DateTime.UtcNow;

        await _db.SaveChangesAsync(ct);

        return new PosTerminalPairingResultDto(
            terminal.Id, terminal.BusinessUnitId, bu.Name, terminal.BarStationId,
            terminal.TerminalCode, terminal.Name, terminal.DeviceToken
        );
    }
}

public record RegisterPosTerminalDirectCommand(
    Guid BusinessUnitId,
    string? Name,
    Guid? BarStationId,
    Guid ActorUserId
) : IRequest<PosTerminalPairingResultDto>;

public class RegisterPosTerminalDirectCommandHandler : IRequestHandler<RegisterPosTerminalDirectCommand, PosTerminalPairingResultDto>
{
    private readonly IMagiqueDbContext _db;
    public RegisterPosTerminalDirectCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<PosTerminalPairingResultDto> Handle(RegisterPosTerminalDirectCommand request, CancellationToken ct)
    {
        var user = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct)
            ?? throw new UnauthorizedAccessException("Authenticated user not found.");

        var bu = await _db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId && b.IsActive && !b.IsDeleted, ct)
            ?? throw new KeyNotFoundException("Target bar/venue not found.");

        if (!bu.HasModule(AppModule.BarInventory))
            throw new InvalidOperationException($"Bar & POS module is not enabled for '{bu.Name}'.");

        bool allowed = user.Scope == UserScope.Global
            || (user.Scope == UserScope.Category && string.Equals(user.AssignedCategory, bu.Category, StringComparison.OrdinalIgnoreCase))
            || user.GetAllBusinessUnitIds().Contains(bu.Id);

        if (!allowed)
            throw new UnauthorizedAccessException($"Access denied: you are not assigned to '{bu.Name}'.");

        var count = await _db.PosTerminals.CountAsync(t => t.BusinessUnitId == bu.Id, ct);
        var terminal = new PosTerminal
        {
            BusinessUnitId = bu.Id,
            BarStationId = request.BarStationId,
            TerminalCode = $"{bu.Code}-POS-{count + 1:00}",
            Name = string.IsNullOrWhiteSpace(request.Name) ? $"{bu.Name} POS {count + 1}" : request.Name.Trim(),
            DeviceToken = Convert.ToHexString(RandomNumberGenerator.GetBytes(32)).ToLowerInvariant(),
            IsPaired = true,
            IsActive = true,
            RegisteredByUserId = user.Id,
            PairedAt = DateTime.UtcNow,
            LastSeenAt = DateTime.UtcNow,
            CreatedAt = DateTime.UtcNow
        };

        await _db.PosTerminals.AddAsync(terminal, ct);
        await _db.SaveChangesAsync(ct);

        return new PosTerminalPairingResultDto(
            terminal.Id, terminal.BusinessUnitId, bu.Name, terminal.BarStationId,
            terminal.TerminalCode, terminal.Name, terminal.DeviceToken
        );
    }
}

public record RevokePosTerminalCommand(Guid TerminalId, Guid ActorUserId) : IRequest<bool>;

public class RevokePosTerminalCommandHandler : IRequestHandler<RevokePosTerminalCommand, bool>
{
    private readonly IMagiqueDbContext _db;
    public RevokePosTerminalCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<bool> Handle(RevokePosTerminalCommand request, CancellationToken ct)
    {
        var terminal = await _db.PosTerminals.FirstOrDefaultAsync(t => t.Id == request.TerminalId, ct);
        if (terminal == null) return false;
        terminal.IsActive = false;
        terminal.PairingCode = null;
        await _db.SaveChangesAsync(ct);
        return true;
    }
}
