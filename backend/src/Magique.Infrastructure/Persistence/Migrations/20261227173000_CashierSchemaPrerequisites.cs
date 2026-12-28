using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

namespace Magique.Infrastructure.Persistence.Migrations;

/// <summary>Reconciles existing model fields omitted from older migration snapshots.
/// IF NOT EXISTS also supports office servers where the repair was already applied.</summary>
[DbContext(typeof(MagiqueDbContext))]
[Migration("20261227173000_CashierSchemaPrerequisites")]
public sealed class CashierSchemaPrerequisites : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder) => migrationBuilder.Sql("""
        ALTER TABLE org.business_units ADD COLUMN IF NOT EXISTS "Category" varchar(64) NOT NULL DEFAULT 'Corporate';
        ALTER TABLE org.business_units ADD COLUMN IF NOT EXISTS "EnabledModulesCsv" varchar(512) NOT NULL DEFAULT 'FinanceAccounting,AssetManagement,InvoiceManagement,UsersAccess,AuditLogs,Settings';
        ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS "AssignedCategory" text;
        ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS "BarDutyBlockReason" text;
        ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS "IsBarDutyBlocked" boolean NOT NULL DEFAULT false;
        ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS "LockedByName" text;
        ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS "LockedByUserId" uuid;
        ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS "LockedUntilUtc" timestamp without time zone;
        ALTER TABLE hospitality.venue_zones ADD COLUMN IF NOT EXISTS "DefaultBarStationId" uuid;
        CREATE TABLE IF NOT EXISTS hospitality.pos_terminals (
            "Id" uuid PRIMARY KEY, "BusinessUnitId" uuid NOT NULL, "BarStationId" uuid,
            "TerminalCode" varchar(64) NOT NULL, "Name" varchar(128) NOT NULL, "DeviceToken" varchar(128) NOT NULL,
            "PairingCode" varchar(16), "PairingCodeExpiresAt" timestamp without time zone,
            "IsPaired" boolean NOT NULL DEFAULT false, "IsActive" boolean NOT NULL DEFAULT true,
            "RegisteredByUserId" uuid, "PairedAt" timestamp without time zone,
            "LastSeenAt" timestamp without time zone, "CreatedAt" timestamp without time zone NOT NULL
        );
        CREATE INDEX IF NOT EXISTS "IX_pos_terminals_BusinessUnitId" ON hospitality.pos_terminals ("BusinessUnitId");
        CREATE UNIQUE INDEX IF NOT EXISTS "IX_pos_terminals_DeviceToken" ON hospitality.pos_terminals ("DeviceToken");
        CREATE INDEX IF NOT EXISTS "IX_pos_terminals_PairingCode" ON hospitality.pos_terminals ("PairingCode");
        """);
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        // Older servers may already own these fields. Keep their operational data on rollback.
    }
}
