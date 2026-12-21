namespace Magique.Infrastructure.Persistence;

/// <summary>
/// Enterprise PostgreSQL schema namespaces separating Magique Business OS by bounded context.
/// </summary>
public static class DbSchemas
{
    public const string Iam = "iam";
    public const string Org = "org";
    public const string Assets = "assets";
    public const string Hospitality = "hospitality";
    public const string Finance = "finance";
    public const string Audit = "audit";
    public const string Sync = "sync";
}
