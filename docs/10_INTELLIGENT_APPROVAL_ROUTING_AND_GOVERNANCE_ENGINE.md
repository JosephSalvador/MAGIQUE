# 10. Intelligent Hierarchical Approval Routing Engine (ARIE) & Governance Matrix
## Magique Business OS — Multi-Subsidiary Delegation of Authority (DOA) Architecture

---

## 1. Overview & Business Objectives

In an enterprise group holding structure like **Magique Group**—comprising diverse operating subsidiaries including **Magique Media & Film Studios Ltd**, **Magique Lounge & High Spirits**, and **Magique Events & Sound Ltd**—requisitions and operational authorizations cannot be routed through a flat or static queue.

A field technician requisitioning standard cables within their own department requires fundamentally different authorization from borrowing a 45,000,000 TZS RED Cinema camera package, transferring high-value sound equipment across distinct legal subsidiaries, or committing capital expenditures.

The **Intelligent Approval Routing Engine (ARIE)** provides an automated, context-aware **Delegation of Authority (DOA)** workflow that dynamically routes business requests to the exact responsible authority, enforces 4-digit Step-Up PIN digital signatures, supports SLA-driven automated escalations, and preserves an immutable cryptographic audit trail.

---

## 2. Delegation of Authority (DOA) Matrix

The table below defines the authority tiers governing all asset requisitions, stock movements, and financial commitments:

| Tier / Level | Threshold (TZS) | Trigger Criteria | Approver Authority | Scope & Governance |
| :--- | :--- | :--- | :--- | :--- |
| **Level 1: Operational** | `< 1,000,000 TZS` | Routine department tools, standard consumables, daily gear dispatch. | **Head of Department (HOD)** | Department scope only (`Department.ManagerUserId`). Direct supervisor assigned to requester. |
| **Level 2: Tactical** | `1,000,000 – 5,000,000 TZS` | Medium-value equipment, inter-department borrowing within same subsidiary, repairs. | **Subsidiary General Manager / Business Unit Head** | Subsidiary scope (`MQ-MEDIA`, `MQ-LOUNGE`, `MQ-EVENTS`). |
| **Level 3: Strategic** | `> 5,000,000 TZS` | High-value cinema gear, line-array audio rigs, capital purchases, long-term reservations (> 7 days). | **Group Managing Director (Executive MD)** + **Finance Head** | Group holding scope. Cryptographic non-repudiation PIN signature required. |
| **Cross-Company (Inter-BU)** | *Any Value* | Assets owned by Subsidiary A requested by Staff in Subsidiary B. | **Dual Sign-off**: Lending Subsidiary MD + Borrowing Subsidiary MD | Creates inter-company transfer agreement, insurance coverage record, and internal lease ledger. |
| **Level 4: Custodial Fulfillment** | *Physical Stage* | After all required management approvals are sealed. | **Asset Storekeeper / Main Store Manager** | Inspects physical serials, validates condition, signs Gate Pass Waybill via Two-Party PIN Handshake. |

---

## 3. Intelligent Routing Flowchart

```mermaid
flowchart TD
    Start([Employee Submits Request]) --> Engine[Intelligent Routing Engine]
    
    subgraph Routing Intelligence Evaluation
        Engine --> Rule1{Cross-Subsidiary?}
        Engine --> Rule2{Financial Value Tier}
        Engine --> Rule3{Requester Department}
    end

    Rule3 -->|Tier 1: < 1M TZS & Same Dept| HOD[Level 1: Head of Department]
    Rule2 -->|Tier 2: 1M - 5M TZS| SubGM[Level 2: Subsidiary General Manager]
    Rule1 -->|Yes: Inter-Company Lending| GroupMD[Level 3: Group Managing Director]
    Rule2 -->|Tier 3: > 5M TZS Capital Assets| GroupMD
    
    HOD -->|Approved with PIN| CheckNext1{Requires Level 2?}
    CheckNext1 -->|No| Store[Level 4: Storekeeper / Fulfillment]
    CheckNext1 -->|Yes| SubGM
    
    SubGM -->|Approved with PIN| CheckNext2{Requires Level 3?}
    CheckNext2 -->|No| Store
    CheckNext2 -->|Yes| GroupMD
    
    GroupMD -->|Approved with PIN| Store
    Store -->|Dual-PIN Handshake| Dispatched([Asset Dispatched & Waybill Sealed])

    HOD -->|Rejected with PIN| Terminated([Request Rejected & Archived])
    SubGM -->|Rejected with PIN| Terminated
    GroupMD -->|Rejected with PIN| Terminated
```

---

## 4. End-to-End Approval Lifecycle & Handshake

```mermaid
sequenceDiagram
    autonumber
    actor Employee as Staff Requester
    participant API as Request Routing Engine
    participant DB as PostgreSQL Database
    participant HOD as Department Head
    participant GM as Subsidiary GM
    participant MD as Group Managing Director
    participant Store as Asset Storekeeper

    Employee->>API: Submit Requisition (Asset, Dates, Purpose)
    API->>DB: Fetch Requester HOD, Asset Owner BU, Asset Value
    API->>API: Evaluate DOA Matrix & Build Workflow Stages
    
    alt Standard Tier (< 1M TZS, Intra-BU)
        API->>HOD: Push Notification "Requisition AR-2026-041 Pending Your Approval"
        HOD->>API: Approve with Step-Up PIN
        API->>Store: Route to Storekeeper for Dispatch
    else High Value or Cross-BU (> 5M TZS or Inter-Company)
        API->>HOD: Route to HOD (Stage 1 of 3)
        HOD->>API: Level 1 Endorsed with PIN
        API->>GM: Escalate to Subsidiary GM (Stage 2 of 3)
        GM->>API: Level 2 Approved with PIN
        API->>MD: Escalate to Group Managing Director (Stage 3 of 3)
        MD->>API: Level 3 Executive Approved with PIN
        API->>Store: Route to Storekeeper for Physical Checkout Handshake
    end
    
    Store->>API: Dual-PIN Gate Pass Handshake (Storekeeper + Recipient)
    API->>DB: Update Status to CheckedOut & Issue Road Gate Pass
```

---

## 5. Domain Entities & Database Schema

To be implemented when scheduled:

```csharp
namespace Magique.Domain.Entities;

public enum ApprovalStageStatus
{
    Pending = 0,
    Approved = 1,
    Rejected = 2,
    Skipped = 3
}

public class RequestApprovalStage
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid RequestId { get; set; } // Foreign Key to AssetRequest / PurchaseRequest
    public int StageOrder { get; set; } // 1, 2, 3...
    public string StageName { get; set; } = string.Empty; // e.g. "Department Head Sign-off", "Subsidiary GM Review", "Group MD Authorization"

    // Target Approver Specifications
    public Guid? AssignedUserId { get; set; } // Specific user (e.g. direct HOD)
    public UserRole? RequiredRole { get; set; } // Or any user holding this role
    public Guid BusinessUnitId { get; set; } // Scope (Subsidiary or Group)
    public bool IsCurrentActiveStage { get; set; } = false;

    // Execution Audit
    public ApprovalStageStatus Status { get; set; } = ApprovalStageStatus.Pending;
    public Guid? ReviewedByUserId { get; set; }
    public string? ReviewedByName { get; set; }
    public DateTime? ReviewedAt { get; set; }
    public string? ReviewerNotes { get; set; }
    public bool SignedWithPin { get; set; } = false;

    // SLA & Auto-Escalation
    public DateTime DueAt { get; set; }
    public bool IsEscalated { get; set; } = false;
}
```

---

## 6. Key Governance Rules

1. **Deterministic Line-Manager Binding**:
   - Every department links to a designated Head of Department via `Department.ManagerUserId`. When an employee submits a requisition, Stage 1 is automatically bound directly to that specific user ID.
2. **Step-Up PIN Verification at Every Stage**:
   - No leader can approve by a simple click; all approvals require the 4-digit security PIN validated against Argon2id hashes via `IStepUpPinVerifier`.
3. **Automated SLA Escalation**:
   - If an HOD does not review an urgent request within 24 hours, the engine issues a warning alert and escalates the pending item to the Subsidiary General Manager.
4. **Out-of-Office (OOO) Delegation**:
   - A leader may delegate authority to an acting deputy with start and end dates without sharing credentials or security PINs.
5. **Interactive UI Progress Stepper**:
   - Requisition cards display visual breadcrumbs indicating current progress:
     ```text
     [✓ HOD Endorsed] ──▶ [● Subsidiary GM Review] ──▶ [○ Group MD] ──▶ [○ Store Dispatch]
     ```
