using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

namespace Magique.Infrastructure.Persistence.Migrations;

[DbContext(typeof(MagiqueDbContext))]
[Migration("20261219000300_AddBarSplitBills")]
public class AddBarSplitBills : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("""
            CREATE TABLE hospitality.bar_split_bills (
              "Id" uuid PRIMARY KEY, "BusinessUnitId" uuid NOT NULL,
              "BarOrderId" uuid NOT NULL REFERENCES hospitality.bar_orders("Id"),
              "Label" varchar(80) NOT NULL, "LinesJson" text NOT NULL,
              "AmountTzs" numeric(18,2) NOT NULL CHECK ("AmountTzs" > 0),
              "Paid" boolean NOT NULL, "CreatedAt" timestamp with time zone NOT NULL
            );
            CREATE INDEX "IX_bar_split_bills_order" ON hospitality.bar_split_bills ("BarOrderId");
            """);
    }
    protected override void Down(MigrationBuilder migrationBuilder) =>
        migrationBuilder.Sql("DROP TABLE hospitality.bar_split_bills;");
}
