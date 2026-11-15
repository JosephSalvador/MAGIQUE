using System.Security.Cryptography;
using System.Text;
using Konscious.Security.Cryptography;
using Magique.Application.Common.Interfaces;

namespace Magique.Infrastructure.Security;

public class Argon2PinHasher : IPinHasher
{
    private const int SaltByteSize = 16;
    private const int HashByteSize = 32;
    private const int Iterations = 3;
    private const int MemorySizeKb = 65536; // 64 MB
    private const int DegreeOfParallelism = 1;

    public (string Hash, string Salt) HashPin(string pin)
    {
        byte[] saltBytes = new byte[SaltByteSize];
        RandomNumberGenerator.Fill(saltBytes);

        using var argon2 = new Argon2id(Encoding.UTF8.GetBytes(pin))
        {
            Salt = saltBytes,
            DegreeOfParallelism = DegreeOfParallelism,
            Iterations = Iterations,
            MemorySize = MemorySizeKb
        };

        byte[] hashBytes = argon2.GetBytes(HashByteSize);
        return (Convert.ToBase64String(hashBytes), Convert.ToBase64String(saltBytes));
    }

    public bool VerifyPin(string pin, string salt, string hash)
    {
        if (string.IsNullOrWhiteSpace(pin) || string.IsNullOrWhiteSpace(salt) || string.IsNullOrWhiteSpace(hash))
        {
            return false;
        }

        try
        {
            byte[] saltBytes = Convert.FromBase64String(salt);
            byte[] expectedHashBytes = Convert.FromBase64String(hash);

            using var argon2 = new Argon2id(Encoding.UTF8.GetBytes(pin))
            {
                Salt = saltBytes,
                DegreeOfParallelism = DegreeOfParallelism,
                Iterations = Iterations,
                MemorySize = MemorySizeKb
            };

            byte[] actualHashBytes = argon2.GetBytes(expectedHashBytes.Length);
            return CryptographicOperations.FixedTimeEquals(actualHashBytes, expectedHashBytes);
        }
        catch
        {
            return false;
        }
    }
}
