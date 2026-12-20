using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable
namespace Magique.Infrastructure.Persistence.Migrations;

public partial class AddTerminalStockAllocations : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("""
            ALTER TABLE hospitality.station_stock_balances ADD COLUMN "ReservedUnits" numeric(18,4) NOT NULL DEFAULT 0;
            ALTER TABLE hospitality.station_stock_balances ADD CONSTRAINT ck_station_reserved_stock CHECK ("ReservedUnits" >= 0 AND "SealedUnits" + "OpenFraction" >= "ReservedUnits");
            ALTER TABLE hospitality.kitchen_batches ADD COLUMN "ReservedPortions" integer NOT NULL DEFAULT 0;
            ALTER TABLE hospitality.kitchen_batches ADD CONSTRAINT ck_kitchen_reserved_stock CHECK ("ReservedPortions" >= 0 AND "RemainingPortions" >= "ReservedPortions");
            ALTER TABLE hospitality.bar_order_items ADD COLUMN "OfflineStockDeducted" boolean NOT NULL DEFAULT false;
            CREATE TABLE hospitality.bar_terminal_stock_allocations (
                "Id" uuid PRIMARY KEY,
                "BusinessUnitId" uuid NOT NULL,
                "DeviceId" varchar(80) NOT NULL,
                "BarProductId" uuid NOT NULL,
                "StationStockBalanceId" uuid REFERENCES hospitality.station_stock_balances("Id") ON DELETE RESTRICT,
                "KitchenBatchId" uuid REFERENCES hospitality.kitchen_batches("Id") ON DELETE RESTRICT,
                "RemainingUnits" numeric(18,4) NOT NULL CHECK ("RemainingUnits" >= 0),
                "UpdatedAt" timestamp without time zone NOT NULL,
                CONSTRAINT ck_allocation_source CHECK (("StationStockBalanceId" IS NULL) <> ("KitchenBatchId" IS NULL))
            );
            CREATE INDEX "IX_bar_terminal_stock_allocations_BusinessUnitId_DeviceId" ON hospitality.bar_terminal_stock_allocations("BusinessUnitId", "DeviceId");
            CREATE INDEX "IX_bar_terminal_stock_allocations_StationStockBalanceId" ON hospitality.bar_terminal_stock_allocations("StationStockBalanceId");
            CREATE INDEX "IX_bar_terminal_stock_allocations_KitchenBatchId" ON hospitality.bar_terminal_stock_allocations("KitchenBatchId");
            """);
    }
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("""
            DO $$ BEGIN
              IF EXISTS (SELECT 1 FROM hospitality.bar_terminal_stock_allocations WHERE "RemainingUnits" > 0)
              THEN RAISE EXCEPTION 'Release all terminal allocations before rollback'; END IF;
            END $$;
            DROP TABLE hospitality.bar_terminal_stock_allocations;
            ALTER TABLE hospitality.station_stock_balances DROP CONSTRAINT ck_station_reserved_stock;
            ALTER TABLE hospitality.station_stock_balances DROP COLUMN "ReservedUnits";
            ALTER TABLE hospitality.kitchen_batches DROP CONSTRAINT ck_kitchen_reserved_stock;
            ALTER TABLE hospitality.kitchen_batches DROP COLUMN "ReservedPortions";
            ALTER TABLE hospitality.bar_order_items DROP COLUMN "OfflineStockDeducted";
            """);
    }
}
