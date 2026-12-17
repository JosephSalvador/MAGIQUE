using Magique.Api.Security;
using Microsoft.Extensions.Configuration;

namespace Magique.Application.Tests;

public class BarOfflineGrantTests
{
    private static BarOfflineGrantSigner Signer() => new(new ConfigurationBuilder()
        .AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["JwtSettings:Secret"] = "unit-test-secret-at-least-32-characters-long"
        }).Build());

    [Fact]
    public void GrantRoundTripsAndRejectsTampering()
    {
        var signer = Signer();
        var now = DateTime.UtcNow;
        var grant = new BarOfflineGrant(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(),
            "till-1", "BarCashier", now, now.AddHours(2));
        var token = signer.Sign(grant);
        Assert.Equal(grant, signer.Verify(token));
        var parts = token.Split('.');
        var signature = Convert.FromBase64String(parts[1]);
        signature[0] ^= 1;
        Assert.Throws<UnauthorizedAccessException>(() => signer.Verify(parts[0] + "." + Convert.ToBase64String(signature)));
        Assert.Throws<UnauthorizedAccessException>(() => signer.Verify("invalid"));
    }
}
