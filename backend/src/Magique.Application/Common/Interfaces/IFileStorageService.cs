namespace Magique.Application.Common.Interfaces;

public interface IFileStorageService
{
    Task<(string FileUrl, string Sha256Hash)> SaveFileAsync(
        Stream fileStream,
        string fileName,
        string subFolder,
        CancellationToken cancellationToken = default);
}
