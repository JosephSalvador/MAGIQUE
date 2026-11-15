using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddPragmaticAssetManagement : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "AvailableQuantity",
                table: "asset_items",
                type: "integer",
                nullable: false,
                defaultValue: 1);

            migrationBuilder.AddColumn<string>(
                name: "CurrentProjectName",
                table: "asset_items",
                type: "character varying(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CurrentPurpose",
                table: "asset_items",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "DamagePendingAssessment",
                table: "asset_items",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<decimal>(
                name: "LastRepairCostTzs",
                table: "asset_items",
                type: "numeric(15,2)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "LastRepairInvoiceRef",
                table: "asset_items",
                type: "character varying(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PendingRepairNotes",
                table: "asset_items",
                type: "character varying(2048)",
                maxLength: 2048,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PendingRepairPhotoUrl",
                table: "asset_items",
                type: "character varying(1024)",
                maxLength: 1024,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ShortTag",
                table: "asset_items",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "StorageLocationNote",
                table: "asset_items",
                type: "character varying(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "TotalQuantity",
                table: "asset_items",
                type: "integer",
                nullable: false,
                defaultValue: 1);

            migrationBuilder.AddColumn<string>(
                name: "TrackingType",
                table: "asset_items",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<decimal>(
                name: "ActualRepairCostTzs",
                table: "asset_checkout_logs",
                type: "numeric(15,2)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ConditionAtReturn",
                table: "asset_checkout_logs",
                type: "character varying(512)",
                maxLength: 512,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ProjectOrGigName",
                table: "asset_checkout_logs",
                type: "character varying(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PurposeType",
                table: "asset_checkout_logs",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<int>(
                name: "QuantityCheckedOut",
                table: "asset_checkout_logs",
                type: "integer",
                nullable: false,
                defaultValue: 1);

            migrationBuilder.AddColumn<int>(
                name: "QuantityReturned",
                table: "asset_checkout_logs",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "RepairInvoiceRef",
                table: "asset_checkout_logs",
                type: "character varying(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "RepairSettledAt",
                table: "asset_checkout_logs",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ShortTag",
                table: "asset_checkout_logs",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.CreateIndex(
                name: "IX_asset_items_ShortTag",
                table: "asset_items",
                column: "ShortTag");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_asset_items_ShortTag",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "AvailableQuantity",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "CurrentProjectName",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "CurrentPurpose",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "DamagePendingAssessment",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "LastRepairCostTzs",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "LastRepairInvoiceRef",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "PendingRepairNotes",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "PendingRepairPhotoUrl",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "ShortTag",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "StorageLocationNote",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "TotalQuantity",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "TrackingType",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "ActualRepairCostTzs",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "ConditionAtReturn",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "ProjectOrGigName",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "PurposeType",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "QuantityCheckedOut",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "QuantityReturned",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "RepairInvoiceRef",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "RepairSettledAt",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "ShortTag",
                table: "asset_checkout_logs");
        }
    }
}
