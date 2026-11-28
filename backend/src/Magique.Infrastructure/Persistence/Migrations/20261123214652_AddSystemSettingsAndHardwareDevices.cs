using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddSystemSettingsAndHardwareDevices : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "hardware_devices",
                schema: "org",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    LocationId = table.Column<Guid>(type: "uuid", nullable: true),
                    DeviceCode = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    DeviceType = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    ConnectionType = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    ConnectionTarget = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Port = table.Column<int>(type: "integer", nullable: true),
                    PaperWidthMm = table.Column<int>(type: "integer", nullable: true),
                    LabelHeightMm = table.Column<int>(type: "integer", nullable: true),
                    Protocol = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    AutoCut = table.Column<bool>(type: "boolean", nullable: false),
                    OpenCashDrawerOnCash = table.Column<bool>(type: "boolean", nullable: false),
                    IsDefaultForLocation = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false),
                    DeletedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    LastTestedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    LastTestStatus = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: true),
                    Notes = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    CreatedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_hardware_devices", x => x.Id);
                    table.ForeignKey(
                        name: "FK_hardware_devices_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_hardware_devices_locations_LocationId",
                        column: x => x.LocationId,
                        principalSchema: "org",
                        principalTable: "locations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_hardware_devices_users_CreatedByUserId",
                        column: x => x.CreatedByUserId,
                        principalSchema: "iam",
                        principalTable: "users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "system_settings",
                schema: "org",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: true),
                    Category = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    Key = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    Value = table.Column<string>(type: "character varying(2000)", maxLength: 2000, nullable: false),
                    DataType = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    IsSensitive = table.Column<bool>(type: "boolean", nullable: false),
                    UpdatedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_system_settings", x => x.Id);
                    table.ForeignKey(
                        name: "FK_system_settings_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_system_settings_users_UpdatedByUserId",
                        column: x => x.UpdatedByUserId,
                        principalSchema: "iam",
                        principalTable: "users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateIndex(
                name: "IX_hardware_devices_BusinessUnitId_DeviceType_IsActive",
                schema: "org",
                table: "hardware_devices",
                columns: new[] { "BusinessUnitId", "DeviceType", "IsActive" });

            migrationBuilder.CreateIndex(
                name: "IX_hardware_devices_CreatedByUserId",
                schema: "org",
                table: "hardware_devices",
                column: "CreatedByUserId");

            migrationBuilder.CreateIndex(
                name: "IX_hardware_devices_DeviceCode",
                schema: "org",
                table: "hardware_devices",
                column: "DeviceCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_hardware_devices_LocationId",
                schema: "org",
                table: "hardware_devices",
                column: "LocationId");

            migrationBuilder.CreateIndex(
                name: "IX_system_settings_BusinessUnitId_Key",
                schema: "org",
                table: "system_settings",
                columns: new[] { "BusinessUnitId", "Key" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_system_settings_Category",
                schema: "org",
                table: "system_settings",
                column: "Category");

            migrationBuilder.CreateIndex(
                name: "IX_system_settings_UpdatedByUserId",
                schema: "org",
                table: "system_settings",
                column: "UpdatedByUserId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "hardware_devices",
                schema: "org");

            migrationBuilder.DropTable(
                name: "system_settings",
                schema: "org");
        }
    }
}
