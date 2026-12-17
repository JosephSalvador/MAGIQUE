using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddBarFloorMapGuestHubAndOffers : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(@"
                CREATE SCHEMA IF NOT EXISTS hospitality;

                ALTER TABLE hospitality.venue_zones ADD COLUMN IF NOT EXISTS ""AllowGuestSelfOrder"" boolean NOT NULL DEFAULT FALSE;
                ALTER TABLE hospitality.venue_zones ADD COLUMN IF NOT EXISTS ""ZoneMode"" character varying(24) NOT NULL DEFAULT 'TableTracked';

                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""BillRequested"" boolean NOT NULL DEFAULT FALSE;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""FloorStatus"" character varying(24) NOT NULL DEFAULT 'Free';
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""LastOrderAtUtc"" timestamp without time zone;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""QrToken"" character varying(32) NOT NULL DEFAULT '';
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""SeatedAtUtc"" timestamp without time zone;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""ServiceRequestedAtUtc"" timestamp without time zone;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""WaiterCallRequested"" boolean NOT NULL DEFAULT FALSE;

                UPDATE hospitality.venue_tables
                SET ""QrToken"" = UPPER(SUBSTR(MD5(random()::text || clock_timestamp()::text || ""Id""::text), 1, 12))
                WHERE ""QrToken"" IS NULL OR ""QrToken"" = '';

                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""AllergenTags"" character varying(240);
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""ImageUrl"" character varying(1024);
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""IsPopularQuickPick"" boolean NOT NULL DEFAULT FALSE;

                ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS ""AppliedVoucherCode"" character varying(40);
                ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS ""BarGuestProfileId"" uuid;

                CREATE TABLE IF NOT EXISTS hospitality.bar_guest_feedback (
                    ""Id"" uuid NOT NULL,
                    ""BusinessUnitId"" uuid NOT NULL,
                    ""VenueTableId"" uuid NULL,
                    ""TableLabel"" character varying(60) NULL,
                    ""OrderNumber"" character varying(64) NULL,
                    ""Rating"" integer NOT NULL,
                    ""Comment"" character varying(600) NULL,
                    ""Acknowledged"" boolean NOT NULL,
                    ""CreatedAt"" timestamp without time zone NOT NULL,
                    CONSTRAINT ""PK_bar_guest_feedback"" PRIMARY KEY (""Id"")
                );

                CREATE TABLE IF NOT EXISTS hospitality.bar_guest_profiles (
                    ""Id"" uuid NOT NULL,
                    ""BusinessUnitId"" uuid NOT NULL,
                    ""FullName"" character varying(160) NOT NULL,
                    ""PhoneNumber"" character varying(40) NOT NULL,
                    ""Email"" character varying(160) NULL,
                    ""BirthdayMonth"" integer NULL,
                    ""BirthdayDay"" integer NULL,
                    ""MarketingOptIn"" boolean NOT NULL,
                    ""StampCount"" integer NOT NULL,
                    ""TotalVisits"" integer NOT NULL,
                    ""TotalSpentTzs"" numeric(18,2) NOT NULL DEFAULT 0,
                    ""FavoriteCategory"" character varying(80) NULL,
                    ""LastVisitAtUtc"" timestamp without time zone NULL,
                    ""Notes"" character varying(400) NULL,
                    ""CreatedAt"" timestamp without time zone NOT NULL,
                    ""UpdatedAt"" timestamp without time zone NOT NULL,
                    CONSTRAINT ""PK_bar_guest_profiles"" PRIMARY KEY (""Id"")
                );

                CREATE TABLE IF NOT EXISTS hospitality.bar_venue_guest_configs (
                    ""Id"" uuid NOT NULL,
                    ""BusinessUnitId"" uuid NOT NULL,
                    ""VenueDisplayName"" character varying(160) NOT NULL,
                    ""VenueQrToken"" character varying(32) NOT NULL,
                    ""WifiSsid"" character varying(100) NULL,
                    ""WifiPassword"" character varying(100) NULL,
                    ""LipaNambaCode"" character varying(40) NULL,
                    ""LipaNambaName"" character varying(120) NULL,
                    ""GoogleReviewUrl"" character varying(500) NULL,
                    ""LoyaltyTargetStamps"" integer NOT NULL,
                    ""LoyaltyRewardTitle"" character varying(160) NOT NULL,
                    ""AllowGuestOrdering"" boolean NOT NULL,
                    ""UpdatedAt"" timestamp without time zone NOT NULL,
                    CONSTRAINT ""PK_bar_venue_guest_configs"" PRIMARY KEY (""Id"")
                );

                CREATE TABLE IF NOT EXISTS hospitality.bar_offer_vouchers (
                    ""Id"" uuid NOT NULL,
                    ""BusinessUnitId"" uuid NOT NULL,
                    ""BarGuestProfileId"" uuid NULL,
                    ""VoucherCode"" character varying(40) NOT NULL,
                    ""Title"" character varying(160) NOT NULL,
                    ""DiscountType"" character varying(24) NOT NULL,
                    ""DiscountValue"" numeric(18,2) NOT NULL,
                    ""IsRedeemed"" boolean NOT NULL,
                    ""RedeemedAtUtc"" timestamp without time zone NULL,
                    ""RedeemedOrderId"" uuid NULL,
                    ""ExpiresAtUtc"" timestamp without time zone NULL,
                    ""CreatedAt"" timestamp without time zone NOT NULL,
                    CONSTRAINT ""PK_bar_offer_vouchers"" PRIMARY KEY (""Id""),
                    CONSTRAINT ""FK_bar_offer_vouchers_bar_guest_profiles_BarGuestProfileId""
                        FOREIGN KEY (""BarGuestProfileId"")
                        REFERENCES hospitality.bar_guest_profiles (""Id"")
                        ON DELETE SET NULL
                );

                CREATE UNIQUE INDEX IF NOT EXISTS ""IX_venue_tables_QrToken""
                    ON hospitality.venue_tables (""QrToken"");

                CREATE INDEX IF NOT EXISTS ""IX_bar_guest_feedback_BusinessUnitId_CreatedAt""
                    ON hospitality.bar_guest_feedback (""BusinessUnitId"", ""CreatedAt"");

                CREATE INDEX IF NOT EXISTS ""IX_bar_guest_profiles_BusinessUnitId_BirthdayMonth_BirthdayDay""
                    ON hospitality.bar_guest_profiles (""BusinessUnitId"", ""BirthdayMonth"", ""BirthdayDay"");

                CREATE UNIQUE INDEX IF NOT EXISTS ""IX_bar_guest_profiles_BusinessUnitId_PhoneNumber""
                    ON hospitality.bar_guest_profiles (""BusinessUnitId"", ""PhoneNumber"");

                CREATE INDEX IF NOT EXISTS ""IX_bar_offer_vouchers_BarGuestProfileId""
                    ON hospitality.bar_offer_vouchers (""BarGuestProfileId"");

                CREATE UNIQUE INDEX IF NOT EXISTS ""IX_bar_offer_vouchers_BusinessUnitId_VoucherCode""
                    ON hospitality.bar_offer_vouchers (""BusinessUnitId"", ""VoucherCode"");

                CREATE UNIQUE INDEX IF NOT EXISTS ""IX_bar_venue_guest_configs_BusinessUnitId""
                    ON hospitality.bar_venue_guest_configs (""BusinessUnitId"");

                CREATE UNIQUE INDEX IF NOT EXISTS ""IX_bar_venue_guest_configs_VenueQrToken""
                    ON hospitality.bar_venue_guest_configs (""VenueQrToken"");
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "bar_guest_feedback",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_offer_vouchers",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_venue_guest_configs",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_guest_profiles",
                schema: "hospitality");

            migrationBuilder.DropIndex(
                name: "IX_venue_tables_QrToken",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "AllowGuestSelfOrder",
                schema: "hospitality",
                table: "venue_zones");

            migrationBuilder.DropColumn(
                name: "ZoneMode",
                schema: "hospitality",
                table: "venue_zones");

            migrationBuilder.DropColumn(
                name: "BillRequested",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "FloorStatus",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "LastOrderAtUtc",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "QrToken",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "SeatedAtUtc",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "ServiceRequestedAtUtc",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "WaiterCallRequested",
                schema: "hospitality",
                table: "venue_tables");

            migrationBuilder.DropColumn(
                name: "AllergenTags",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "ImageUrl",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "IsPopularQuickPick",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "AppliedVoucherCode",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "BarGuestProfileId",
                schema: "hospitality",
                table: "bar_orders");
        }
    }
}
