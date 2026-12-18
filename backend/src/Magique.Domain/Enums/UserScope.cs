namespace Magique.Domain.Enums;

public enum UserScope
{
    // Global / Group Owner: Can view and manage all businesses, offices, and assets across the entire parent group
    Global,

    // Business-Scoped: Limited strictly to their assigned business entity / branch office
    BusinessUnit,

    // Category / Division-Scoped: Oversees all businesses belonging to a specific category (e.g. all HospitalityBar venues)
    Category
}
