using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Magique.Api.Security;

public record BarOfflineGrant(Guid UserId, Guid UnitId, Guid StationId, Guid DutyId,
    string DeviceId, string Role, DateTime IssuedUtc, DateTime ExpiresUtc);

// Separate signing purpose from login tokens. All API replicas must use the
// same configured secret. Changing it invalidates outstanding grants.
public sealed class BarOfflineGrantSigner
{
    private readonly byte[] _key;
    public BarOfflineGrantSigner(IConfiguration configuration)
    {
        var secret = configuration["JwtSettings:Secret"];
        if (string.IsNullOrWhiteSpace(secret) || secret.Length < 32)
            throw new InvalidOperationException("Offline authorization requires a configured signing secret.");
        _key = HMACSHA256.HashData(Encoding.UTF8.GetBytes(secret), Encoding.UTF8.GetBytes("magique:bar-offline-grant:v1"));
    }

    public string Sign(BarOfflineGrant grant)
    {
        var body = JsonSerializer.SerializeToUtf8Bytes(grant);
        var signature = HMACSHA256.HashData(_key, body);
        return Convert.ToBase64String(body) + "." + Convert.ToBase64String(signature);
    }

    public BarOfflineGrant Verify(string token)
    {
        if (token.Length > 4096) throw new UnauthorizedAccessException("Invalid offline grant.");
        var parts = token.Split('.');
        if (parts.Length != 2) throw new UnauthorizedAccessException("Invalid offline grant.");
        try
        {
            var body = Convert.FromBase64String(parts[0]);
            var signature = Convert.FromBase64String(parts[1]);
            if (!CryptographicOperations.FixedTimeEquals(signature, HMACSHA256.HashData(_key, body)))
                throw new UnauthorizedAccessException("Invalid offline grant.");
            return JsonSerializer.Deserialize<BarOfflineGrant>(body)
                ?? throw new UnauthorizedAccessException("Invalid offline grant.");
        }
        catch (FormatException) { throw new UnauthorizedAccessException("Invalid offline grant."); }
        catch (JsonException) { throw new UnauthorizedAccessException("Invalid offline grant."); }
    }
}
