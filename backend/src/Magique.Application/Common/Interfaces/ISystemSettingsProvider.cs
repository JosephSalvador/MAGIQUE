namespace Magique.Application.Common.Interfaces;

/// <summary>
/// Live database-backed enterprise settings lookup supporting Group defaults and per-BusinessUnit overrides.
/// </summary>
public interface ISystemSettingsProvider
{
    Task<string> GetStringAsync(string key, string defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default);
    Task<bool> GetBoolAsync(string key, bool defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default);
    Task<int> GetIntAsync(string key, int defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default);
    Task<decimal> GetDecimalAsync(string key, decimal defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default);
}
