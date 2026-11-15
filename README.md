# Magique Business OS (MBOS)

> **Enterprise Asset Tracking, Bar Inventory Control & Corporate Billing Operating System**  
> Developed for **Magique Group / Magical Network**.

---

## 🛠 Official Enterprise Tech Stack

| Layer | Technology | Deployment & Execution Profile |
| :--- | :--- | :--- |
| **Frontend (UI / Client)** | **Flutter (Dart 3.5+)** | • **Active Target:** Web (Chrome) for rapid iteration bypassing Windows C++ Build Tools.<br>• **Multi-target Ready:** Windows Desktop (`.exe`), Android Scanners / Tablets (`.apk`), and Web. |
| **Backend (API & Logic)** | **C# .NET 8 (ASP.NET Core)** | • Clean Architecture Web API & MediatR.<br>• **SignalR Hubs:** Sub-second real-time push for Waiter POS $\rightarrow$ Bar Display System (BDS).<br>• **BackgroundServices:** Autonomous Fraud Gap Daemon & Stock Reorder Monitors.<br>• **Security:** Argon2.Net for 4-digit PIN non-repudiation hashing. |
| **Database** | **PostgreSQL 16+** | • **Hosting:** Azure Database for PostgreSQL Flexible Server / Local Docker (`postgres:16-alpine`).<br>• **Atomic Sequences:** Native PostgreSQL sequences (`CACHE 1`) guaranteeing unbroken `INV-YYYY-XXXX` numbering.<br>• **Concurrency:** Pessimistic row locking (`SELECT FOR UPDATE`) for milliliter recipe depletions.<br>• **Audit Trail:** Native `JSONB` for tamper-proof structured event payloads. |
| **Media / Object Storage**| **Azure Blob / S3 / MinIO**| Encrypted cloud bucket storing tamper-proof Master Photos and damage photographic proof. |

---

## 📖 System Architecture & Standard Operating Procedures

Complete technical specifications, mathematical depletion engines, and operational workflows are documented in:

- 🔐 **[IAM_RBAC_ENTERPRISE_PLAN.md](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/IAM_RBAC_ENTERPRISE_PLAN.md)** — Multi-staff RBAC matrix, dual-credential security (Argon2id PINs), hardware terminal binding, and session revocation.
- 💻 **[BACKEND_IMPLEMENTATION_PLAN.md](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/BACKEND_IMPLEMENTATION_PLAN.md)** — C# .NET 8 Clean Architecture blueprint, PostgreSQL schema DDL, SignalR hubs, and background daemons.
- 📋 **[ENTERPRISE_ARCHITECTURE_PLAN.md](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/ENTERPRISE_ARCHITECTURE_PLAN.md)** — Comprehensive specification of all **10 Enterprise Modules**, event integration topologies, and 3-phase delivery roadmap.
- 📘 **[PROJECT_DOCUMENTATION.md](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/PROJECT_DOCUMENTATION.md)** — Complete Standard Operating Procedures (SOPs), cryptographic security models, and operational exception playbooks.

---

## 🏛 The 10 Enterprise Modules at a Glance

| Pillar | # | Module Name | Primary Objective & Mechanism |
| :--- | :---: | :--- | :--- |
| **Pillar 1: Operations & Custody** | 1 | **Asset & Equipment Management** | Tamper-proof 2D barcode, Master Photo baseline, dual-PIN **Digital Handshake**, exception damage billing. |
| | 2 | **Bar Stock & Inventory Control** | 2-Tier GRN receiving, uneditable restock ticketing, recipe auto-depletion, blind shift handover. |
| | 3 | **Front-of-House Waiter POS & BDS** | Interactive floor plan, mobile waiter dispatch, real-time SignalR Bar Display System queue, guest tabs. |
| | 4 | **Maintenance & Asset Depreciation** | Preventive service cycles, maintenance locks, straight-line/declining depreciation, insurance tracking. |
| **Pillar 2: Commerce & Financials**| 5 | **Corporate Invoicing & Billing** | 5-Step wizard, immutable sequential numbering (`INV-YYYY-XXXX`), automated fraud gap daemon, AR aging. |
| | 6 | **Procurement & Vendor PO Engine** | Requisitions to Purchase Orders, vendor price catalogues, **3-Way Matching** (PO $\equiv$ GRN $\equiv$ AP). |
| | 7 | **Employee Liability & Payroll Recovery**| Ingests asset damage and bar shift shortages, handles appeals, automates payroll deduction installments. |
| **Pillar 3: Governance & Security** | 8 | **Executive BI & Telemetry Dashboard**| Single-queue Director approvals (GRNs, voids, appeals), real-time cashflow and field inventory telemetry. |
| | 9 | **IAM, RBAC & PIN Vault** | 11 granular persona tiers, **Argon2id**-hashed PIN credentials, terminal-hardware cryptographic binding. |
| | 10 | **Audit Vault & Legal Non-Repudiation**| Append-only event chaining, SHA-256 binary hash validation, TRA EFD/VFD fiscal compliance readiness. |
