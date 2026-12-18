using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddBarEnterpriseControls : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_orders",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ComplimentaryApprovedByUserId",
                schema: "hospitality",
                table: "bar_orders",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ComplimentaryReason",
                schema: "hospitality",
                table: "bar_orders",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsComplimentary",
                schema: "hospitality",
                table: "bar_orders",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<DateTime>(
                name: "OpenTabExpiresAtUtc",
                schema: "hospitality",
                table: "bar_orders",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<uint>(
                name: "xmin",
                schema: "hospitality",
                table: "bar_orders",
                type: "xid",
                rowVersion: true,
                nullable: false,
                defaultValue: 0u);

            migrationBuilder.AddColumn<string>(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_order_payments",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsReversed",
                schema: "hospitality",
                table: "bar_order_payments",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "ReversalReason",
                schema: "hospitality",
                table: "bar_order_payments",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "ReversedAtUtc",
                schema: "hospitality",
                table: "bar_order_payments",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ReversedByUserId",
                schema: "hospitality",
                table: "bar_order_payments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "AssignedRole",
                schema: "hospitality",
                table: "bar_duties",
                type: "character varying(48)",
                maxLength: 48,
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ExtendedByManagerId",
                schema: "hospitality",
                table: "bar_duties",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "ExtendedUntilUtc",
                schema: "hospitality",
                table: "bar_duties",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ExtensionReason",
                schema: "hospitality",
                table: "bar_duties",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsEmergency",
                schema: "hospitality",
                table: "bar_duties",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "ShiftType",
                schema: "hospitality",
                table: "bar_duties",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                schema: "hospitality",
                table: "bar_counter_policies",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "DepositMinPercent",
                schema: "hospitality",
                table: "bar_counter_policies",
                type: "numeric(5,2)",
                precision: 5,
                scale: 2,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "Preset",
                schema: "hospitality",
                table: "bar_counter_policies",
                type: "character varying(40)",
                maxLength: 40,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "Scope",
                schema: "hospitality",
                table: "bar_counter_policies",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "character varying(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "DiscrepancyAmount",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "numeric(18,2)",
                precision: 18,
                scale: 2,
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<string>(
                name: "PaymentMethod",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "character varying(48)",
                maxLength: 48,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "ReferenceCode",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "character varying(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ReversalReason",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "ReversedAt",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ReversedByUserId",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "Status",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<uint>(
                name: "xmin",
                schema: "hospitality",
                table: "bar_cash_custody",
                type: "xid",
                rowVersion: true,
                nullable: false,
                defaultValue: 0u);

            migrationBuilder.CreateTable(
                name: "bar_daily_report_signoffs",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    ReportDateUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    SignedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    SignedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    SignedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    TotalSalesTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    CashConfirmedTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    MobileConfirmedTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    CashWithStaffTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    OutstandingBillsTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    StockShortageCostTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    CashDiscrepancyTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    Notes = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_daily_report_signoffs", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_inter_venue_transfers",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TransferCode = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    FromBusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    ToBusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    SourceProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    DestinationProductId = table.Column<Guid>(type: "uuid", nullable: true),
                    ProductCode = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    ProductName = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    QuantityUnits = table.Column<int>(type: "integer", nullable: false),
                    Status = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    RequestedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    RequestedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    DispatchedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    DispatchedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    ReceivedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReceivedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    Notes = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    DispatchedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    ReceivedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_inter_venue_transfers", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_offline_sync_records",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    StationId = table.Column<Guid>(type: "uuid", nullable: true),
                    DeviceId = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    ClientTransactionId = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    OperationType = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    ResultEntityId = table.Column<Guid>(type: "uuid", nullable: true),
                    Status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    ErrorMessage = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    ClientTimestampUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    ProcessedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_offline_sync_records", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_revenue_investigations",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    CaseCode = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    RuleCode = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Severity = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    Status = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    Title = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Description = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: false),
                    AmountImpactTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    SubjectUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    SubjectUserName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    RelatedEntityType = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    RelatedEntityId = table.Column<Guid>(type: "uuid", nullable: true),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    ResolvedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    ResolvedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ResolutionNotes = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_revenue_investigations", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_revenue_protection_configs",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    CashReminderMinutes = table.Column<int>(type: "integer", nullable: false),
                    SupervisorAlertMinutes = table.Column<int>(type: "integer", nullable: false),
                    ManagerAlertMinutes = table.Column<int>(type: "integer", nullable: false),
                    MaxCashHoldTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    BlockShiftCloseWithUnresolvedCash = table.Column<bool>(type: "boolean", nullable: false),
                    OpenTabMaxMinutes = table.Column<int>(type: "integer", nullable: false),
                    EmergencyShiftAlertThresholdPerWeek = table.Column<int>(type: "integer", nullable: false),
                    UpdatedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_revenue_protection_configs", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_stock_adjustments",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarStationId = table.Column<Guid>(type: "uuid", nullable: true),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    AdjustmentCode = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    DeltaUnits = table.Column<int>(type: "integer", nullable: false),
                    CostImpactTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    Reason = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: false),
                    ApprovedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    ApprovedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_stock_adjustments", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_bar_duties_BusinessUnitId_IsEmergency_FromUtc",
                schema: "hospitality",
                table: "bar_duties",
                columns: new[] { "BusinessUnitId", "IsEmergency", "FromUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_counter_policies_BusinessUnitId_Scope_FromUtc",
                schema: "hospitality",
                table: "bar_counter_policies",
                columns: new[] { "BusinessUnitId", "Scope", "FromUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_cash_custody_ClientRequestId",
                schema: "hospitality",
                table: "bar_cash_custody",
                column: "ClientRequestId",
                unique: true,
                filter: "\"ClientRequestId\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_bar_daily_report_signoffs_BusinessUnitId_ReportDateUtc",
                schema: "hospitality",
                table: "bar_daily_report_signoffs",
                columns: new[] { "BusinessUnitId", "ReportDateUtc" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_inter_venue_transfers_FromBusinessUnitId_ToBusinessUnit~",
                schema: "hospitality",
                table: "bar_inter_venue_transfers",
                columns: new[] { "FromBusinessUnitId", "ToBusinessUnitId", "Status" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_inter_venue_transfers_TransferCode",
                schema: "hospitality",
                table: "bar_inter_venue_transfers",
                column: "TransferCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_offline_sync_records_BusinessUnitId_ProcessedAtUtc",
                schema: "hospitality",
                table: "bar_offline_sync_records",
                columns: new[] { "BusinessUnitId", "ProcessedAtUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_offline_sync_records_ClientTransactionId",
                schema: "hospitality",
                table: "bar_offline_sync_records",
                column: "ClientTransactionId",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_revenue_investigations_BusinessUnitId_Status_CreatedAtU~",
                schema: "hospitality",
                table: "bar_revenue_investigations",
                columns: new[] { "BusinessUnitId", "Status", "CreatedAtUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_revenue_investigations_CaseCode",
                schema: "hospitality",
                table: "bar_revenue_investigations",
                column: "CaseCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_revenue_protection_configs_BusinessUnitId",
                schema: "hospitality",
                table: "bar_revenue_protection_configs",
                column: "BusinessUnitId",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_stock_adjustments_AdjustmentCode",
                schema: "hospitality",
                table: "bar_stock_adjustments",
                column: "AdjustmentCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_stock_adjustments_BusinessUnitId_CreatedAtUtc",
                schema: "hospitality",
                table: "bar_stock_adjustments",
                columns: new[] { "BusinessUnitId", "CreatedAtUtc" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "bar_daily_report_signoffs",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_inter_venue_transfers",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_offline_sync_records",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_revenue_investigations",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_revenue_protection_configs",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_stock_adjustments",
                schema: "hospitality");

            migrationBuilder.DropIndex(
                name: "IX_bar_duties_BusinessUnitId_IsEmergency_FromUtc",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropIndex(
                name: "IX_bar_counter_policies_BusinessUnitId_Scope_FromUtc",
                schema: "hospitality",
                table: "bar_counter_policies");

            migrationBuilder.DropIndex(
                name: "IX_bar_cash_custody_ClientRequestId",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "ComplimentaryApprovedByUserId",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "ComplimentaryReason",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "IsComplimentary",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "OpenTabExpiresAtUtc",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "xmin",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_order_payments");

            migrationBuilder.DropColumn(
                name: "IsReversed",
                schema: "hospitality",
                table: "bar_order_payments");

            migrationBuilder.DropColumn(
                name: "ReversalReason",
                schema: "hospitality",
                table: "bar_order_payments");

            migrationBuilder.DropColumn(
                name: "ReversedAtUtc",
                schema: "hospitality",
                table: "bar_order_payments");

            migrationBuilder.DropColumn(
                name: "ReversedByUserId",
                schema: "hospitality",
                table: "bar_order_payments");

            migrationBuilder.DropColumn(
                name: "AssignedRole",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropColumn(
                name: "ExtendedByManagerId",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropColumn(
                name: "ExtendedUntilUtc",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropColumn(
                name: "ExtensionReason",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropColumn(
                name: "IsEmergency",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropColumn(
                name: "ShiftType",
                schema: "hospitality",
                table: "bar_duties");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                schema: "hospitality",
                table: "bar_counter_policies");

            migrationBuilder.DropColumn(
                name: "DepositMinPercent",
                schema: "hospitality",
                table: "bar_counter_policies");

            migrationBuilder.DropColumn(
                name: "Preset",
                schema: "hospitality",
                table: "bar_counter_policies");

            migrationBuilder.DropColumn(
                name: "Scope",
                schema: "hospitality",
                table: "bar_counter_policies");

            migrationBuilder.DropColumn(
                name: "ClientRequestId",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "DiscrepancyAmount",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "PaymentMethod",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "ReferenceCode",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "ReversalReason",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "ReversedAt",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "ReversedByUserId",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "Status",
                schema: "hospitality",
                table: "bar_cash_custody");

            migrationBuilder.DropColumn(
                name: "xmin",
                schema: "hospitality",
                table: "bar_cash_custody");
        }
    }
}
