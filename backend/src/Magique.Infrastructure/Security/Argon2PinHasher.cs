using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text;
using Konscious.Security.Cryptography;
using Magique.Application.Common.Interfaces;

namespace Magique.Infrastructure.Security;

public class Argon2PinHasher : IPinHasher
{
    private const int SaltByteSize = 16;
    private const int HashByteSize = 32;
    private const int Iterations = 3;
    private const int MemorySizeKb = 65536; // 64 MB
    private const int DegreeOfParallelism = 1;
    private const int MaxCacheEntries = 500;
    private static readonly TimeSpan CacheTtl = TimeSpan.FromMinutes(15);

    private readonly byte[] _processKey = RandomNumberGenerator.GetBytes(32);
    private readonly ConcurrentDictionary<string, VerifiedPinEntry> _verifiedCache = new();

    private readonly record struct VerifiedPinEntry(byte[] PinMac, DateTime ExpiresUtc);

    private string ComputeCacheKey(string salt, string hash) =>
        Convert.ToBase64String(HMACSHA256.HashData(_processKey, Encoding.UTF8.GetBytes($"{salt}|{hash}")));

    private byte[] ComputePinMac(string salt, string hash, string pin) =>
        HMACSHA256.HashData(_processKey, Encoding.UTF8.GetBytes($"{salt}|{hash}|{pin}"));

    private void CacheVerifiedPin(string salt, string hash, string pin)
    {
        var now = DateTime.UtcNow;
        if (_verifiedCache.Count >= MaxCacheEntries)
        {
            foreach (var kvp in _verifiedCache)
            {
                if (now >= kvp.Value.ExpiresUtc)
                {
                    _verifiedCache.TryRemove(kvp.Key, out _);
                }
            }
            if (_verifiedCache.Count >= MaxCacheEntries)
            {
                _verifiedCache.Clear();
            }
        }

        _verifiedCache[ComputeCacheKey(salt, hash)] = new VerifiedPinEntry(
            ComputePinMac(salt, hash, pin),
            now.Add(CacheTtl));
    }

    public bool TryVerifyPinFast(string pin, string salt, string hash)
    {
        if (string.IsNullOrWhiteSpace(pin) || string.IsNullOrWhiteSpace(salt) || string.IsNullOrWhiteSpace(hash))
        {
            return false;
        }

        var key = ComputeCacheKey(salt, hash);
        if (_verifiedCache.TryGetValue(key, out var entry))
        {
            if (DateTime.UtcNow < entry.ExpiresUtc)
            {
                var candidateMac = ComputePinMac(salt, hash, pin);
                return CryptographicOperations.FixedTimeEquals(candidateMac, entry.PinMac);
            }
            _verifiedCache.TryRemove(key, out _);
        }

        return false;
    }

    public (string Hash, string Salt) HashPin(string pin)
    {
        byte[] saltBytes = new byte[SaltByteSize];
        RandomNumberGenerator.Fill(saltBytes);

        using var argon2 = new Argon2id(Encoding.UTF8.GetBytes(pin))
        {
            Salt = saltBytes,
            DegreeOfParallelism = DegreeOfParallelism,
            Iterations = Iterations,
            MemorySize = MemorySizeKb
        };

        byte[] hashBytes = argon2.GetBytes(HashByteSize);
        return (Convert.ToBase64String(hashBytes), Convert.ToBase64String(saltBytes));
    }

    public bool VerifyPin(string pin, string salt, string hash)
    {
        if (string.IsNullOrWhiteSpace(pin) || string.IsNullOrWhiteSpace(salt) || string.IsNullOrWhiteSpace(hash))
        {
            return false;
        }

        if (TryVerifyPinFast(pin, salt, hash))
        {
            return true;
        }

        try
        {
            byte[] saltBytes = Convert.FromBase64String(salt);
            byte[] expectedHashBytes = Convert.FromBase64String(hash);

            using var argon2 = new Argon2id(Encoding.UTF8.GetBytes(pin))
            {
                Salt = saltBytes,
                DegreeOfParallelism = DegreeOfParallelism,
                Iterations = Iterations,
                MemorySize = MemorySizeKb
            };

            byte[] actualHashBytes = argon2.GetBytes(expectedHashBytes.Length);
            bool valid = CryptographicOperations.FixedTimeEquals(actualHashBytes, expectedHashBytes);
            if (valid)
            {
                CacheVerifiedPin(salt, hash, pin);
            }
            return valid;
        }
        catch
        {
            return false;
        }
    }
}
