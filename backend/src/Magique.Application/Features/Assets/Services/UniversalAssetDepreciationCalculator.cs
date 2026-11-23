using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Services;

public static class UniversalAssetDepreciationCalculator
{
    public static (decimal monthlyAmount, decimal newBookValue) CalculateStraightLine(
        decimal purchaseCost,
        decimal salvageValue,
        int usefulLifeMonths,
        decimal accumulatedDepreciation)
    {
        if (usefulLifeMonths <= 0) return (0m, purchaseCost);

        decimal depreciableBase = Math.Max(0m, purchaseCost - salvageValue);
        decimal monthlyRate = Math.Round(depreciableBase / usefulLifeMonths, 2);

        decimal remainingDepreciable = Math.Max(0m, depreciableBase - accumulatedDepreciation);
        decimal monthlyAmount = Math.Min(monthlyRate, remainingDepreciable);
        decimal newBookValue = Math.Max(salvageValue, purchaseCost - (accumulatedDepreciation + monthlyAmount));

        return (monthlyAmount, newBookValue);
    }

    public static (decimal monthlyAmount, decimal newBookValue) CalculateDecliningBalance(
        decimal purchaseCost,
        decimal salvageValue,
        int usefulLifeMonths,
        decimal currentBookValue,
        decimal factor = 2.0m) // Double Declining Balance default
    {
        if (usefulLifeMonths <= 0 || currentBookValue <= salvageValue) return (0m, currentBookValue);

        decimal annualRate = factor / (usefulLifeMonths / 12.0m);
        decimal monthlyRate = annualRate / 12.0m;

        decimal tentativeMonthlyAmount = Math.Round(currentBookValue * monthlyRate, 2);
        decimal maxAllowedDepreciation = Math.Max(0m, currentBookValue - salvageValue);
        decimal monthlyAmount = Math.Min(tentativeMonthlyAmount, maxAllowedDepreciation);
        decimal newBookValue = currentBookValue - monthlyAmount;

        return (monthlyAmount, newBookValue);
    }
}
