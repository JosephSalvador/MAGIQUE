using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddAssetManagement : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "asset_checkout_logs",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    AssetId = table.Column<Guid>(type: "uuid", nullable: false),
                    AssetCode = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    AssetName = table.Column<string>(type: "character varying(256)", maxLength: 256, nullable: false),
                    RequestId = table.Column<Guid>(type: "uuid", nullable: true),
                    BorrowerUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    BorrowerName = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    StoreKeeperUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    StoreKeeperName = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    CheckedOutAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    PinVerified = table.Column<bool>(type: "boolean", nullable: false),
                    BaselinePhotoUrlAtCheckout = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    ReturnedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    ReturnStoreKeeperUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReturnStoreKeeperName = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: true),
                    IsDamagedReturn = table.Column<bool>(type: "boolean", nullable: false),
                    DamagePhotoUrl = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    DamagePhotoSha256 = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    DamageDescription = table.Column<string>(type: "character varying(2048)", maxLength: 2048, nullable: true),
                    EstimatedRepairCostTzs = table.Column<decimal>(type: "numeric(15,2)", nullable: true),
                    ClaimBilledToBorrower = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_asset_checkout_logs", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "asset_items",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Name = table.Column<string>(type: "character varying(256)", maxLength: 256, nullable: false),
                    SerialNumber = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    Category = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Status = table.Column<string>(type: "text", nullable: false),
                    ValueTzs = table.Column<decimal>(type: "numeric(15,2)", nullable: false),
                    MasterPhotoUrl = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    MasterPhotoSha256 = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    CurrentAssignedUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    CurrentAssignedUserName = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: true),
                    ConditionNotes = table.Column<string>(type: "character varying(2048)", maxLength: 2048, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_asset_items", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "asset_requests",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    RequestCode = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    AssetId = table.Column<Guid>(type: "uuid", nullable: false),
                    AssetName = table.Column<string>(type: "character varying(256)", maxLength: 256, nullable: false),
                    AssetValueTzs = table.Column<decimal>(type: "numeric(15,2)", nullable: false),
                    RequesterUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    RequesterName = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    RequesterInitials = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: false),
                    Department = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    DateRangeText = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    StartDate = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    EndDate = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    BusinessPurpose = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: false),
                    ValueTier = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Status = table.Column<string>(type: "text", nullable: false),
                    ReviewedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReviewedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    ReviewNotes = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_asset_requests", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_asset_items_Code",
                table: "asset_items",
                column: "Code",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_asset_requests_RequestCode",
                table: "asset_requests",
                column: "RequestCode",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "asset_checkout_logs");

            migrationBuilder.DropTable(
                name: "asset_items");

            migrationBuilder.DropTable(
                name: "asset_requests");
        }
    }
}
