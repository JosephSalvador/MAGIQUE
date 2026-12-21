using System.Security.Cryptography;
using Magique.Domain.Entities;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;

namespace Magique.Infrastructure.Sync;

/// <summary>
/// Manages resumable chunked attachment transfers between OfficeNode and OnlineHub
/// with offset validation, SHA-256 verification, and atomic rename upon completion.
/// </summary>
public sealed class SyncAttachmentService
{
    private readonly MagiqueDbContext _db;
    private readonly string _privateRoot;
    private readonly string _uploadsRoot;

    public SyncAttachmentService(MagiqueDbContext db, IConfiguration configuration)
    {
        _db = db;
        _privateRoot = Path.GetFullPath(configuration["PrivateFiles:Root"] ?? Path.Combine(AppContext.BaseDirectory, "private-files"));
        _uploadsRoot = Path.GetFullPath(configuration["Sync:UploadsRoot"] ?? Path.Combine(AppContext.BaseDirectory, "wwwroot", "uploads"));
    }

    public string ResolveSafePath(string storageArea, string storageKey)
    {
        if (string.IsNullOrWhiteSpace(storageKey) || storageKey.Contains("..") || storageKey.StartsWith('/') || storageKey.StartsWith('\\'))
            throw new ArgumentException("Invalid storage key.");

        var normalizedKey = storageKey.Replace('\\', '/');
        var root = string.Equals(storageArea, "Uploads", StringComparison.OrdinalIgnoreCase) ? _uploadsRoot : _privateRoot;
        var full = Path.GetFullPath(Path.Combine(root, normalizedKey.Replace('/', Path.DirectorySeparatorChar)));
        if (!full.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
            throw new UnauthorizedAccessException("Storage key escapes root directory.");
        return full;
    }

    public async Task<SyncAttachmentTransfer> RegisterTransferAsync(
        string storageKey,
        string storageArea,
        Guid businessUnitId,
        string sha256Hash,
        string contentType,
        long totalBytes,
        string direction,
        CancellationToken ct)
    {
        var existing = await _db.SyncAttachmentTransfers
            .FirstOrDefaultAsync(x => x.StorageKey == storageKey && x.Direction == direction, ct);
        if (existing != null) return existing;

        var transfer = new SyncAttachmentTransfer
        {
            StorageKey = storageKey,
            StorageArea = storageArea,
            BusinessUnitId = businessUnitId,
            Sha256Hash = sha256Hash.ToLowerInvariant(),
            ContentType = string.IsNullOrWhiteSpace(contentType) ? "application/octet-stream" : contentType,
            TotalBytes = totalBytes,
            Direction = direction,
            TransferredBytes = 0,
            Status = "Pending"
        };
        _db.SyncAttachmentTransfers.Add(transfer);
        await _db.SaveChangesAsync(ct);
        return transfer;
    }

    public async Task<SyncAttachmentTransfer> WriteChunkAsync(
        Guid transferId,
        long offset,
        byte[] chunk,
        CancellationToken ct)
    {
        var transfer = await _db.SyncAttachmentTransfers.FirstOrDefaultAsync(x => x.Id == transferId, ct)
            ?? throw new KeyNotFoundException("Attachment transfer not found.");

        if (transfer.Status == "Completed")
            return transfer;

        var finalPath = ResolveSafePath(transfer.StorageArea, transfer.StorageKey);
        var partPath = finalPath + ".part";
        Directory.CreateDirectory(Path.GetDirectoryName(finalPath)!);

        var currentLen = File.Exists(partPath) ? new FileInfo(partPath).Length : 0L;
        if (offset != currentLen)
            throw new InvalidOperationException($"Offset mismatch. Expected {currentLen}, received {offset}.");

        await using (var fs = new FileStream(partPath, FileMode.OpenOrCreate, FileAccess.Write, FileShare.None))
        {
            fs.Seek(offset, SeekOrigin.Begin);
            await fs.WriteAsync(chunk, ct);
            await fs.FlushAsync(ct);
        }

        var newLen = offset + chunk.Length;
        transfer.TransferredBytes = newLen;
        transfer.UpdatedAtUtc = DateTime.UtcNow;

        if (newLen >= transfer.TotalBytes)
        {
            var computedHash = await ComputeSha256Async(partPath, ct);
            if (!string.Equals(computedHash, transfer.Sha256Hash, StringComparison.OrdinalIgnoreCase))
            {
                File.Delete(partPath);
                transfer.TransferredBytes = 0;
                transfer.Status = "Failed";
                transfer.LastError = $"SHA-256 mismatch (expected {transfer.Sha256Hash}, got {computedHash}).";
                await _db.SaveChangesAsync(ct);
                throw new InvalidDataException(transfer.LastError);
            }

            if (File.Exists(finalPath)) File.Delete(finalPath);
            File.Move(partPath, finalPath);
            transfer.Status = "Completed";
            transfer.CompletedAtUtc = DateTime.UtcNow;
            transfer.LastError = null;
        }
        else
        {
            transfer.Status = "InProgress";
        }

        await _db.SaveChangesAsync(ct);
        return transfer;
    }

    public async Task<byte[]> ReadChunkAsync(Guid transferId, long offset, int length, CancellationToken ct)
    {
        var transfer = await _db.SyncAttachmentTransfers.AsNoTracking().FirstOrDefaultAsync(x => x.Id == transferId, ct)
            ?? throw new KeyNotFoundException("Attachment transfer not found.");

        var fullPath = ResolveSafePath(transfer.StorageArea, transfer.StorageKey);
        if (!File.Exists(fullPath))
            throw new FileNotFoundException("Attachment file missing on server.", transfer.StorageKey);

        var safeLength = Math.Clamp(length, 1, 2 * 1024 * 1024);
        await using var fs = new FileStream(fullPath, FileMode.Open, FileAccess.Read, FileShare.Read);
        if (offset < 0 || offset > fs.Length)
            throw new ArgumentOutOfRangeException(nameof(offset));

        fs.Seek(offset, SeekOrigin.Begin);
        var buffer = new byte[Math.Min(safeLength, (int)(fs.Length - offset))];
        var totalRead = 0;
        while (totalRead < buffer.Length)
        {
            var read = await fs.ReadAsync(buffer.AsMemory(totalRead, buffer.Length - totalRead), ct);
            if (read == 0) break;
            totalRead += read;
        }
        return totalRead == buffer.Length ? buffer : buffer[..totalRead];
    }

    public static async Task<string> ComputeSha256Async(string filePath, CancellationToken ct)
    {
        await using var fs = File.OpenRead(filePath);
        var hash = await SHA256.HashDataAsync(fs, ct);
        return Convert.ToHexString(hash).ToLowerInvariant();
    }
}
