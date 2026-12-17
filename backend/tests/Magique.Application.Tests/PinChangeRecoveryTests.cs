using Magique.Application.Features.Auth.Commands;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Tests;

public class PinChangeRecoveryTests
{
    [Fact]
    public async Task PasswordCanReplaceLegacyPinAndWrongPasswordCannot()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        await using var db = new MagiqueDbContext(options);
        var pins = new Argon2PinHasher();
        var passwords = new Pbkdf2PasswordHasher();
        var (pinHash, pinSalt) = pins.HashPin("849271");
        var (passwordHash, passwordSalt) = passwords.HashPassword("Owner test password!");
        var user = new EmployeeUser { AccountStatus = AccountStatus.Active, PinHash = pinHash,
            PinSalt = pinSalt, PasswordHash = passwordHash, PasswordSalt = passwordSalt };
        db.Users.Add(user);
        await db.SaveChangesAsync();
        var handler = new ChangePinCommandHandler(db, pins, passwordHasher: passwords);
        Assert.False(await handler.Handle(new ChangePinCommand(user.Id, null, "5182", "wrong"), default));
        Assert.True(pins.VerifyPin("849271", user.PinSalt, user.PinHash));
        Assert.True(await handler.Handle(new ChangePinCommand(user.Id, null, "5182", "Owner test password!"), default));
        Assert.True(pins.VerifyPin("5182", user.PinSalt, user.PinHash));
        await Assert.ThrowsAsync<ArgumentException>(() =>
            handler.Handle(new ChangePinCommand(user.Id, "5182", "849271"), default));
    }
}
