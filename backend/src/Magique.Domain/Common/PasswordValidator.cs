using System.Text.RegularExpressions;

namespace Magique.Domain.Common;

public static class PasswordValidator
{
    private static readonly HashSet<string> BannedPasswords = new(StringComparer.OrdinalIgnoreCase)
    {
        "password",
        "password123",
        "admin123",
        "magique123",
        "12345678",
        "qwerty123",
        "welcome123",
        "letmein123"
    };

    private static readonly HashSet<string> TrivialPins = new()
    {
        "0000", "1111", "2222", "3333", "4444", "5555", "6666", "7777", "8888", "9999",
        "1234", "2345", "3456", "4567", "5678", "6789", "0123",
        "4321", "5432", "6543", "7654", "8765", "9876", "3210",
        "000000", "111111", "222222", "333333", "444444", "555555", "666666", "777777", "888888", "999999",
        "123456", "234567", "345678", "456789", "012345",
        "654321", "543210", "765432", "876543", "987654"
    };

    /// <summary>
    /// Validates password complexity against enterprise security standards:
    /// - Minimum 8 characters
    /// - At least 1 uppercase letter
    /// - At least 1 lowercase letter
    /// - At least 1 digit
    /// - At least 1 special character
    /// - Not in dictionary/banned list
    /// </summary>
    public static (bool IsValid, string? ErrorMessage) ValidatePassword(string? password)
    {
        if (string.IsNullOrWhiteSpace(password))
        {
            return (false, "Password cannot be empty.");
        }

        if (password.Length < 8)
        {
            return (false, "Password must be at least 8 characters long.");
        }

        if (password.Length > 128)
        {
            return (false, "Password must not exceed 128 characters.");
        }

        if (!password.Any(char.IsUpper))
        {
            return (false, "Password must contain at least one uppercase letter (A-Z).");
        }

        if (!password.Any(char.IsLower))
        {
            return (false, "Password must contain at least one lowercase letter (a-z).");
        }

        if (!password.Any(char.IsDigit))
        {
            return (false, "Password must contain at least one number (0-9).");
        }

        if (!Regex.IsMatch(password, @"[!@#$%^&*()_+\-=\[\]{};':""\\|,.<>\/?~`]"))
        {
            return (false, "Password must contain at least one special character (!@#$%^&* etc.).");
        }

        if (BannedPasswords.Contains(password.Trim()))
        {
            return (false, "The chosen password is too common and easily guessed by attackers. Please choose a stronger password.");
        }

        return (true, null);
    }

    /// <summary>
    /// Validates 4-to-6-digit digital handshake PIN (6-digit default for hospitality staff):
    /// - 4 or 6 numeric digits
    /// - Not repetitive (e.g. 0000, 111111)
    /// - Not sequential (e.g. 1234, 123456, 654321)
    /// </summary>
    public static (bool IsValid, string? ErrorMessage) ValidatePin(string? pin)
    {
        if (string.IsNullOrWhiteSpace(pin) || (pin.Length != 4 && pin.Length != 6) || !pin.All(char.IsDigit))
        {
            return (false, "PIN must be 4 or 6 numeric digits.");
        }

        var trimmed = pin.Trim();
        if (TrivialPins.Contains(trimmed) || trimmed.Distinct().Count() == 1)
        {
            return (false, "Trivial or sequential PINs (e.g. 1234, 123456, 000000) are prohibited for digital handshakes. Please select a secure PIN.");
        }

        return (true, null);
    }
}
