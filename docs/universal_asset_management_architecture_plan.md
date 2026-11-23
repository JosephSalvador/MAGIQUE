# Universal All-In-One Enterprise Asset Management Architecture Plan
## Magique Business OS • Global Benchmark Implementation

> [!NOTE] Executive Summary
> This blueprint provides the complete, production-grade architecture to transform **Magique Asset Management** into a **Universal All-in-One Asset Engine**. It synthesizes the world-class capabilities of **Cheqroom** & **Rentman** (AV/event production & dispatch), **Snipe-IT** & **EZOfficeInventory** (IT hardware & employee custody), **UpKeep** (CMMS, workshop repair & fundi work orders), and **SAP** & **IBM Maximo** (holding fixed-asset depreciation & multi-company consolidation) into a single unified platform.

---

## 1. Universal Asset Taxonomy & Domain Hierarchy

To manage any physical or digital asset across diverse holding entities (Media & Film Studios, Luxury Lounge & Bars, Events & Sound, Logistics Fleet, and Corporate HQ), the system establishes **5 Unified Asset Classes**:

```mermaid
classDiagram
    class AssetItem {
        +UUID id
        +UUID businessUnitId
        +String code
        +String shortTag
        +AssetClass assetClass
        +AssetTrackingType trackingType
        +String name
        +String category
        +AssetStatus status
        +Decimal purchaseCostTzs
        +Decimal currentValuationTzs
        +Decimal salvageValueTzs
        +Int usefulLifeMonths
        +DepreciationMethod depreciationMethod
        +String classAttributesJson
    }

    class MediaProductionGear {
        +String lensMount
        +Int lampHours
        +String sensorFormat
        +String flightCaseNumber
    }

    class ItOfficeHardware {
        +String processor
        +Int ramGb
        +Int storageSsdGb
        +String operatingSystem
        +String macAddress
    }

    class HospitalityMachinery {
        +String powerVoltage
        +String refrigerantGas
        +Int serviceCycleDays
        +DateTime lastSanitationDate
    }

    class VehiclesAndFleet {
        +String registrationPlate
        +String chassisVin
        +Int currentMileageKm
        +Int nextServiceMileageKm
        +DateTime insuranceExpiry
    }

    class BulkConsumables {
        +Int totalQuantity
        +Int availableQuantity
        +Int reorderPoint
        +String unitOfMeasure
    }

    AssetItem <|-- MediaProductionGear : ClassAttributesJson
    AssetItem <|-- ItOfficeHardware : ClassAttributesJson
    AssetItem <|-- HospitalityMachinery : ClassAttributesJson
    AssetItem <|-- VehiclesAndFleet : ClassAttributesJson
    AssetItem <|-- BulkConsumables : ClassAttributesJson
```

---

## 2. Database Architecture & Schema (PostgreSQL + EF Core)

### 2.1 Database Entities & Enums

#### A. New Enums
```csharp
public enum AssetClass
{
    MediaAndProduction = 1,      // Cameras, lenses, lighting, stage sound, drones
    ItAndOffice = 2,             // Laptops, workstations, printers, routers, displays
    HospitalityAndMachinery = 3, // Fridges, ice makers, POS terminals, ACs, generators
    VehiclesAndFleet = 4,        // Vans, trucks, delivery motorbikes, company cars
    BulkAndConsumables = 5       // Cables, clamps, gaffer tape, stands, adaptors
}

public enum DepreciationMethod
{
    None = 0,
    StraightLine = 1,
    DecliningBalance = 2,
    UnitsOfUsage = 3
}

public enum MaintenancePriority
{
    Routine = 1,
    Low = 2,
    High = 3,
    Emergency = 4
}
```

#### B. Extended `AssetItem` Table Schema
```sql
-- PostgreSQL Migration: Universal Asset Core
ALTER TABLE "AssetItems"
ADD COLUMN "AssetClass" INT NOT NULL DEFAULT 1,
ADD COLUMN "DepreciationMethod" INT NOT NULL DEFAULT 1,
ADD COLUMN "UsefulLifeMonths" INT NOT NULL DEFAULT 36,
ADD COLUMN "SalvageValueTzs" NUMERIC(18,2) NOT NULL DEFAULT 0.0,
ADD COLUMN "AccumulatedDepreciationTzs" NUMERIC(18,2) NOT NULL DEFAULT 0.0,
ADD COLUMN "CurrentBookValueTzs" NUMERIC(18,2) NOT NULL DEFAULT 0.0,
ADD COLUMN "LastValuationDate" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN "ClassAttributesJson" JSONB NULL;

CREATE INDEX "IX_AssetItems_AssetClass" ON "AssetItems" ("AssetClass");
CREATE INDEX "IX_AssetItems_ClassAttributes" ON "AssetItems" USING GIN ("ClassAttributesJson");
```

#### C. Dedicated Auxiliary Relational Tables
```sql
-- 1. Fixed Asset Depreciation Ledger (EAM / SAP Compliance)
CREATE TABLE "AssetDepreciationLedgers" (
    "Id" UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    "AssetItemId" UUID NOT NULL REFERENCES "AssetItems"("Id") ON DELETE CASCADE,
    "PeriodYear" INT NOT NULL,
    "PeriodMonth" INT NOT NULL,
    "OpeningBookValueTzs" NUMERIC(18,2) NOT NULL,
    "DepreciationAmountTzs" NUMERIC(18,2) NOT NULL,
    "ClosingBookValueTzs" NUMERIC(18,2) NOT NULL,
    "CalculatedAt" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "UQ_Asset_Period" UNIQUE ("AssetItemId", "PeriodYear", "PeriodMonth")
);

-- 2. Preventive Maintenance & Inspections (CMMS / UpKeep Benchmark)
CREATE TABLE "PreventiveMaintenanceSchedules" (
    "Id" UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    "AssetItemId" UUID NOT NULL REFERENCES "AssetItems"("Id") ON DELETE CASCADE,
    "TaskTitle" VARCHAR(200) NOT NULL,
    "FrequencyIntervalDays" INT NOT NULL DEFAULT 90,
    "MileageIntervalKm" INT NULL,
    "LastCompletedDate" TIMESTAMPTZ NULL,
    "NextDueDate" TIMESTAMPTZ NOT NULL,
    "EstimatedCostTzs" NUMERIC(18,2) NULL,
    "AssignedFundiId" VARCHAR(100) NULL,
    "AssignedFundiName" VARCHAR(200) NULL,
    "AssignedFundiPhone" VARCHAR(50) NULL,
    "IsActive" BOOLEAN NOT NULL DEFAULT TRUE,
    "CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3. Inter-Company Asset Lending & Transfer (Holding Governance)
CREATE TABLE "InterCompanyLendingAgreements" (
    "Id" UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    "AssetItemId" UUID NOT NULL REFERENCES "AssetItems"("Id") ON DELETE RESTRICT,
    "LendingBusinessUnitId" UUID NOT NULL REFERENCES "BusinessUnits"("Id"),
    "BorrowingBusinessUnitId" UUID NOT NULL REFERENCES "BusinessUnits"("Id"),
    "AuthorizedByUserId" UUID NOT NULL,
    "CustodianUserId" UUID NOT NULL,
    "DispatchedAt" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "AgreedReturnDate" TIMESTAMPTZ NOT NULL,
    "ActualReturnedAt" TIMESTAMPTZ NULL,
    "HandshakePinHash" VARCHAR(256) NOT NULL,
    "SecurityStamp" VARCHAR(64) NOT NULL,
    "Status" VARCHAR(50) NOT NULL DEFAULT 'Active'
);
```

---

## 3. Backend Logic & Core Mathematical Algorithms

```mermaid
flowchart TD
    A["Asset Event Trigger"] --> B{"Event Type"}
    
    B -->|"Monthly Tick"| C["Depreciation Algorithm (Straight-Line / Declining)"]
    C --> C1["Update CurrentBookValue & Insert Ledger Row"]
    
    B -->|"Checkout / Lending"| D["Dual-PIN Handshake Algorithm"]
    D --> D1["Verify Argon2id Hash of Custodian PIN"]
    D1 --> D2["Compute SHA-256 Tamper Stamp & Mutate Status"]
    
    B -->|"Mileage / Date Threshold"| E["Preventive Maintenance CMMS Engine"]
    E --> E1["Trigger Work Order & Alert Storekeeper"]
    
    B -->|"Cross-Company Transfer"| F["Holding Isolation & Entity Scoping"]
    F --> F1["Retain Parent Ownership + Update Active BusinessUnit Location"]
```

### 3.1 Algorithm 1: Real-Time Asset Depreciation Engine
Calculates true monthly book value according to International Accounting Standard (IAS 16):

$$\text{Monthly Depreciation} = \frac{\text{Purchase Cost} - \text{Salvage Value}}{\text{Useful Life in Months}}$$

```csharp
public class AssetDepreciationCalculator
{
    public static (decimal monthlyAmount, decimal newBookValue) CalculateStraightLine(
        decimal purchaseCost,
        decimal salvageValue,
        int usefulLifeMonths,
        decimal accumulatedDepreciation)
    {
        if (usefulLifeMonths <= 0) return (0m, purchaseCost);
        
        decimal depreciableBase = Math.Max(0m, purchaseCost - salvageValue);
        decimal monthlyRate = Math.Round(depreciableBase / usefulLifeMonths, 2);
        
        decimal remainingDepreciable = Math.Max(0m, depreciableBase - accumulatedDepreciation);
        decimal monthlyAmount = Math.Min(monthlyRate, remainingDepreciable);
        decimal newBookValue = Math.Max(salvageValue, purchaseCost - (accumulatedDepreciation + monthlyAmount));
        
        return (monthlyAmount, newBookValue);
    }
}
```

### 3.2 Algorithm 2: Argon2id Cryptographic Handshake & Custody Ledger
Prevents equipment theft and unrecorded checkout disputes:
1. Custodian enters 4-digit PIN upon taking physical custody.
2. Verified against Argon2id key derivation function (`memory: 64MB, iterations: 3, parallelism: 1`).
3. Generates cryptographic SHA-256 block linking prior asset state:
   $$\text{BlockHash} = \text{HMAC-SHA256}(\text{AssetId} \parallel \text{CustodianId} \parallel \text{Timestamp} \parallel \text{PreviousStateHash})$$

### 3.3 Algorithm 3: Automated CMMS Maintenance Triggers
Evaluates equipment wear and notifies operators:
* **Vehicles**: When $\text{CurrentMileage} \ge \text{NextServiceMileage} - 500\text{ km}$.
* **Machinery**: When $\text{Today} \ge \text{NextDueDate} - 7\text{ days}$.
* **AV Lighting**: When $\text{LampHours} \ge 90\% \text{ of rated bulb lifespan}$.

---

## 4. Frontend Architecture & Reactive UI (Flutter)

### 4.1 Universal Asset Filter Tabs & Header Controls
Located in [asset_master_tab.dart](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/lib/features/assets/presentation/tabs/asset_master_tab.dart):
* **All Assets** (Combined portfolio)
* **Media & AV** (Cameras, Sound, Lights, Drones)
* **IT & Hardware** (Laptops, Desktops, Servers, Printers)
* **Lounge & Bar Machinery** (Coolers, POS, Ice Machines, ACs)
* **Vehicles & Fleet** (Vans, Trucks, Motorbikes)
* **Bulk & Consumables** (Cables, Stands, Tape, Connectors)

### 4.2 Dynamic Class-Aware Registration Form
In [quick_register_tab.dart](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/lib/features/assets/presentation/tabs/quick_register_tab.dart):
* Selecting **AssetClass** dynamically toggles specialized inputs:
  - **Vehicles**: Plate Number, Mileage (Km), Service Interval, Insurance Expiry.
  - **IT**: Processor, RAM (GB), Storage SSD, Operating System.
  - **Machinery**: Voltage/Phase, Refrigerant Type, Sanitation Interval.
  - **Media**: Lens Mount, Lamp Hours, Flight Case Number.
  - **All**: Barcode scanning, photo upload, purchase price, useful life.

### 4.3 High-Speed Industrial Thermal Label Printing
Using [industrial_label_service.dart](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/lib/core/services/industrial_label_service.dart):
* Generates ZPL (Zebra Programming Language) and ESC/POS thermal formats.
* Compact 1.5" x 1" labels for small camera cables and lenses.
* Full 3" x 2" weather-resistant vinyl labels for flight cases, vehicles, and bar machinery.

---

## 5. Security & Multi-Company Governance

### 5.1 Zero-Trust Scoping & Granular Capabilities
Every asset operation is validated against the user's `UserCapability` matrix:
* `UserCapability.createAssets` &rarr; Can register new items in active business unit.
* `UserCapability.dispatchAssets` &rarr; Requires verified PIN handshake.
* `UserCapability.settleRepairPayment` &rarr; Restricted to Accountants / Managing Directors.
* `UserCapability.viewAssetFinancials` &rarr; Masks financial purchase cost and book value for general staff while displaying technical attributes.

### 5.2 Tamper-Evident Audit Logging
Every asset mutation generates an immutable `SecurityAuditEntry`:
* `ASSET_REGISTERED`, `ASSET_DISPATCHED`, `ASSET_CHECKED_IN`, `MAINTENANCE_TRIGGERED`, `BOOK_VALUE_DEPRECIATED`, `INTERCOMPANY_LENT`.
* Includes user identity, IP address, exact timestamp, and pre/post values.

---

## 6. Execution Roadmap & Deliverables

```mermaid
gantt
    title Universal Asset Management Implementation Roadmap
    dateFormat  YYYY-MM-DD
    section Backend & Database
    Domain Entities & Enums               :done, des1, 2026-11-19, 1d
    EF Core Migrations & PostgreSQL Schema :active, des2, 2026-11-20, 2d
    Depreciation & CMMS Business Logic    :des3, 2026-11-22, 2d
    section Frontend & Mobile
    AssetClass Tabs & Dynamic UI          :active, des4, 2026-11-20, 2d
    Class-Specific Form Fields            :des5, 2026-11-22, 2d
    Thermal Barcode / QR Generator Update :des6, 2026-11-24, 1d
    section Testing & Security
    Granular IAM & PIN Verification Tests :des7, 2026-11-25, 1d
    Full End-to-End Regression Suite      :des8, 2026-11-26, 1d
```

| Phase | Milestone | Deliverable |
| :--- | :--- | :--- |
| **Phase 1** | **Database & Domain Expansion** | `AssetClass` enums, polymorphic `ClassAttributesJson`, depreciation ledger table, and EF Core migration. |
| **Phase 2** | **Backend Calculation Engine** | Depreciation calculation service, CMMS maintenance alert triggers, and inter-company lending endpoints in .NET 9 API. |
| **Phase 3** | **Flutter Data Models & State** | Update `AssetItem` in Dart with `assetClass`, `depreciationMethod`, and dynamic class properties in `AppState`. |
| **Phase 4** | **Dynamic Context-Aware UI** | Filter tabs on asset master screen, class-specific fields in registration modal, and holding portfolio valuation breakdowns. |
| **Phase 5** | **Testing & Verification** | Unit tests for depreciation math, widget tests for mobile layout, and zero-error `flutter analyze` & `dotnet test`. |
