using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Magique.Application.Common.Sync;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Sync;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace Magique.Application.Tests;

public class TwoWaySyncTests
{
    private static MagiqueDbContext CreateDb(string name, SyncOptions? options = null)
    {
        var opts = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(name);
        if (options != null)
        {
            opts.AddInterceptors(new SyncOutboxSaveChangesInterceptor(options));
        }
        return new MagiqueDbContext(opts.Options);
    }

    [Fact]
    public async Task Outbox_CapturesInsertUpdateTombstone_AndSuppressesDuringRemoteApply()
    {
        var syncOpts = new SyncOptions { Enabled = true, NodeId = "office-1", NodeRole = SyncNodeRoles.OfficeNode };
        await using var db = CreateDb(nameof(Outbox_CapturesInsertUpdateTombstone_AndSuppressesDuringRemoteApply), syncOpts);

        var bu = new BusinessUnit { Code = "MQ-TST", Name = "Test Venue", Category = "HospitalityBar" };
        db.BusinessUnits.Add(bu);
        await db.SaveChangesAsync();

        var product = new BarProduct
        {
            BusinessUnitId = bu.Id,
            Code = "TST-001",
            Name = "Test Beer",
            PriceTzs = 5000m,
            MainStoreUnits = 10,
            FrontBarUnits = 5
        };
        db.BarProducts.Add(product);
        await db.SaveChangesAsync();

        product.MainStoreUnits = 8;
        await db.SaveChangesAsync();

        db.BarProducts.Remove(product);
        await db.SaveChangesAsync();

        var events = await db.SyncOutboxEvents.OrderBy(e => e.SequenceNumber).ToListAsync();
        Assert.Equal(4, events.Count); // BU Insert + Product Insert + Product Update + Product Tombstone
        Assert.Equal(SyncOperations.Insert, events[1].Operation);
        Assert.Equal(SyncOperations.Update, events[2].Operation);
        Assert.Contains("\"DeltaMainStoreUnits\":-2", events[2].DeltaJson);
        Assert.Equal(SyncOperations.Tombstone, events[3].Operation);

        // Loop prevention: changes inside SyncSuppressionContext MUST NOT emit outbox events.
        using (SyncSuppressionContext.Enter("online-hub"))
        {
            db.BarProducts.Add(new BarProduct { BusinessUnitId = bu.Id, Code = "TST-002", Name = "Remote Beer", PriceTzs = 4000m });
            await db.SaveChangesAsync();
        }
        Assert.Equal(4, await db.SyncOutboxEvents.CountAsync());
    }

    [Fact]
    public void HmacAuth_ValidatesSignature_RejectsTamperingAndExpiredTimestamp()
    {
        var secret = SyncNodeAuth.GenerateNodeSecret();
        var node = new SyncNode
        {
            NodeId = "desktop-f0o5js3",
            DisplayName = "Office Server",
            SigningSecret = secret,
            SecretHash = SyncNodeAuth.HashSecret(secret),
            IsActive = true
        };
        var body = Encoding.UTF8.GetBytes("{\"events\":[]}");
        var now = DateTime.UtcNow;
        var ts = now.ToString("O");
        var sig = SyncNodeAuth.ComputeSignature(secret, ts, "POST", "/api/v1/sync/push", body);

        Assert.True(SyncNodeAuth.VerifyRequest(node, ts, sig, "POST", "/api/v1/sync/push", body, now, out _));

        // Tampered body must fail
        var tampered = Encoding.UTF8.GetBytes("{\"events\":[1]}");
        Assert.False(SyncNodeAuth.VerifyRequest(node, ts, sig, "POST", "/api/v1/sync/push", tampered, now, out _));

        // Expired timestamp (>5 min skew) must fail
        var expiredTs = now.AddMinutes(-10).ToString("O");
        var expiredSig = SyncNodeAuth.ComputeSignature(secret, expiredTs, "POST", "/api/v1/sync/push", body);
        Assert.False(SyncNodeAuth.VerifyRequest(node, expiredTs, expiredSig, "POST", "/api/v1/sync/push", body, now, out _));

        // Revoked node must fail
        node.RevokedAtUtc = now;
        Assert.False(SyncNodeAuth.VerifyRequest(node, ts, sig, "POST", "/api/v1/sync/push", body, now, out _));
    }

    [Fact]
    public async Task StockDelta_ReconcilesCommutatively_AndIgnoresDuplicateEventId()
    {
        var buId = Guid.NewGuid();
        var stationId = Guid.NewGuid();
        var productId = Guid.NewGuid();
        var balanceId = Guid.NewGuid();

        var hubOpts = new SyncOptions { Enabled = true, NodeId = "online-hub", NodeRole = SyncNodeRoles.OnlineHub };
        await using var hubDb = CreateDb(nameof(StockDelta_ReconcilesCommutatively_AndIgnoresDuplicateEventId), hubOpts);
        hubDb.BusinessUnits.Add(new BusinessUnit { Id = buId, Code = "MQ-SYNC", Name = "Sync Venue", Category = "HospitalityBar" });
        hubDb.BarStations.Add(new BarStation { Id = stationId, BusinessUnitId = buId, Code = "ST1", Name = "Main Bar" });
        hubDb.BarProducts.Add(new BarProduct { Id = productId, BusinessUnitId = buId, Code = "P1", Name = "Lager", PriceTzs = 5000m, MainStoreUnits = 100 });
        hubDb.StationStockBalances.Add(new StationStockBalance { Id = balanceId, BusinessUnitId = buId, BarStationId = stationId, BarProductId = productId, SealedUnits = 20 });
        await hubDb.SaveChangesAsync();

        // Simulate Portal GRN adding +10 sealed units locally on OnlineHub
        var localBal = await hubDb.StationStockBalances.FirstAsync(x => x.Id == balanceId);
        localBal.SealedUnits = 30;
        await hubDb.SaveChangesAsync();

        // Simulate concurrent OfficeNode sale deducting -2 sealed units (sending delta, NOT absolute snapshot!)
        var saleEventId = Guid.NewGuid();
        var saleEvent = new SyncEventDto(
            saleEventId,
            "office-1",
            1,
            buId,
            3,
            nameof(StationStockBalance),
            balanceId.ToString(),
            SyncOperations.Update,
            DateTime.UtcNow.Ticks,
            JsonSerializer.Serialize(new { Id = balanceId, BusinessUnitId = buId, BarStationId = stationId, BarProductId = productId, SealedUnits = 18, OpenFraction = 0m }),
            JsonSerializer.Serialize(new { DeltaSealedUnits = -2, DeltaOpenFraction = 0m, DeltaEmptyBottlesOnHand = 0 }),
            DateTime.UtcNow);

        var engine = new SyncApplyEngine(hubDb, hubOpts, NullLogger<SyncApplyEngine>.Instance);
        var first = await engine.ApplyEventAsync(saleEvent, "office-1", new HashSet<Guid> { buId });
        Assert.Equal(SyncInboxStatuses.Applied, first.Ack.Status);
        Assert.Equal(28, (await hubDb.StationStockBalances.FirstAsync(x => x.Id == balanceId)).SealedUnits);

        // Replay exact same EventId — must be DuplicateIgnored and MUST NOT deduct again!
        var duplicate = await engine.ApplyEventAsync(saleEvent, "office-1", new HashSet<Guid> { buId });
        Assert.Equal(SyncInboxStatuses.DuplicateIgnored, duplicate.Ack.Status);
        Assert.Equal(28, (await hubDb.StationStockBalances.FirstAsync(x => x.Id == balanceId)).SealedUnits);
    }

    [Fact]
    public async Task PortalPriceConflict_RetainsPortalPrice_PreservesHistoricalOrderItemPrice_AndAppliesStockDelta()
    {
        var buId = Guid.NewGuid();
        var productId = Guid.NewGuid();
        var orderId = Guid.NewGuid();
        var itemId = Guid.NewGuid();

        var hubOpts = new SyncOptions { Enabled = true, NodeId = "online-hub", NodeRole = SyncNodeRoles.OnlineHub };
        await using var hubDb = CreateDb(nameof(PortalPriceConflict_RetainsPortalPrice_PreservesHistoricalOrderItemPrice_AndAppliesStockDelta), hubOpts);
        hubDb.BusinessUnits.Add(new BusinessUnit { Id = buId, Code = "MQ-PRC", Name = "Price Venue", Category = "HospitalityBar" });
        hubDb.BarProducts.Add(new BarProduct
        {
            Id = productId,
            BusinessUnitId = buId,
            Code = "WHK-1",
            Name = "Whisky",
            PriceTzs = 12000m,
            MainStoreUnits = 10,
            UpdatedAt = DateTime.UtcNow
        });
        hubDb.BarOrders.Add(new BarOrder { Id = orderId, BusinessUnitId = buId, OrderNumber = "BAR-1", TotalAmountTzs = 10000m });
        hubDb.BarOrderItems.Add(new BarOrderItem { Id = itemId, BarOrderId = orderId, BarProductId = productId, ItemName = "Whisky", Quantity = 1, UnitPriceTzs = 10000m, LineTotalTzs = 10000m });
        await hubDb.SaveChangesAsync();

        var olderOfficeProductEvt = new SyncEventDto(
            Guid.NewGuid(), "office-1", 2, buId, 2, nameof(BarProduct), productId.ToString(),
            SyncOperations.Update, DateTime.UtcNow.AddMinutes(-5).Ticks,
            JsonSerializer.Serialize(new { Id = productId, BusinessUnitId = buId, PriceTzs = 10000m, MainStoreUnits = 9, UpdatedAt = DateTime.UtcNow.AddMinutes(-5).ToString("O") }),
            JsonSerializer.Serialize(new { DeltaMainStoreUnits = -1, DeltaFrontBarUnits = 0, DeltaOpenMl = 0 }),
            DateTime.UtcNow.AddMinutes(-5));

        var engine = new SyncApplyEngine(hubDb, hubOpts, NullLogger<SyncApplyEngine>.Instance);
        var res = await engine.ApplyEventAsync(olderOfficeProductEvt, "office-1", new HashSet<Guid> { buId });

        Assert.Equal(SyncInboxStatuses.ConflictResolved, res.Ack.Status);
        var updatedProduct = await hubDb.BarProducts.FirstAsync(x => x.Id == productId);
        Assert.Equal(12000m, updatedProduct.PriceTzs); // Portal price won!
        Assert.Equal(9, updatedProduct.MainStoreUnits); // Stock delta still applied!
        Assert.Single(await hubDb.SyncConflictRecords.ToListAsync());

        // Attempting to overwrite existing order item's historical price must preserve 10,000 TZS
        var itemUpdateEvt = new SyncEventDto(
            Guid.NewGuid(), "office-1", 3, buId, 3, nameof(BarOrderItem), itemId.ToString(),
            SyncOperations.Update, DateTime.UtcNow.Ticks,
            JsonSerializer.Serialize(new { Id = itemId, BarOrderId = orderId, BarProductId = productId, ItemName = "Whisky", Quantity = 1, UnitPriceTzs = 12000m, LineTotalTzs = 12000m }),
            null, DateTime.UtcNow);
        await engine.ApplyEventAsync(itemUpdateEvt, "office-1", new HashSet<Guid> { buId });
        Assert.Equal(10000m, (await hubDb.BarOrderItems.FirstAsync(x => x.Id == itemId)).UnitPriceTzs);
    }

    [Fact]
    public async Task UserRevocation_RevokesLocalRefreshTokens_AndTriggersBroadcastFlag()
    {
        var buId = Guid.NewGuid();
        var userId = Guid.NewGuid();
        var officeOpts = new SyncOptions { Enabled = true, NodeId = "office-1", NodeRole = SyncNodeRoles.OfficeNode };
        await using var officeDb = CreateDb(nameof(UserRevocation_RevokesLocalRefreshTokens_AndTriggersBroadcastFlag), officeOpts);

        officeDb.BusinessUnits.Add(new BusinessUnit { Id = buId, Code = "MQ-SEC", Name = "Sec Venue", Category = "HospitalityBar" });
        officeDb.Users.Add(new EmployeeUser
        {
            Id = userId, EmployeeCode = "EMP-9", FullName = "Waiter", Email = "w@test.local",
            BusinessUnitId = buId, AccountStatus = AccountStatus.Active, SecurityStamp = Guid.NewGuid()
        });
        officeDb.RefreshTokens.Add(new RefreshToken
        {
            Id = Guid.NewGuid(), UserId = userId, TokenHash = "hash-1",
            ExpiresAt = DateTime.UtcNow.AddDays(7), IsRevoked = false
        });
        await officeDb.SaveChangesAsync();

        var revokeEvt = new SyncEventDto(
            Guid.NewGuid(), "online-hub", 1, buId, 1, nameof(EmployeeUser), userId.ToString(),
            SyncOperations.Update, DateTime.UtcNow.Ticks,
            JsonSerializer.Serialize(new
            {
                Id = userId,
                BusinessUnitId = buId,
                EmployeeCode = "EMP-9",
                FullName = "Waiter",
                Email = "w@test.local",
                AccountStatus = nameof(AccountStatus.Deactivated),
                IsLocked = true,
                SecurityStamp = Guid.NewGuid()
            }),
            null, DateTime.UtcNow);

        var engine = new SyncApplyEngine(officeDb, officeOpts, NullLogger<SyncApplyEngine>.Instance);
        var res = await engine.ApplyEventAsync(revokeEvt, "online-hub", null);

        Assert.True(res.UserRevoked);
        Assert.Equal(userId, res.AffectedUserId);
        Assert.True((await officeDb.Users.FirstAsync(u => u.Id == userId)).IsLocked);
        Assert.True((await officeDb.RefreshTokens.FirstAsync(t => t.UserId == userId)).IsRevoked);
    }

    [Fact]
    public async Task ChunkedAttachmentTransfer_ResumesAndVerifiesSha256()
    {
        var tempRoot = Path.Combine(Path.GetTempPath(), "magique-att-test-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(tempRoot);
        try
        {
            var config = new ConfigurationBuilder()
                .AddInMemoryCollection(new Dictionary<string, string?> { ["PrivateFiles:Root"] = tempRoot })
                .Build();
            await using var db = CreateDb(nameof(ChunkedAttachmentTransfer_ResumesAndVerifiesSha256));
            var service = new SyncAttachmentService(db, config);

            var data = RandomNumberGenerator.GetBytes(300_000); // > 256 KB
            var sha = Convert.ToHexString(SHA256.HashData(data)).ToLowerInvariant();
            var buId = Guid.NewGuid();
            var key = $"{buId:N}/evidence.bin";

            var transfer = await service.RegisterTransferAsync(key, "PrivateFiles", buId, sha, "application/octet-stream", data.Length, "Upload", CancellationToken.None);

            // Chunk 1 (simulating interruption before chunk 2)
            var t1 = await service.WriteChunkAsync(transfer.Id, 0, data[..150_000], CancellationToken.None);
            Assert.Equal("InProgress", t1.Status);
            Assert.Equal(150_000, t1.TransferredBytes);

            // Resume with chunk 2
            var t2 = await service.WriteChunkAsync(transfer.Id, 150_000, data[150_000..], CancellationToken.None);
            Assert.Equal("Completed", t2.Status);
            Assert.Equal(data.Length, t2.TransferredBytes);

            var finalPath = service.ResolveSafePath("PrivateFiles", key);
            Assert.True(File.Exists(finalPath));
            Assert.Equal(data, await File.ReadAllBytesAsync(finalPath));
        }
        finally
        {
            Directory.Delete(tempRoot, recursive: true);
        }
    }

    [Fact]
    public async Task ScopeRejection_BlocksEventOutsideNodeAllowedBusinessUnits()
    {
        var allowedBu = Guid.NewGuid();
        var otherBu = Guid.NewGuid();
        var hubOpts = new SyncOptions { Enabled = true, NodeId = "online-hub", NodeRole = SyncNodeRoles.OnlineHub };
        await using var db = CreateDb(nameof(ScopeRejection_BlocksEventOutsideNodeAllowedBusinessUnits), hubOpts);
        var engine = new SyncApplyEngine(db, hubOpts, NullLogger<SyncApplyEngine>.Instance);

        var evt = new SyncEventDto(
            Guid.NewGuid(), "office-1", 1, otherBu, 3, nameof(BarProduct), Guid.NewGuid().ToString(),
            SyncOperations.Insert, DateTime.UtcNow.Ticks, "{}", null, DateTime.UtcNow);

        var res = await engine.ApplyEventAsync(evt, "office-1", new HashSet<Guid> { allowedBu });
        Assert.Equal(SyncInboxStatuses.Rejected, res.Ack.Status);
    }
}
