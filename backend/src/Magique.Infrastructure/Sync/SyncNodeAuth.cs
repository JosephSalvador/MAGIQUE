using System.Security.Cryptography;
using System.Text;
using Magique.Domain.Entities;

namespace Magique.Infrastructure.Sync;

/// <summary>
/// Shared HMAC-SHA256 signing and verification helpers for server-to-server sync endpoints.
/// </summary>
public static class SyncNodeAuth
{
    public const string NodeIdHeader = "X-Magique-Node-Id";
    public const string TimestampHeader = "X-Magique-Timestamp";
    public const string SignatureHeader = "X-Magique-Signature";
    public static readonly TimeSpan MaxClockSkew = TimeSpan.FromMinutes(5);

    public static string GenerateNodeSecret()
    {
        var bytes = RandomNumberGenerator.GetBytes(32);
        return Convert.ToBase64String(bytes);
    }

    public static string HashSecret(string secret)
    {
        var bytes = SHA256.HashData(Encoding.UTF8.GetBytes(secret));
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }

    public static string ComputeSignature(string secret, string timestampIso, string method, string pathAndQuery, byte[] bodyBytes)
    {
        var bodyHash = Convert.ToHexString(SHA256.HashData(bodyBytes)).ToLowerInvariant();
        var canonical = $"{timestampIso}\n{method.ToUpperInvariant()}\n{pathAndQuery}\n{bodyHash}";
        var key = Encoding.UTF8.GetBytes(secret);
        var mac = HMACSHA256.HashData(key, Encoding.UTF8.GetBytes(canonical));
        return Convert.ToHexString(mac).ToLowerInvariant();
    }

    public static bool VerifyRequest(
        SyncNode? node,
        string? timestampHeader,
        string? signatureHeader,
        string method,
        string pathAndQuery,
        byte[] bodyBytes,
        DateTime utcNow,
        out string error)
    {
        if (node == null || !node.IsActive || node.RevokedAtUtc != null)
        {
            error = "Unknown or revoked sync node.";
            return false;
        }
        if (string.IsNullOrWhiteSpace(timestampHeader) || string.IsNullOrWhiteSpace(signatureHeader))
        {
            error = "Missing sync authentication headers.";
            return false;
        }
        if (!DateTimeOffset.TryParse(timestampHeader, null, System.Globalization.DateTimeStyles.RoundtripKind, out var parsedTs))
        {
            error = "Invalid sync timestamp header.";
            return false;
        }
        var skew = (utcNow - parsedTs.UtcDateTime).Duration();
        if (skew > MaxClockSkew)
        {
            error = "Sync timestamp outside allowed skew window.";
            return false;
        }
        var expected = ComputeSignature(node.SigningSecret, timestampHeader, method, pathAndQuery, bodyBytes);
        var expectedBytes = Encoding.UTF8.GetBytes(expected);
        var providedBytes = Encoding.UTF8.GetBytes(signatureHeader.Trim().ToLowerInvariant());
        if (!CryptographicOperations.FixedTimeEquals(expectedBytes, providedBytes))
        {
            error = "Invalid sync signature.";
            return false;
        }
        error = string.Empty;
        return true;
    }
}
