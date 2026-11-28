using System.Security.Cryptography;
using Magique.Application.Common.Interfaces;
using Microsoft.AspNetCore.Hosting;

namespace Magique.Infrastructure.Storage;

public class LocalFileStorageService : IFileStorageService
{
    private readonly IWebHostEnvironment _environment;

    public LocalFileStorageService(IWebHostEnvironment environment)
    {
        _environment = environment;
    }

    private static readonly System.Text.RegularExpressions.Regex SafeFolderRegex =
        new(@"^[a-zA-Z0-9_-]{1,64}$", System.Text.RegularExpressions.RegexOptions.Compiled);

    public async Task<(string FileUrl, string Sha256Hash)> SaveFileAsync(
        Stream fileStream,
        string fileName,
        string subFolder,
        CancellationToken cancellationToken = default)
    {
        var cleanFolder = (subFolder ?? "master-photos").Trim();
        if (!SafeFolderRegex.IsMatch(cleanFolder))
        {
            throw new ArgumentException("Invalid storage subfolder name.", nameof(subFolder));
        }

        var webRoot = Path.GetFullPath(_environment.WebRootPath ?? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot"));
        var uploadsRoot = Path.GetFullPath(Path.Combine(webRoot, "uploads"));
        var uploadsDir = Path.GetFullPath(Path.Combine(uploadsRoot, cleanFolder));

        if (!uploadsDir.StartsWith(uploadsRoot + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
        {
            throw new UnauthorizedAccessException("Path traversal detected in upload target.");
        }

        if (!Directory.Exists(uploadsDir))
        {
            Directory.CreateDirectory(uploadsDir);
        }

        var extension = Path.GetExtension(Path.GetFileName(fileName)).ToLowerInvariant();
        var uniqueFileName = $"{Guid.NewGuid()}{extension}";
        var fullPath = Path.Combine(uploadsDir, uniqueFileName);

        string hash;
        using (var sha256 = SHA256.Create())
        using (var outputStream = File.Create(fullPath))
        {
            if (fileStream.CanSeek)
            {
                fileStream.Position = 0;
            }
            await fileStream.CopyToAsync(outputStream, cancellationToken);
            outputStream.Position = 0;
            byte[] hashBytes = await sha256.ComputeHashAsync(outputStream, cancellationToken);
            hash = Convert.ToHexString(hashBytes).ToLowerInvariant();
        }

        var fileUrl = $"/uploads/{cleanFolder}/{uniqueFileName}";
        return (fileUrl, hash);
    }
}
