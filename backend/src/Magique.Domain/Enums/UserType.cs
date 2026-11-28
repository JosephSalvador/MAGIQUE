namespace Magique.Domain.Enums;

/// <summary>
/// Distinguishes permanent employees from non-employee system identities (freelancers/gig crew,
/// external auditors, executives, client portal accounts, and system accounts).
/// </summary>
public enum UserType
{
    Employee = 0,
    Contractor = 1,
    ExternalAuditor = 2,
    Executive = 3,
    ClientPortal = 4,
    SystemAccount = 5
}
