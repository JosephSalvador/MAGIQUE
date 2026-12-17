using System.Text.Json;
using Magique.Application.Common.Interfaces;

namespace Magique.Application.Common.Releases;

public sealed record AppReleaseSummaryDto(
    string AppId,
    string Name,
    string Subtitle,
    string PackageId,
    string Version,
    long? SizeBytes,
    string? Sha256,
    DateTime? UpdatedAtUtc,
    string DownloadUrl,
    string WebUrl,
    string[] Roles,
    int MinAndroidSdk,
    bool Available);

public sealed record AppReleasesCatalogDto(
    string Environment,
    string Channel,
    DateTime? UpdatedAtUtc,
    string? PublicMediaBaseUrl,
    IReadOnlyList<AppReleaseSummaryDto> Apps);

/// <summary>
/// Shared catalog builder, channel resolver, and manifest parser for Magique mobile app distribution.
/// </summary>
public static class AppReleaseCatalog
{
    public const string DefaultVersion = "2.0.0";
    public const int DefaultMinAndroidSdk = 21;

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true
    };

    private sealed record AppDefinition(
        string AppId,
        string Name,
        string Subtitle,
        string PackageId,
        string[] Roles,
        bool IsClientPortal = false);

    private static readonly IReadOnlyList<AppDefinition> Definitions =
    [
        new(
            AppId: "magique-pos",
            Name: "Magique POS",
            Subtitle: "Hospitality Bar Counter, Cashier Settlement & BDS Queue",
            PackageId: "com.magiquegroup.pos",
            Roles: ["Cashier / Bar Attendant", "Bar Operations Manager", "Kitchen / Bar Display"]),
        new(
            AppId: "magique-ops",
            Name: "Magique Field Ops",
            Subtitle: "QR Asset Dispatch, Return Check-In, Custody & Offline Sync",
            PackageId: "com.magiquegroup.ops",
            Roles: ["Technician", "Asset Store Keeper", "Inventory Auditor"]),
        new(
            AppId: "magique-client",
            Name: "Magique Client",
            Subtitle: "Self-Service Bookings, Event Quotes & Invoice Payments",
            PackageId: "com.magiquegroup.client",
            Roles: ["External Client", "Corporate Event Partner"],
            IsClientPortal: true),
    ];

    private static readonly HashSet<string> AllowedAppIds =
        Definitions.Select(d => d.AppId).ToHashSet(StringComparer.OrdinalIgnoreCase);

    public static bool IsSupportedAppId(string? appId, out string normalizedAppId)
    {
        normalizedAppId = (appId ?? string.Empty).Trim().ToLowerInvariant();
        return AllowedAppIds.Contains(normalizedAppId);
    }

    public static string ResolveChannel(string? environmentName)
    {
        if (string.IsNullOrWhiteSpace(environmentName))
        {
            return "staging";
        }

        if (environmentName.Equals("Production", StringComparison.OrdinalIgnoreCase))
        {
            return "prod";
        }

        if (environmentName.Equals("Staging", StringComparison.OrdinalIgnoreCase))
        {
            return "staging";
        }

        return "staging";
    }

    public static async Task<AppReleaseManifestDocument?> ParseManifestAsync(
        Stream stream,
        CancellationToken cancellationToken = default)
    {
        return await JsonSerializer.DeserializeAsync<AppReleaseManifestDocument>(
            stream,
            JsonOptions,
            cancellationToken);
    }

    public static AppReleasesCatalogDto BuildCatalog(
        string environmentName,
        string apiBaseUrl,
        AppReleaseManifestDocument? manifest,
        string? publicMediaBaseUrl = null)
    {
        var channel = ResolveChannel(environmentName);
        var cleanApiBase = apiBaseUrl.TrimEnd('/');
        var manifestMap = (manifest?.Apps ?? [])
            .Where(a => !string.IsNullOrWhiteSpace(a.AppId))
            .ToDictionary(a => a.AppId.Trim().ToLowerInvariant(), a => a, StringComparer.OrdinalIgnoreCase);

        var portalWebUrl = channel == "prod"
            ? "https://magique.joberthix.xyz"
            : "https://staging.magique-business-os.pages.dev";
        var clientWebUrl = channel == "prod"
            ? "https://clients.joberthix.xyz"
            : "https://staging.magique-client-portal.pages.dev";

        var items = Definitions.Select(def =>
        {
            manifestMap.TryGetValue(def.AppId, out var entry);
            var available = entry is not null && (entry.SizeBytes ?? 0) > 0;
            var fallbackWeb = def.IsClientPortal ? clientWebUrl : portalWebUrl;

            return new AppReleaseSummaryDto(
                AppId: def.AppId,
                Name: string.IsNullOrWhiteSpace(entry?.Name) ? def.Name : entry!.Name,
                Subtitle: def.Subtitle,
                PackageId: string.IsNullOrWhiteSpace(entry?.PackageId) ? def.PackageId : entry!.PackageId,
                Version: string.IsNullOrWhiteSpace(entry?.Version) ? DefaultVersion : entry!.Version,
                SizeBytes: entry?.SizeBytes,
                Sha256: entry?.Sha256,
                UpdatedAtUtc: entry?.UpdatedAtUtc,
                DownloadUrl: $"{cleanApiBase}/api/v1/downloads/apk/{def.AppId}",
                WebUrl: string.IsNullOrWhiteSpace(entry?.WebUrl) ? fallbackWeb : entry!.WebUrl!,
                Roles: entry?.Roles is { Length: > 0 } ? entry.Roles : def.Roles,
                MinAndroidSdk: entry?.MinAndroidSdk ?? DefaultMinAndroidSdk,
                Available: available);
        }).ToList();

        return new AppReleasesCatalogDto(
            Environment: environmentName,
            Channel: channel,
            UpdatedAtUtc: manifest?.UpdatedAtUtc,
            PublicMediaBaseUrl: publicMediaBaseUrl,
            Apps: items);
    }
}
