using System.Globalization;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence.Services;

public class SystemSettingsProvider : ISystemSettingsProvider
{
    private readonly IMagiqueDbContext _dbContext;

    public SystemSettingsProvider(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<string> GetStringAsync(string key, string defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default)
    {
        if (businessUnitId.HasValue)
        {
            var overrideRow = await _dbContext.SystemSettings
                .AsNoTracking()
                .FirstOrDefaultAsync(s => s.BusinessUnitId == businessUnitId.Value && s.Key == key, cancellationToken);
            if (overrideRow != null)
            {
                return overrideRow.Value;
            }
        }

        var globalRow = await _dbContext.SystemSettings
            .AsNoTracking()
            .FirstOrDefaultAsync(s => s.BusinessUnitId == null && s.Key == key, cancellationToken);

        return globalRow?.Value ?? defaultValue;
    }

    public async Task<bool> GetBoolAsync(string key, bool defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default)
    {
        var raw = await GetStringAsync(key, defaultValue.ToString(), businessUnitId, cancellationToken);
        return bool.TryParse(raw, out var parsed) ? parsed : defaultValue;
    }

    public async Task<int> GetIntAsync(string key, int defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default)
    {
        var raw = await GetStringAsync(key, defaultValue.ToString(CultureInfo.InvariantCulture), businessUnitId, cancellationToken);
        return int.TryParse(raw, NumberStyles.Integer, CultureInfo.InvariantCulture, out var parsed) ? parsed : defaultValue;
    }

    public async Task<decimal> GetDecimalAsync(string key, decimal defaultValue, Guid? businessUnitId = null, CancellationToken cancellationToken = default)
    {
        var raw = await GetStringAsync(key, defaultValue.ToString(CultureInfo.InvariantCulture), businessUnitId, cancellationToken);
        return decimal.TryParse(raw, NumberStyles.Number, CultureInfo.InvariantCulture, out var parsed) ? parsed : defaultValue;
    }
}
