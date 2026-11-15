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

    public async Task<(string FileUrl, string Sha256Hash)> SaveFileAsync(
        Stream fileStream,
        string fileName,
        string subFolder,
        CancellationToken cancellationToken = default)
    {
        var webRoot = _environment.WebRootPath ?? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot");
        var uploadsDir = Path.Combine(webRoot, "uploads", subFolder);

        if (!Directory.Exists(uploadsDir))
        {
            Directory.CreateDirectory(uploadsDir);
        }

        var uniqueFileName = $"{Guid.NewGuid()}_{Path.GetFileName(fileName)}";
        var fullPath = Path.Combine(uploadsDir, uniqueFileName);

        string hash;
        using (var sha256 = SHA256.Create())
        using (var outputStream = File.Create(fullPath))
        {
            fileStream.Position = 0;
            await fileStream.CopyToAsync(outputStream, cancellationToken);
            outputStream.Position = 0;
            byte[] hashBytes = await sha256.ComputeHashAsync(outputStream, cancellationToken);
            hash = Convert.ToHexString(hashBytes).ToLowerInvariant();
        }

        var fileUrl = $"/uploads/{subFolder}/{uniqueFileName}";
        return (fileUrl, hash);
    }
}
