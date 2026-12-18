using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
namespace Magique.Infrastructure.Persistence.Migrations;

[DbContext(typeof(MagiqueDbContext))]
[Migration("20261218181000_TicketBills")]
public sealed class TicketBills : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder) => migrationBuilder.Sql("""
        ALTER TABLE hospitality.bar_station_tickets
          ADD COLUMN "BillSnapshot" text, ADD COLUMN "PrintToken" text,
          ADD COLUMN "PrintHistory" text, ADD COLUMN "PrepPhase" text;
        CREATE INDEX ix_pending_bar_print ON hospitality.bar_station_tickets ("BusinessUnitId","BarStationId","IssuedAt")
          WHERE "BillSnapshot" IS NOT NULL AND "PrintedCount" = 0;
        """);
    protected override void Down(MigrationBuilder migrationBuilder) => migrationBuilder.Sql("""
        DROP INDEX hospitality.ix_pending_bar_print;
        ALTER TABLE hospitality.bar_station_tickets
          DROP COLUMN "BillSnapshot", DROP COLUMN "PrintToken", DROP COLUMN "PrintHistory", DROP COLUMN "PrepPhase";
        """);
}
