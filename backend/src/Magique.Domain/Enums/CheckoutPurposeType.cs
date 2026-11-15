namespace Magique.Domain.Enums;

public enum CheckoutPurposeType
{
    /// <summary>
    /// Off-site live gig, concert, shoot, or event (e.g. "Mlimani City Concert", "Vodacom 5G Shoot").
    /// </summary>
    GigOrProject = 0,

    /// <summary>
    /// Assigned directly to an employee as their daily in-hand work tool (e.g. Editor MacBook, Social Media iPhone). No project required.
    /// </summary>
    PersonalWorkTool = 1,

    /// <summary>
    /// Permanently placed or mounted in an operational facility/area (e.g. "Lounge DJ Booth", "Studio A Live Room").
    /// </summary>
    FacilityArea = 2,

    /// <summary>
    /// Borrowed by sister subsidiary (e.g. Magique Lounge borrowing audio gear from Magique Media).
    /// </summary>
    InterCompanyLending = 3
}
