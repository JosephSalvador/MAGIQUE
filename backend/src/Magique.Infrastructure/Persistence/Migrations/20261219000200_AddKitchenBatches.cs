using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

namespace Magique.Infrastructure.Persistence.Migrations;

[DbContext(typeof(MagiqueDbContext))]
[Migration("20261219000200_AddKitchenBatches")]
public class AddKitchenBatches : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("""
            CREATE TABLE hospitality.kitchen_batches (
              "Id" uuid PRIMARY KEY, "BusinessUnitId" uuid NOT NULL, "BarProductId" uuid NOT NULL,
              "InputQuantity" numeric(18,4) NOT NULL, "InputUnit" varchar(32) NOT NULL,
              "ProducedPortions" integer NOT NULL, "RemainingPortions" integer NOT NULL,
              "CreatedBy" uuid NOT NULL, "CreatedAt" timestamp with time zone NOT NULL,
              CHECK ("InputQuantity" > 0 AND "ProducedPortions" > 0 AND "RemainingPortions" BETWEEN 0 AND "ProducedPortions")
            );
            CREATE INDEX "IX_kitchen_batches_scope" ON hospitality.kitchen_batches ("BusinessUnitId", "BarProductId", "CreatedAt");
            CREATE TABLE hospitality.kitchen_portion_allocations (
              "Id" uuid PRIMARY KEY, "KitchenBatchId" uuid NOT NULL REFERENCES hospitality.kitchen_batches("Id"),
              "OrderItemId" uuid NOT NULL, "Portions" integer NOT NULL CHECK ("Portions" > 0), "Restored" boolean NOT NULL
            );
            CREATE INDEX "IX_kitchen_portion_allocations_order" ON hospitality.kitchen_portion_allocations ("OrderItemId");
            """);
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("DROP TABLE hospitality.kitchen_portion_allocations; DROP TABLE hospitality.kitchen_batches;");
    }
}
