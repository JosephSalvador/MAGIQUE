using System.Text;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Releases;

namespace Magique.Application.Tests;

public class AppReleasesTests
{
    [Theory]
    [InlineData("Production", "prod")]
    [InlineData("production", "prod")]
    [InlineData("Staging", "staging")]
    [InlineData("Development", "staging")]
    [InlineData("", "staging")]
    public void ResolveChannel_MapsEnvironmentCorrectly(string env, string expectedChannel)
    {
        Assert.Equal(expectedChannel, AppReleaseCatalog.ResolveChannel(env));
    }

    [Theory]
    [InlineData("magique-pos", true, "magique-pos")]
    [InlineData("MAGIQUE-OPS", true, "magique-ops")]
    [InlineData("magique-client", true, "magique-client")]
    [InlineData("../secrets", false, "../secrets")]
    [InlineData("unknown-app", false, "unknown-app")]
    public void IsSupportedAppId_EnforcesAllowlist(string raw, bool expectedValid, string expectedNormalized)
    {
        var valid = AppReleaseCatalog.IsSupportedAppId(raw, out var normalized);
        Assert.Equal(expectedValid, valid);
        Assert.Equal(expectedNormalized, normalized);
    }

    [Fact]
    public async Task BuildCatalog_MergesManifestOverDefaultsAndBuildsEnvironmentUrls()
    {
        const string manifestJson = """
        {
          "environment": "Staging",
          "channel": "staging",
          "updatedAtUtc": "2026-12-02T08:30:00Z",
          "apps": [
            {
              "appId": "magique-pos",
              "name": "Magique POS",
              "packageId": "com.magiquegroup.pos",
              "version": "2.1.4+42",
              "sizeBytes": 29481920,
              "sha256": "abc123def456",
              "updatedAtUtc": "2026-12-02T08:29:00Z",
              "minAndroidSdk": 23
            }
          ]
        }
        """;

        await using var stream = new MemoryStream(Encoding.UTF8.GetBytes(manifestJson));
        var manifest = await AppReleaseCatalog.ParseManifestAsync(stream);
        Assert.NotNull(manifest);

        var catalog = AppReleaseCatalog.BuildCatalog(
            environmentName: "Staging",
            apiBaseUrl: "https://magique-api-staging.whiteplant-3e2a9819.uaenorth.azurecontainerapps.io/",
            manifest: manifest,
            publicMediaBaseUrl: "https://magique-media.joberthix.xyz");

        Assert.Equal("Staging", catalog.Environment);
        Assert.Equal("staging", catalog.Channel);
        Assert.Equal(3, catalog.Apps.Count);

        var pos = Assert.Single(catalog.Apps, a => a.AppId == "magique-pos");
        Assert.True(pos.Available);
        Assert.Equal("2.1.4+42", pos.Version);
        Assert.Equal(29481920, pos.SizeBytes);
        Assert.Equal("abc123def456", pos.Sha256);
        Assert.Equal(
            "https://magique-api-staging.whiteplant-3e2a9819.uaenorth.azurecontainerapps.io/api/v1/downloads/apk/magique-pos",
            pos.DownloadUrl);
        Assert.Equal("https://staging.magique-business-os.pages.dev", pos.WebUrl);
        Assert.Equal(23, pos.MinAndroidSdk);

        var ops = Assert.Single(catalog.Apps, a => a.AppId == "magique-ops");
        Assert.False(ops.Available);
        Assert.Equal(AppReleaseCatalog.DefaultVersion, ops.Version);
        Assert.Null(ops.SizeBytes);

        var client = Assert.Single(catalog.Apps, a => a.AppId == "magique-client");
        Assert.False(client.Available);
        Assert.Equal("https://staging.magique-client-portal.pages.dev", client.WebUrl);
    }

    [Fact]
    public void BuildCatalog_ProductionUsesProductionWebUrls()
    {
        var catalog = AppReleaseCatalog.BuildCatalog(
            environmentName: "Production",
            apiBaseUrl: "https://magique-api.joberthix.xyz",
            manifest: null);

        Assert.Equal("prod", catalog.Channel);
        Assert.Equal("https://magique-api.joberthix.xyz/api/v1/downloads/apk/magique-pos", catalog.Apps[0].DownloadUrl);
        Assert.Equal("https://clients.joberthix.xyz", catalog.Apps[2].WebUrl);
        Assert.All(catalog.Apps, a => Assert.False(a.Available));
    }
}
