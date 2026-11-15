using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;

namespace Magique.Application.Features.Audit.Queries;

public record AuditIntegrityResultDto(
    bool IsTamperFree,
    int VerifiedRecordsCount,
    long? CorruptedSequenceNumber,
    string? CorruptedAction,
    string? Details,
    string? ChainHeadHash
);

public record VerifyAuditLedgerQuery : IRequest<AuditIntegrityResultDto>;

public class VerifyAuditLedgerQueryHandler : IRequestHandler<VerifyAuditLedgerQuery, AuditIntegrityResultDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public VerifyAuditLedgerQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<AuditIntegrityResultDto> Handle(VerifyAuditLedgerQuery request, CancellationToken cancellationToken)
    {
        var logs = await _dbContext.SecurityAuditLogs
            .OrderBy(a => a.SequenceNumber)
            .ToListAsync(cancellationToken);

        if (logs.Count == 0)
        {
            return new AuditIntegrityResultDto(
                IsTamperFree: true,
                VerifiedRecordsCount: 0,
                CorruptedSequenceNumber: null,
                CorruptedAction: null,
                Details: "Audit ledger is currently empty. Genesis state intact.",
                ChainHeadHash: SecurityAuditLog.GenesisHash
            );
        }

        string expectedPreviousHash = SecurityAuditLog.GenesisHash;

        for (int i = 0; i < logs.Count; i++)
        {
            var log = logs[i];

            // 1. Verify PreviousHash continuity
            if (log.PreviousHash != expectedPreviousHash)
            {
                return new AuditIntegrityResultDto(
                    IsTamperFree: false,
                    VerifiedRecordsCount: i,
                    CorruptedSequenceNumber: log.SequenceNumber,
                    CorruptedAction: log.Action,
                    Details: $"PreviousHash chain broken at sequence {log.SequenceNumber}. Expected {expectedPreviousHash}, found {log.PreviousHash}.",
                    ChainHeadHash: null
                );
            }

            // 2. Re-compute CurrentHash from raw record fields
            string recomputedHash = SecurityAuditLog.ComputeHash(
                log.SequenceNumber,
                log.PreviousHash,
                log.Timestamp,
                log.Action,
                log.Category,
                log.ActorEmployeeCode,
                log.Resource,
                log.ResourceId,
                log.IsSuccess,
                log.MetadataJson
            );

            if (log.CurrentHash != recomputedHash)
            {
                return new AuditIntegrityResultDto(
                    IsTamperFree: false,
                    VerifiedRecordsCount: i,
                    CorruptedSequenceNumber: log.SequenceNumber,
                    CorruptedAction: log.Action,
                    Details: $"Cryptographic hash mismatch at sequence {log.SequenceNumber} ({log.Action}). The record content has been altered or tampered with!",
                    ChainHeadHash: null
                );
            }

            expectedPreviousHash = log.CurrentHash;
        }

        return new AuditIntegrityResultDto(
            IsTamperFree: true,
            VerifiedRecordsCount: logs.Count,
            CorruptedSequenceNumber: null,
            CorruptedAction: null,
            Details: "All cryptographic hash chain links verified. Tamper-evident ledger integrity 100% intact.",
            ChainHeadHash: expectedPreviousHash
        );
    }
}
