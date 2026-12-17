using System.Security.Cryptography;
using System.Text;
using Amazon.Runtime;
using Amazon.S3;
using Amazon.S3.Model;
using Microsoft.AspNetCore.WebUtilities;

namespace Magique.Api.Security;

// References are signed and tenant-bound. Storage keys never come from request paths.
public sealed class PrivateFileStore : IDisposable
{
    private readonly byte[] _key;
    private readonly string _root;
    private readonly string? _bucket;
    private readonly IAmazonS3? _s3;
    private static readonly HashSet<string> Extensions = new(StringComparer.Ordinal)
        { ".jpg", ".jpeg", ".png", ".webp", ".pdf" };

    public PrivateFileStore(IConfiguration config)
    {
        var secret = config["JwtSettings:Secret"];
        if (string.IsNullOrWhiteSpace(secret) || secret.Length < 32)
            throw new InvalidOperationException("Private file signing requires a configured secret.");
        _key = HMACSHA256.HashData(Encoding.UTF8.GetBytes(secret), "magique:private-files:v1"u8.ToArray());
        _root = Path.GetFullPath(config["PrivateFiles:Root"] ?? Path.Combine(AppContext.BaseDirectory, "private-files"));
        if (string.Equals(config["PrivateFiles:Provider"], "R2", StringComparison.OrdinalIgnoreCase))
        {
            string Required(string key) => !string.IsNullOrWhiteSpace(config[key]) ? config[key]!
                : throw new InvalidOperationException($"Missing {key}.");
            _bucket = Required("PrivateFiles:R2:Bucket");
            var endpoint = new Uri(Required("PrivateFiles:R2:Endpoint"));
            if (endpoint.Scheme != "https") throw new InvalidOperationException("R2 requires HTTPS.");
            _s3 = new AmazonS3Client(new BasicAWSCredentials(Required("PrivateFiles:R2:AccessKeyId"),
                Required("PrivateFiles:R2:SecretAccessKey")), new AmazonS3Config
            { ServiceURL = endpoint.ToString(), ForcePathStyle = true, AuthenticationRegion = "auto" });
        }
    }

    public async Task<(string Reference, string Hash)> SaveAsync(Guid unit, string extension, byte[] bytes, CancellationToken ct)
    {
        if (unit == Guid.Empty || !Extensions.Contains(extension)) throw new ArgumentException("Invalid file.");
        var key = $"{unit:N}/{Guid.NewGuid():N}{extension}";
        if (_s3 != null)
        {
            using var stream = new MemoryStream(bytes, false);
            await _s3.PutObjectAsync(new PutObjectRequest { BucketName = _bucket, Key = key,
                InputStream = stream, ContentType = ContentType(extension) }, ct);
        }
        else
        {
            var path = Path.Combine(_root, key.Replace('/', Path.DirectorySeparatorChar));
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            await using var file = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None);
            await file.WriteAsync(bytes, ct);
        }
        var body = WebEncoders.Base64UrlEncode(Encoding.UTF8.GetBytes(key));
        var signature = WebEncoders.Base64UrlEncode(HMACSHA256.HashData(_key, Encoding.ASCII.GetBytes(body)));
        return (body + "." + signature, Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant());
    }

    public bool TryVerify(string reference, out Guid unit, out string key)
    {
        unit = Guid.Empty;
        key = "";
        if (reference.Length > 300) return false;
        var parts = reference.Split('.');
        if (parts.Length != 2) return false;
        try
        {
            var signature = WebEncoders.Base64UrlDecode(parts[1]);
            if (!CryptographicOperations.FixedTimeEquals(signature,
                HMACSHA256.HashData(_key, Encoding.ASCII.GetBytes(parts[0])))) return false;
            var candidate = Encoding.UTF8.GetString(WebEncoders.Base64UrlDecode(parts[0]));
            var segments = candidate.Split('/');
            if (segments.Length != 2 || !Guid.TryParseExact(segments[0], "N", out unit) || unit == Guid.Empty)
                return false;
            var extension = Path.GetExtension(segments[1]);
            if (!Extensions.Contains(extension) || !Guid.TryParseExact(Path.GetFileNameWithoutExtension(segments[1]), "N", out _))
                return false;
            key = candidate;
            return true;
        }
        catch (FormatException) { return false; }
    }

    public async Task<byte[]?> ReadAsync(string key, CancellationToken ct)
    {
        if (_s3 != null)
        {
            try
            {
                using var response = await _s3.GetObjectAsync(_bucket, key, ct);
                using var buffer = new MemoryStream();
                await response.ResponseStream.CopyToAsync(buffer, ct);
                return buffer.ToArray();
            }
            catch (AmazonS3Exception ex) when (ex.StatusCode == System.Net.HttpStatusCode.NotFound) { }
        }
        var path = Path.Combine(_root, key.Replace('/', Path.DirectorySeparatorChar));
        return File.Exists(path) ? await File.ReadAllBytesAsync(path, ct) : null;
    }

    public static string ContentType(string extension) => extension switch
    {
        ".jpg" or ".jpeg" => "image/jpeg", ".png" => "image/png",
        ".webp" => "image/webp", ".pdf" => "application/pdf", _ => "application/octet-stream"
    };
    public void Dispose() => _s3?.Dispose();
}
