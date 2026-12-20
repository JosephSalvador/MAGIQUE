using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable
namespace Magique.Infrastructure.Persistence.Migrations;

[DbContext(typeof(MagiqueDbContext))]
[Migration("20261220090000_AllowAuditedEmergencyStock")]
public class AllowAuditedEmergencyStock : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("""
            ALTER TABLE hospitality.station_stock_balances DROP CONSTRAINT ck_station_reserved_stock;
            ALTER TABLE hospitality.station_stock_balances ADD CONSTRAINT ck_station_reserved_stock
                CHECK ("ReservedUnits" >= 0 AND ("ReservedUnits" = 0 OR "SealedUnits" + "OpenFraction" >= "ReservedUnits"));
            ALTER TABLE hospitality.kitchen_batches DROP CONSTRAINT ck_kitchen_reserved_stock;
            ALTER TABLE hospitality.kitchen_batches ADD CONSTRAINT ck_kitchen_reserved_stock
                CHECK ("ReservedPortions" >= 0 AND ("ReservedPortions" = 0 OR "RemainingPortions" >= "ReservedPortions"));
            """);
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("""
            ALTER TABLE hospitality.station_stock_balances DROP CONSTRAINT ck_station_reserved_stock;
            ALTER TABLE hospitality.station_stock_balances ADD CONSTRAINT ck_station_reserved_stock
                CHECK ("ReservedUnits" >= 0 AND "SealedUnits" + "OpenFraction" >= "ReservedUnits");
            ALTER TABLE hospitality.kitchen_batches DROP CONSTRAINT ck_kitchen_reserved_stock;
            ALTER TABLE hospitality.kitchen_batches ADD CONSTRAINT ck_kitchen_reserved_stock
                CHECK ("ReservedPortions" >= 0 AND "RemainingPortions" >= "ReservedPortions");
            """);
    }
}
