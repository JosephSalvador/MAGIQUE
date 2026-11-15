using Magique.Domain.Common;
using Xunit;

namespace Magique.Application.Tests;

public class PasswordValidatorTests
{
    [Theory]
    [InlineData("")]
    [InlineData("short")]
    [InlineData("alllowercase1!")]
    [InlineData("ALLUPPERCASE1!")]
    [InlineData("NoSpecialChar123")]
    [InlineData("NoDigitAtAll!")]
    [InlineData("password123")]
    [InlineData("admin123")]
    public void Weak_Or_Banned_Passwords_Must_Be_Rejected(string password)
    {
        var (isValid, errorMessage) = PasswordValidator.ValidatePassword(password);
        Assert.False(isValid);
        Assert.NotNull(errorMessage);
    }

    [Theory]
    [InlineData("Str0ng!EnterprisePass")]
    [InlineData("Magique#Secure2026!")]
    [InlineData("Admin$trator#99")]
    public void Compliant_Strong_Passwords_Must_Be_Accepted(string password)
    {
        var (isValid, errorMessage) = PasswordValidator.ValidatePassword(password);
        Assert.True(isValid);
        Assert.Null(errorMessage);
    }

    [Theory]
    [InlineData("1234")]
    [InlineData("0000")]
    [InlineData("1111")]
    [InlineData("9876")]
    [InlineData("4321")]
    [InlineData("12")]
    [InlineData("abcd")]
    public void Trivial_Or_Malformed_Pins_Must_Be_Rejected(string pin)
    {
        var (isValid, errorMessage) = PasswordValidator.ValidatePin(pin);
        Assert.False(isValid);
        Assert.NotNull(errorMessage);
    }

    [Theory]
    [InlineData("8291")]
    [InlineData("7394")]
    [InlineData("5182")]
    public void Secure_NonTrivial_Pins_Must_Be_Accepted(string pin)
    {
        var (isValid, errorMessage) = PasswordValidator.ValidatePin(pin);
        Assert.True(isValid);
        Assert.Null(errorMessage);
    }
}
