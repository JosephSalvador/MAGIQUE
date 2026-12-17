using Magique.Api.Security;
using Microsoft.Extensions.Configuration;

namespace Magique.Application.Tests;

public class PrivateFileStoreTests
{
    [Fact]
    public async Task PrivateReferenceIsTenantBoundAndTamperingIsRejected()
    {
        var root = Path.Combine(Path.GetTempPath(), "magique-test-" + Guid.NewGuid().ToString("N"));
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["JwtSettings:Secret"] = new string('a', 64),
            ["PrivateFiles:Root"] = root
        }).Build();
        try
        {
            using var store = new PrivateFileStore(config);
            var unit = Guid.NewGuid();
            var bytes = new byte[] { 1, 2, 3, 4 };
            var (reference, hash) = await store.SaveAsync(unit, ".pdf", bytes, default);
            Assert.Equal(64, hash.Length);
            Assert.True(store.TryVerify(reference, out var verifiedUnit, out var key));
            Assert.Equal(unit, verifiedUnit);
            Assert.Equal(bytes, await store.ReadAsync(key, default));
            Assert.False(store.TryVerify("x" + reference, out _, out _));
            Assert.False(store.TryVerify(reference + "x", out _, out _));
            await Assert.ThrowsAsync<ArgumentException>(() => store.SaveAsync(Guid.Empty, ".pdf", bytes, default));
            await Assert.ThrowsAsync<ArgumentException>(() => store.SaveAsync(unit, ".exe", bytes, default));
        }
        finally { if (Directory.Exists(root)) Directory.Delete(root, recursive: true); }
    }
}
