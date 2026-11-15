using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Audit.Queries;
using Magique.Domain.Entities;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class AuditLedgerIntegrityTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Audit_Logs_Form_Cryptographic_Hash_Chain_And_Pass_Integrity_Verification()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        // Act: Generate 3 consecutive audit entries
        await auditService.LogAsync("LOGIN_SUCCESS", "AUTH", "User", "USER-001");
        await auditService.LogAsync("STAFF_ACTIVATED", "IAM", "User", "USER-002");
        await auditService.LogAsync("CHECKOUT_HANDSHAKE", "ASSETS", "AssetItem", "AST-CAM-0048");

        var logs = await context.SecurityAuditLogs.OrderBy(l => l.SequenceNumber).ToListAsync();
        Assert.Equal(3, logs.Count);

        // Assert: Cryptographic Continuity
        Assert.Equal(SecurityAuditLog.GenesisHash, logs[0].PreviousHash);
        Assert.Equal(logs[0].CurrentHash, logs[1].PreviousHash);
        Assert.Equal(logs[1].CurrentHash, logs[2].PreviousHash);

        // Verify with Query Handler
        var verifyHandler = new VerifyAuditLedgerQueryHandler(context);
        var result = await verifyHandler.Handle(new VerifyAuditLedgerQuery(), CancellationToken.None);

        Assert.True(result.IsTamperFree);
        Assert.Equal(3, result.VerifiedRecordsCount);
        Assert.Null(result.CorruptedSequenceNumber);
        Assert.Equal(logs[2].CurrentHash, result.ChainHeadHash);
    }

    [Fact]
    public async Task Tampering_With_Audit_Record_Is_Mathematically_Detected()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        await auditService.LogAsync("LOGIN_SUCCESS", "AUTH", "User", "USER-001");
        await auditService.LogAsync("STAFF_ACTIVATED", "IAM", "User", "USER-002");
        await auditService.LogAsync("CHECKOUT_HANDSHAKE", "ASSETS", "AssetItem", "AST-CAM-0048");

        // Act: Attacker tampers directly with record #2 in the database to disguise illicit action
        var recordToTamper = await context.SecurityAuditLogs.FirstAsync(l => l.SequenceNumber == 2);
        recordToTamper.Action = "BENIGN_AUDIT_ACTION_TAMPERED";
        await context.SaveChangesAsync();

        // Assert: Integrity check detects the forgery
        var verifyHandler = new VerifyAuditLedgerQueryHandler(context);
        var result = await verifyHandler.Handle(new VerifyAuditLedgerQuery(), CancellationToken.None);

        Assert.False(result.IsTamperFree);
        Assert.Equal(2, result.CorruptedSequenceNumber);
        Assert.Contains("tampered", result.Details!.ToLower());
    }
}
