namespace Magique.Application.Common.Interfaces;

public interface IPinHasher
{
    (string Hash, string Salt) HashPin(string pin);
    bool VerifyPin(string pin, string salt, string hash);
    bool TryVerifyPinFast(string pin, string salt, string hash) => false;
}
