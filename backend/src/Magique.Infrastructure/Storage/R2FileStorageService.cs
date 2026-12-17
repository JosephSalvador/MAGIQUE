using System.Net;
using System.Security.Cryptography;
using Amazon.Runtime;
using Amazon.S3;
using Amazon.S3.Model;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Releases;
using Microsoft.Extensions.Configuration;

namespace Magique.Infrastructure.Storage;

/// <summary>
/// Cloudflare R2 (S3-compatible) object storage implementation for Asset Master Photos,
/// Incident Damage Evidence, and Direct Enterprise Mobile APK Releases.
/// </summary>
public class R2FileStorageService : IFileStorageService, IAppReleaseStorageService
{
    private readonly IAmazonS3 _s3Client;
    private readonly string _bucketName;
    private readonly string _publicBaseUrl;

    public R2FileStorageService(IConfiguration configuration)
    {
        var endpoint = configuration["Storage:R2:Endpoint"]
            ?? throw new InvalidOperationException("Storage:R2:Endpoint is required when Storage:Provider is R2.");
        var accessKeyId = configuration["Storage:R2:AccessKeyId"]
            ?? throw new InvalidOperationException("Storage:R2:AccessKeyId is required when Storage:Provider is R2.");
        var secretAccessKey = configuration["Storage:R2:SecretAccessKey"]
            ?? throw new InvalidOperationException("Storage:R2:SecretAccessKey is required when Storage:Provider is R2.");

        _bucketName = configuration["Storage:R2:BucketName"] ?? "mbos-media";
        _publicBaseUrl = (configuration["Storage:R2:PublicBaseUrl"] ?? "https://magique-media.joberthix.xyz").TrimEnd('/');

        var credentials = new BasicAWSCredentials(accessKeyId, secretAccessKey);
        var s3Config = new AmazonS3Config
        {
            ServiceURL = endpoint,
            ForcePathStyle = true,
            AuthenticationRegion = "auto"
        };

        _s3Client = new AmazonS3Client(credentials, s3Config);
    }

    public async Task<(string FileUrl, string Sha256Hash)> SaveFileAsync(
        Stream fileStream,
        string fileName,
        string subFolder,
        CancellationToken cancellationToken = default)
    {
        // Copy into a seekable buffer so we can compute SHA-256 and upload reliably
        using var memoryStream = new MemoryStream();
        if (fileStream.CanSeek)
        {
            fileStream.Position = 0;
        }
        await fileStream.CopyToAsync(memoryStream, cancellationToken);

        memoryStream.Position = 0;
        string hash;
        using (var sha256 = SHA256.Create())
        {
            var hashBytes = await sha256.ComputeHashAsync(memoryStream, cancellationToken);
            hash = Convert.ToHexString(hashBytes).ToLowerInvariant();
        }

        var extension = Path.GetExtension(Path.GetFileName(fileName)).ToLowerInvariant();
        var cleanSubFolder = (subFolder ?? "master-photos").Trim('/');
        if (!System.Text.RegularExpressions.Regex.IsMatch(cleanSubFolder, @"^[a-zA-Z0-9_-]{1,64}$"))
        {
            throw new ArgumentException("Invalid storage subfolder name.", nameof(subFolder));
        }
        var safeFileName = $"{Guid.NewGuid()}{extension}";
        var objectKey = $"{cleanSubFolder}/{safeFileName}";

        memoryStream.Position = 0;
        var putRequest = new PutObjectRequest
        {
            BucketName = _bucketName,
            Key = objectKey,
            InputStream = memoryStream,
            ContentType = GetContentType(safeFileName),
            // Cloudflare R2 requires disabling AWS chunked payload signing
            DisablePayloadSigning = true,
            DisableDefaultChecksumValidation = true
        };

        await _s3Client.PutObjectAsync(putRequest, cancellationToken);

        var fileUrl = $"{_publicBaseUrl}/{objectKey}";
        return (fileUrl, hash);
    }

    private static string GetContentType(string fileName)
    {
        return Path.GetExtension(fileName).ToLowerInvariant() switch
        {
            ".jpg" or ".jpeg" => "image/jpeg",
            ".png" => "image/png",
            ".webp" => "image/webp",
            ".gif" => "image/gif",
            ".pdf" => "application/pdf",
            ".apk" => "application/vnd.android.package-archive",
            _ => "application/octet-stream"
        };
    }

    public async Task<AppReleaseManifestDocument?> TryGetManifestAsync(
        string channel,
        CancellationToken cancellationToken = default)
    {
        var cleanChannel = AppReleaseCatalog.ResolveChannel(channel == "prod" ? "Production" : "Staging");
        var key = $"releases/{cleanChannel}/manifest.json";

        try
        {
            using var response = await _s3Client.GetObjectAsync(_bucketName, key, cancellationToken);
            return await AppReleaseCatalog.ParseManifestAsync(response.ResponseStream, cancellationToken);
        }
        catch (AmazonS3Exception ex) when (ex.StatusCode == HttpStatusCode.NotFound)
        {
            return null;
        }
    }

    public async Task<AppBinaryStreamResult?> TryOpenApkStreamAsync(
        string channel,
        string appId,
        CancellationToken cancellationToken = default)
    {
        if (!AppReleaseCatalog.IsSupportedAppId(appId, out var normalizedAppId))
        {
            return null;
        }

        var cleanChannel = channel.Equals("prod", StringComparison.OrdinalIgnoreCase) ? "prod" : "staging";
        var key = $"releases/{cleanChannel}/{normalizedAppId}.apk";

        try
        {
            var response = await _s3Client.GetObjectAsync(_bucketName, key, cancellationToken);
            return new AppBinaryStreamResult(
                content: response.ResponseStream,
                contentLength: response.ContentLength > 0 ? response.ContentLength : response.Headers.ContentLength,
                fileName: $"{normalizedAppId}-{cleanChannel}.apk",
                contentType: "application/vnd.android.package-archive",
                ownerResource: response);
        }
        catch (AmazonS3Exception ex) when (ex.StatusCode == HttpStatusCode.NotFound)
        {
            return null;
        }
    }
}
