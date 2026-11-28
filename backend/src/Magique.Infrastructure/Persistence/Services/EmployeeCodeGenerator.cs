using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence.Services;

/// <summary>
/// Atomic, thread-safe identity & employee code generator backed by `identity_code_sequences`.
/// Reserves 0001–1000 for Founders, Board, Executives, and legacy seeded staff;
/// auto-assigned codes begin at 1001 (e.g. EMP-1001, CON-1001, EXT-1001, CLI-1001).
/// </summary>
public class EmployeeCodeGenerator : IEmployeeCodeGenerator
{
    private const int ReservedBandMax = 1000;
    private const int DefaultMinPadding = 4;

    private static readonly SemaphoreSlim ProcessLock = new(1, 1);

    private readonly IMagiqueDbContext _dbContext;

    public EmployeeCodeGenerator(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public string GetPrefixForUserType(UserType userType) => userType switch
    {
        UserType.Contractor => "CON",
        UserType.ExternalAuditor => "EXT",
        UserType.ClientPortal => "CLI",
        UserType.SystemAccount => "SYS",
        _ => "EMP"
    };

    public async Task<string> PreviewNextCodeAsync(UserType userType, CancellationToken cancellationToken = default)
    {
        var prefix = GetPrefixForUserType(userType);
        var seq = await _dbContext.IdentityCodeSequences
            .AsNoTracking()
            .FirstOrDefaultAsync(s => s.Prefix == prefix, cancellationToken);

        int nextVal = Math.Max(ReservedBandMax, seq?.CurrentValue ?? ReservedBandMax) + 1;
        int padding = seq?.MinPadding ?? DefaultMinPadding;
        return $"{prefix}-{nextVal.ToString().PadLeft(padding, '0')}";
    }

    public async Task<string> GenerateNextCodeAsync(UserType userType, CancellationToken cancellationToken = default)
    {
        var prefix = GetPrefixForUserType(userType);

        await ProcessLock.WaitAsync(cancellationToken);
        try
        {
            var seq = await _dbContext.IdentityCodeSequences
                .FirstOrDefaultAsync(s => s.Prefix == prefix, cancellationToken);

            if (seq == null)
            {
                seq = new IdentityCodeSequence
                {
                    Prefix = prefix,
                    CurrentValue = ReservedBandMax,
                    MinPadding = DefaultMinPadding,
                    UpdatedAt = DateTime.UtcNow
                };
                await _dbContext.IdentityCodeSequences.AddAsync(seq, cancellationToken);
            }

            if (seq.CurrentValue < ReservedBandMax)
            {
                seq.CurrentValue = ReservedBandMax;
            }

            string candidate;
            do
            {
                seq.CurrentValue++;
                candidate = $"{prefix}-{seq.CurrentValue.ToString().PadLeft(seq.MinPadding, '0')}";
            }
            while (await _dbContext.Users.AsNoTracking().AnyAsync(u => u.EmployeeCode == candidate, cancellationToken)
                   || await _dbContext.EmployeeProfiles.AsNoTracking().AnyAsync(p => p.EmployeeCode == candidate, cancellationToken));

            seq.UpdatedAt = DateTime.UtcNow;
            await _dbContext.SaveChangesAsync(cancellationToken);
            return candidate;
        }
        finally
        {
            ProcessLock.Release();
        }
    }
}
