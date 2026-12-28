namespace Magique.Application.Features.Bar;

/// <summary>Durable Owner group governance settings, delegation rules, and immutable audit trail.</summary>
public sealed class OwnerGovernanceState
{
    public HashSet<Guid> AppliedCommands { get; set; } = [];
    public OwnerBusinessPolicies Policies { get; set; } = new();
    public OwnerDelegationSettings Delegation { get; set; } = new();
    public List<OwnerAuditEntry> Audit { get; set; } = [];
}

public sealed class OwnerBusinessPolicies
{
    public int LowStockAlertUnits { get; set; } = 12;
    public decimal ShortageAlertTzs { get; set; } = 10000m;
    public decimal HighExpenseAlertTzs { get; set; } = 100000m;
    public int BranchStaleMinutes { get; set; } = 60;
    public bool RequirePinForManagerApprovals { get; set; } = true;
    public bool RequireReasonForUserDisable { get; set; } = true;
    public int AutoLockIdleMinutes { get; set; } = 15;
}

public sealed class OwnerDelegationSettings
{
    public bool AdminCanManageBranches { get; set; } = false;
    public bool AdminCanManageUsers { get; set; } = true;
    public bool AdminCanConfigurePrinters { get; set; } = true;
    public bool AdminCanViewAudit { get; set; } = true;
    public string Notes { get; set; } = "";
}

public sealed record OwnerAuditEntry(
    Guid Id,
    Guid ActorId,
    string ActorName,
    string Action,
    string TargetType,
    string TargetName,
    string Reason,
    string BeforeSummary,
    string AfterSummary,
    DateTime CreatedAt);

public sealed record OwnerRoleMatrixEntry(
    string RoleKey,
    string DisplayName,
    string Scope,
    List<string> Allowed,
    List<string> Restricted);

public static class OwnerGovernanceRules
{
    public static List<OwnerRoleMatrixEntry> BuildRolesMatrix() =>
    [
        new(
            "Owner",
            "Owner / Managing Director",
            "All branches (Group)",
            [
                "Executive overview & 5 BI charts across branches",
                "Read-only Money, Debts, Stock, Purchases & Manager decisions",
                "9 Owner reports (PDF, Excel, A4, 80 mm) & full audit trail",
                "Branch governance, User access, Policies & Admin delegation"
            ],
            [
                "Daily operational approvals (Waiter, Cashier, Storekeeper)",
                "POS order taking, cash collection or stock receiving"
            ]),
        new(
            "Manager",
            "Operations Manager / Supervisor",
            "Assigned branch",
            [
                "Unified approval inbox (Waiter, Cashier, Storekeeper) with PIN",
                "Bill adjustments (Void, Discount, Move table, Change waiter)",
                "Shift extensions, account unlock/PIN reset & separate Staff debts",
                "7 Manager reports & branch audit trail"
            ],
            [
                "Self-approval of own submissions",
                "Group branch creation or Owner delegation policy changes"
            ]),
        new(
            "Storekeeper",
            "Main Store Manager",
            "Assigned branch store",
            [
                "Receive stock (packaging conversion, drafts, Pending manager approval)",
                "Post one-way transfers from Stoo kuu to Bar/Kitchen",
                "Stock balances, counts, damage/wastage submissions",
                "Register/edit products & categories; 12 store reports"
            ],
            [
                "Self-approving receivings, counts, damages or deletions",
                "Cash handling, bill settlement or staff account administration"
            ]),
        new(
            "Cashier",
            "Cashier",
            "Assigned branch",
            [
                "Receive waiter cashouts (Cash, M-Pesa, etc.) & signed bills",
                "Customer signed accounts & debt payments (oldest first)",
                "Request expenses & confirm payout after manager approval",
                "8 Cashier reports (PDF, Excel, 80 mm)"
            ],
            [
                "Approving own requests, signed bills, discounts or differences",
                "Payroll, supplier AP payments or stock adjustments"
            ]),
        new(
            "Waiter",
            "Waiter / Floor Staff",
            "Assigned branch",
            [
                "Create & append customer orders",
                "Print customer bills & view own bills",
                "Submit adjustment requests to Manager"
            ],
            [
                "Settling/closing bills as cashier or receiving cash handovers",
                "Approving voids/discounts or accessing store inventory"
            ]),
        new(
            "Admin",
            "System Administrator",
            "Per Owner delegation",
            [
                "Workstation, printer & sync health configuration",
                "User/branch administration when delegated by Owner",
                "Security & audit inspection"
            ],
            [
                "Actions outside Owner delegation settings",
                "Un-audited financial or stock adjustments"
            ])
    ];
}
