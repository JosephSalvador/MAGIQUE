using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class CashierOrderReportingFields : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.EnsureSchema(
                name: "sync");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_station_tickets ADD COLUMN IF NOT EXISTS \"LastPrintAttemptAtUtc\" timestamp without time zone;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_station_tickets ADD COLUMN IF NOT EXISTS \"LastPrintError\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_station_tickets ADD COLUMN IF NOT EXISTS \"PrintStatus\" text NOT NULL DEFAULT '';");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"ClientRequestId\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"DestinationLocationName\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"IssuedValueTzs\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"Note\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"ReferenceNumber\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"RequestedValueTzs\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"SourceLocationName\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS \"UnitCostTzs\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS \"BusinessDate\" date;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS \"CustomerBillPrintCount\" integer NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS \"PaymentReceiptPrintCount\" integer NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS \"ReportingShiftName\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS \"StaffDutySessionId\" uuid;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"DiscountApprovedByUserId\" uuid;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"DiscountPercent\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"DiscountReason\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"DiscountTzs\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"ParentBrokenFromItemId\" uuid;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"StockDeducted\" boolean NOT NULL DEFAULT false;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"StockReversalReason\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_order_items ADD COLUMN IF NOT EXISTS \"StockReversed\" boolean NOT NULL DEFAULT false;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"CheckedByName\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"ClientRequestId\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"DeliveryDateUtc\" timestamp without time zone;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"Note\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"PackSize\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"PayDateUtc\" timestamp without time zone;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"PiecesCount\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"PreparedByName\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"ReceivingLocationId\" uuid;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"ReceivingLocationName\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"ReferenceNumber\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"TaxAmountTzs\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS \"TaxPercent\" numeric NOT NULL DEFAULT 0;");

            migrationBuilder.AlterColumn<Guid>(
                name: "BarStationId",
                schema: "hospitality",
                table: "bar_breakage_records",
                type: "uuid",
                nullable: true,
                oldClrType: typeof(Guid),
                oldType: "uuid");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_breakage_records ADD COLUMN IF NOT EXISTS \"BatchNumber\" text;");

            migrationBuilder.Sql("ALTER TABLE hospitality.bar_breakage_records ADD COLUMN IF NOT EXISTS \"LocationName\" text;");

            // Sync tables already exist from AddTwoWaySyncInfrastructure (raw SQL).

        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "LastPrintAttemptAtUtc",
                schema: "hospitality",
                table: "bar_station_tickets");

            migrationBuilder.DropColumn(
                name: "LastPrintError",
                schema: "hospitality",
                table: "bar_station_tickets");

            migrationBuilder.DropColumn(
                name: "PrintStatus",
                schema: "hospitality",
                table: "bar_station_tickets");

            migrationBuilder.DropColumn(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "DestinationLocationName",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "IssuedValueTzs",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "Note",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "ReferenceNumber",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "RequestedValueTzs",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "SourceLocationName",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "UnitCostTzs",
                schema: "hospitality",
                table: "bar_restock_transfers");

            migrationBuilder.DropColumn(
                name: "BusinessDate",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "CustomerBillPrintCount",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "PaymentReceiptPrintCount",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "ReportingShiftName",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "StaffDutySessionId",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "DiscountApprovedByUserId",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "DiscountPercent",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "DiscountReason",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "DiscountTzs",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "ParentBrokenFromItemId",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "StockDeducted",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "StockReversalReason",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "StockReversed",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "CheckedByName",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "DeliveryDateUtc",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "Note",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "PackSize",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "PayDateUtc",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "PiecesCount",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "PreparedByName",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "ReceivingLocationId",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "ReceivingLocationName",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "ReferenceNumber",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "TaxAmountTzs",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "TaxPercent",
                schema: "hospitality",
                table: "bar_grn_receipts");

            migrationBuilder.DropColumn(
                name: "BatchNumber",
                schema: "hospitality",
                table: "bar_breakage_records");

            migrationBuilder.DropColumn(
                name: "LocationName",
                schema: "hospitality",
                table: "bar_breakage_records");

            migrationBuilder.AlterColumn<Guid>(
                name: "BarStationId",
                schema: "hospitality",
                table: "bar_breakage_records",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
                oldClrType: typeof(Guid),
                oldType: "uuid",
                oldNullable: true);
        }
    }
}
