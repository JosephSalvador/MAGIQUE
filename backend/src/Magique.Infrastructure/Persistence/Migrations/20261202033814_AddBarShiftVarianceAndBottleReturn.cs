using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddBarShiftVarianceAndBottleReturn : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(@"
                ALTER TABLE hospitality.bar_shifts ADD COLUMN IF NOT EXISTS ""OpeningCashFloatTzs"" numeric NOT NULL DEFAULT 0;
                ALTER TABLE hospitality.bar_shifts ADD COLUMN IF NOT EXISTS ""OvernightVarianceCostTzs"" numeric NOT NULL DEFAULT 0;
                ALTER TABLE hospitality.bar_shifts ADD COLUMN IF NOT EXISTS ""OvernightVarianceUnits"" numeric NOT NULL DEFAULT 0;
                ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS ""ReceiverPinConfirmed"" text;
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""RequiresEmptyBottleReturn"" boolean NOT NULL DEFAULT TRUE;
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "OpeningCashFloatTzs",
                schema: "hospitality",
                table: "bar_shifts");

            migrationBuilder.DropColumn(
                name: "OvernightVarianceCostTzs",
                schema: "hospitality",
                table: "bar_shifts");

            migrationBuilder.DropColumn(
                name: "OvernightVarianceUnits",
                schema: "hospitality",
                table: "bar_shifts");

            migrationBuilder.DropColumn(
                name: "ReceiverPinConfirmed",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "RequiresEmptyBottleReturn",
                schema: "hospitality",
                table: "bar_products");
        }
    }
}
