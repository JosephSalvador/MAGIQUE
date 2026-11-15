using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class AssetCheckoutTests
{
    [Fact]
    public void Argon2PinHasher_Should_Hash_And_Verify_Correct_Pin()
    {
        // Arrange
        var hasher = new Argon2PinHasher();
        var pin = "4819";

        // Act
        var (hash, salt) = hasher.HashPin(pin);
        bool isValid = hasher.VerifyPin(pin, salt, hash);
        bool isInvalid = hasher.VerifyPin("0000", salt, hash);

        // Assert
        Assert.NotNull(hash);
        Assert.NotNull(salt);
        Assert.True(isValid, "Correct PIN must verify as true");
        Assert.False(isInvalid, "Wrong PIN must verify as false");
    }

    [Fact]
    public void Pbkdf2PasswordHasher_Should_Verify_Password()
    {
        // Arrange
        var hasher = new Pbkdf2PasswordHasher();
        var password = "SuperSecretPassword2026!";

        // Act
        var (hash, salt) = hasher.HashPassword(password);
        bool isValid = hasher.VerifyPassword(password, salt, hash);
        bool isWrong = hasher.VerifyPassword("WrongPassword", salt, hash);

        // Assert
        Assert.True(isValid);
        Assert.False(isWrong);
    }
}
