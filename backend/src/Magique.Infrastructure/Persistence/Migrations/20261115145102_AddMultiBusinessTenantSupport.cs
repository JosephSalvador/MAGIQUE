using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddMultiBusinessTenantSupport : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                table: "employee_users",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "BusinessUnitName",
                table: "employee_users",
                type: "character varying(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "OfficeLocation",
                table: "employee_users",
                type: "character varying(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "Scope",
                table: "employee_users",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                table: "asset_requests",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"));

            migrationBuilder.AddColumn<string>(
                name: "BusinessUnitName",
                table: "asset_requests",
                type: "character varying(128)",
                maxLength: 128,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "OfficeLocation",
                table: "asset_requests",
                type: "character varying(128)",
                maxLength: 128,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                table: "asset_items",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"));

            migrationBuilder.AddColumn<string>(
                name: "BusinessUnitName",
                table: "asset_items",
                type: "character varying(128)",
                maxLength: 128,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "OfficeLocation",
                table: "asset_items",
                type: "character varying(128)",
                maxLength: 128,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                table: "asset_checkout_logs",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"));

            migrationBuilder.AddColumn<string>(
                name: "BusinessUnitName",
                table: "asset_checkout_logs",
                type: "character varying(128)",
                maxLength: 128,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "OfficeLocation",
                table: "asset_checkout_logs",
                type: "character varying(128)",
                maxLength: 128,
                nullable: false,
                defaultValue: "");

            migrationBuilder.CreateTable(
                name: "business_units",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    BusinessType = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    OfficeLocation = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    TaxIdentificationNumber = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    Currency = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_business_units", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_business_units_Code",
                table: "business_units",
                column: "Code",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "business_units");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                table: "employee_users");

            migrationBuilder.DropColumn(
                name: "BusinessUnitName",
                table: "employee_users");

            migrationBuilder.DropColumn(
                name: "OfficeLocation",
                table: "employee_users");

            migrationBuilder.DropColumn(
                name: "Scope",
                table: "employee_users");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                table: "asset_requests");

            migrationBuilder.DropColumn(
                name: "BusinessUnitName",
                table: "asset_requests");

            migrationBuilder.DropColumn(
                name: "OfficeLocation",
                table: "asset_requests");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "BusinessUnitName",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "OfficeLocation",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "BusinessUnitName",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "OfficeLocation",
                table: "asset_checkout_logs");
        }
    }
}
