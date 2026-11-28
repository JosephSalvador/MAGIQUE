using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddMultiCounterBarHospitalityOs : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(@"
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""GoogleSubjectId"" character varying(128);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""LastKnownDeviceName"" character varying(128);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""LastKnownIp"" character varying(64);
            ");

            migrationBuilder.AddColumn<Guid>(
                name: "DefaultStationId",
                schema: "hospitality",
                table: "drink_recipes",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "TotUnits",
                schema: "hospitality",
                table: "drink_recipe_ingredients",
                type: "numeric",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<bool>(
                name: "AllowTotSale",
                schema: "hospitality",
                table: "bar_products",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "AllowWholeBottleSale",
                schema: "hospitality",
                table: "bar_products",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "DefaultStationId",
                schema: "hospitality",
                table: "bar_products",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "EmptyBottleWeightGrams",
                schema: "hospitality",
                table: "bar_products",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "FullBottleWeightGrams",
                schema: "hospitality",
                table: "bar_products",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "PourToleranceTots",
                schema: "hospitality",
                table: "bar_products",
                type: "numeric(6,2)",
                nullable: false,
                defaultValue: 2.0m);

            migrationBuilder.AddColumn<decimal>(
                name: "TotSellingPriceTzs",
                schema: "hospitality",
                table: "bar_products",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<int>(
                name: "TotsPerBottle",
                schema: "hospitality",
                table: "bar_products",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<string>(
                name: "TrackingMode",
                schema: "hospitality",
                table: "bar_products",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<int>(
                name: "UnitsPerCrate",
                schema: "hospitality",
                table: "bar_products",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<decimal>(
                name: "DiscountTzs",
                schema: "hospitality",
                table: "bar_orders",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<Guid>(
                name: "ManagerOverrideUserId",
                schema: "hospitality",
                table: "bar_orders",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "PaidAmountTzs",
                schema: "hospitality",
                table: "bar_orders",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<string>(
                name: "PaymentMode",
                schema: "hospitality",
                table: "bar_orders",
                type: "character varying(24)",
                maxLength: 24,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "PaymentStatus",
                schema: "hospitality",
                table: "bar_orders",
                type: "character varying(24)",
                maxLength: 24,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<DateTime>(
                name: "UpdatedAt",
                schema: "hospitality",
                table: "bar_orders",
                type: "timestamp without time zone",
                nullable: false,
                defaultValue: new DateTime(1, 1, 1, 0, 0, 0, 0, DateTimeKind.Unspecified));

            migrationBuilder.AddColumn<Guid>(
                name: "VenueTableId",
                schema: "hospitality",
                table: "bar_orders",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "VoidReason",
                schema: "hospitality",
                table: "bar_orders",
                type: "character varying(300)",
                maxLength: 300,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "WaiterName",
                schema: "hospitality",
                table: "bar_orders",
                type: "character varying(160)",
                maxLength: 160,
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "WaiterUserId",
                schema: "hospitality",
                table: "bar_orders",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "BarStationId",
                schema: "hospitality",
                table: "bar_order_items",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "BarStationTicketId",
                schema: "hospitality",
                table: "bar_order_items",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsVoided",
                schema: "hospitality",
                table: "bar_order_items",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "SaleMode",
                schema: "hospitality",
                table: "bar_order_items",
                type: "character varying(24)",
                maxLength: 24,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<Guid>(
                name: "VoidApprovedByUserId",
                schema: "hospitality",
                table: "bar_order_items",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "VoidReason",
                schema: "hospitality",
                table: "bar_order_items",
                type: "character varying(300)",
                maxLength: 300,
                nullable: true);

            migrationBuilder.CreateTable(
                name: "bar_grn_receipts",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    GrnNumber = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    SupplierName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    SupplierInvoiceRef = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    CratesReceived = table.Column<int>(type: "integer", nullable: false),
                    LooseUnitsReceived = table.Column<int>(type: "integer", nullable: false),
                    TotalUnits = table.Column<int>(type: "integer", nullable: false),
                    UnitCostTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    TotalCostTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    Status = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    SubmittedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    SubmittedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    ApprovedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ApprovedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    Notes = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    ApprovedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_grn_receipts", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_grn_receipts_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bar_order_payments",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarOrderId = table.Column<Guid>(type: "uuid", nullable: false),
                    PaymentMethod = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    ReferenceCode = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    AmountTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    CashierUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    CashierName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    PaidAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_order_payments", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_order_payments_bar_orders_BarOrderId",
                        column: x => x.BarOrderId,
                        principalSchema: "hospitality",
                        principalTable: "bar_orders",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "bar_stations",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    LocationId = table.Column<Guid>(type: "uuid", nullable: true),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    StationType = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    DefaultPaymentMode = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    IsIndependentSettlement = table.Column<bool>(type: "boolean", nullable: false),
                    OperatorOrVendorName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    ReceiptPrinterDeviceId = table.Column<Guid>(type: "uuid", nullable: true),
                    TracksStock = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_stations", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_stations_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "venue_zones",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    PaymentMode = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    MaxTabLimitTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: true),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_venue_zones", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_breakage_records",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BreakageCode = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    BarStationId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    Quantity = table.Column<int>(type: "integer", nullable: false),
                    CostImpactTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    Reason = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: false),
                    PhotoUrl = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    Status = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    ReportedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    ReportedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    ApprovedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ApprovedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    ApprovedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_breakage_records", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_breakage_records_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_bar_breakage_records_bar_stations_BarStationId",
                        column: x => x.BarStationId,
                        principalSchema: "hospitality",
                        principalTable: "bar_stations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bar_restock_transfers",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    TransferCode = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    BarStationId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    RequestedUnits = table.Column<int>(type: "integer", nullable: false),
                    IssuedUnits = table.Column<int>(type: "integer", nullable: false),
                    EmptyBottlesReturned = table.Column<int>(type: "integer", nullable: false),
                    Status = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    RequestedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    RequestedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    DispatchedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    DispatchedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    ReceivedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReceivedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    Notes = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    DispatchedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    ReceivedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_restock_transfers", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_restock_transfers_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_bar_restock_transfers_bar_stations_BarStationId",
                        column: x => x.BarStationId,
                        principalSchema: "hospitality",
                        principalTable: "bar_stations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bar_shifts",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    ShiftCode = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    BarStationId = table.Column<Guid>(type: "uuid", nullable: false),
                    OutgoingUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    OutgoingUserName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    IncomingUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    IncomingUserName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    Status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    TotalVarianceCostTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    TotalVarianceRetailTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    Notes = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    OpenedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    ClosedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_shifts", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_shifts_bar_stations_BarStationId",
                        column: x => x.BarStationId,
                        principalSchema: "hospitality",
                        principalTable: "bar_stations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bar_station_tickets",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    TicketNumber = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    BarOrderId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarStationId = table.Column<Guid>(type: "uuid", nullable: false),
                    Status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    IssuedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    IssuedByName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    PrintedCount = table.Column<int>(type: "integer", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    IssuedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_station_tickets", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_station_tickets_bar_orders_BarOrderId",
                        column: x => x.BarOrderId,
                        principalSchema: "hospitality",
                        principalTable: "bar_orders",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_bar_station_tickets_bar_stations_BarStationId",
                        column: x => x.BarStationId,
                        principalSchema: "hospitality",
                        principalTable: "bar_stations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "station_stock_balances",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarStationId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    SealedUnits = table.Column<int>(type: "integer", nullable: false),
                    OpenFraction = table.Column<decimal>(type: "numeric(6,4)", nullable: false, defaultValue: 0m),
                    EmptyBottlesOnHand = table.Column<int>(type: "integer", nullable: false),
                    MinReorderPoint = table.Column<int>(type: "integer", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    xmin = table.Column<uint>(type: "xid", rowVersion: true, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_station_stock_balances", x => x.Id);
                    table.ForeignKey(
                        name: "FK_station_stock_balances_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_station_stock_balances_bar_stations_BarStationId",
                        column: x => x.BarStationId,
                        principalSchema: "hospitality",
                        principalTable: "bar_stations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "venue_tables",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    VenueZoneId = table.Column<Guid>(type: "uuid", nullable: false),
                    Label = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    Capacity = table.Column<int>(type: "integer", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_venue_tables", x => x.Id);
                    table.ForeignKey(
                        name: "FK_venue_tables_venue_zones_VenueZoneId",
                        column: x => x.VenueZoneId,
                        principalSchema: "hospitality",
                        principalTable: "venue_zones",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "bar_shift_count_lines",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BarShiftId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    ProductName = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    ExpectedSealedUnits = table.Column<int>(type: "integer", nullable: false),
                    ExpectedOpenFraction = table.Column<decimal>(type: "numeric(6,4)", nullable: false),
                    CountedSealedUnits = table.Column<int>(type: "integer", nullable: false),
                    CountedEmptyBottles = table.Column<int>(type: "integer", nullable: false),
                    MeasureMethod = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    CountedOpenGrams = table.Column<int>(type: "integer", nullable: true),
                    CountedOpenFraction = table.Column<decimal>(type: "numeric(6,4)", nullable: false),
                    VarianceUnits = table.Column<decimal>(type: "numeric(10,4)", nullable: false),
                    WithinTolerance = table.Column<bool>(type: "boolean", nullable: false),
                    VarianceCostTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    VarianceRetailTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_shift_count_lines", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_shift_count_lines_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_bar_shift_count_lines_bar_shifts_BarShiftId",
                        column: x => x.BarShiftId,
                        principalSchema: "hospitality",
                        principalTable: "bar_shifts",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_bar_products_DefaultStationId",
                schema: "hospitality",
                table: "bar_products",
                column: "DefaultStationId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_breakage_records_BarProductId",
                schema: "hospitality",
                table: "bar_breakage_records",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_breakage_records_BarStationId",
                schema: "hospitality",
                table: "bar_breakage_records",
                column: "BarStationId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_breakage_records_BreakageCode",
                schema: "hospitality",
                table: "bar_breakage_records",
                column: "BreakageCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_breakage_records_BusinessUnitId_Status_CreatedAt",
                schema: "hospitality",
                table: "bar_breakage_records",
                columns: new[] { "BusinessUnitId", "Status", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_grn_receipts_BarProductId",
                schema: "hospitality",
                table: "bar_grn_receipts",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_grn_receipts_BusinessUnitId_Status_CreatedAt",
                schema: "hospitality",
                table: "bar_grn_receipts",
                columns: new[] { "BusinessUnitId", "Status", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_grn_receipts_GrnNumber",
                schema: "hospitality",
                table: "bar_grn_receipts",
                column: "GrnNumber",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_order_payments_BarOrderId",
                schema: "hospitality",
                table: "bar_order_payments",
                column: "BarOrderId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_order_payments_BusinessUnitId_PaidAt",
                schema: "hospitality",
                table: "bar_order_payments",
                columns: new[] { "BusinessUnitId", "PaidAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_restock_transfers_BarProductId",
                schema: "hospitality",
                table: "bar_restock_transfers",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_restock_transfers_BarStationId",
                schema: "hospitality",
                table: "bar_restock_transfers",
                column: "BarStationId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_restock_transfers_BusinessUnitId_Status_CreatedAt",
                schema: "hospitality",
                table: "bar_restock_transfers",
                columns: new[] { "BusinessUnitId", "Status", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_restock_transfers_TransferCode",
                schema: "hospitality",
                table: "bar_restock_transfers",
                column: "TransferCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_shift_count_lines_BarProductId",
                schema: "hospitality",
                table: "bar_shift_count_lines",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_shift_count_lines_BarShiftId",
                schema: "hospitality",
                table: "bar_shift_count_lines",
                column: "BarShiftId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_shifts_BarStationId_Status_OpenedAt",
                schema: "hospitality",
                table: "bar_shifts",
                columns: new[] { "BarStationId", "Status", "OpenedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_shifts_ShiftCode",
                schema: "hospitality",
                table: "bar_shifts",
                column: "ShiftCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_station_tickets_BarOrderId",
                schema: "hospitality",
                table: "bar_station_tickets",
                column: "BarOrderId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_station_tickets_BarStationId_Status_CreatedAt",
                schema: "hospitality",
                table: "bar_station_tickets",
                columns: new[] { "BarStationId", "Status", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_station_tickets_TicketNumber",
                schema: "hospitality",
                table: "bar_station_tickets",
                column: "TicketNumber",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_stations_BusinessUnitId_Code",
                schema: "hospitality",
                table: "bar_stations",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_station_stock_balances_BarProductId",
                schema: "hospitality",
                table: "station_stock_balances",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_station_stock_balances_BarStationId_BarProductId",
                schema: "hospitality",
                table: "station_stock_balances",
                columns: new[] { "BarStationId", "BarProductId" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_venue_tables_BusinessUnitId_Label",
                schema: "hospitality",
                table: "venue_tables",
                columns: new[] { "BusinessUnitId", "Label" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_venue_tables_VenueZoneId",
                schema: "hospitality",
                table: "venue_tables",
                column: "VenueZoneId");

            migrationBuilder.CreateIndex(
                name: "IX_venue_zones_BusinessUnitId_Code",
                schema: "hospitality",
                table: "venue_zones",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "FK_bar_products_bar_stations_DefaultStationId",
                schema: "hospitality",
                table: "bar_products",
                column: "DefaultStationId",
                principalSchema: "hospitality",
                principalTable: "bar_stations",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_bar_products_bar_stations_DefaultStationId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropTable(
                name: "bar_breakage_records",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_grn_receipts",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_order_payments",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_restock_transfers",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_shift_count_lines",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_station_tickets",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "station_stock_balances",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "venue_tables",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_shifts",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "venue_zones",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_stations",
                schema: "hospitality");

            migrationBuilder.DropIndex(
                name: "IX_bar_products_DefaultStationId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.Sql(@"
                ALTER TABLE iam.users DROP COLUMN IF EXISTS ""GoogleSubjectId"";
                ALTER TABLE iam.users DROP COLUMN IF EXISTS ""LastKnownDeviceName"";
                ALTER TABLE iam.users DROP COLUMN IF EXISTS ""LastKnownIp"";
            ");

            migrationBuilder.DropColumn(
                name: "DefaultStationId",
                schema: "hospitality",
                table: "drink_recipes");

            migrationBuilder.DropColumn(
                name: "TotUnits",
                schema: "hospitality",
                table: "drink_recipe_ingredients");

            migrationBuilder.DropColumn(
                name: "AllowTotSale",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "AllowWholeBottleSale",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "DefaultStationId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "EmptyBottleWeightGrams",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "FullBottleWeightGrams",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "PourToleranceTots",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "TotSellingPriceTzs",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "TotsPerBottle",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "TrackingMode",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "UnitsPerCrate",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "DiscountTzs",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "ManagerOverrideUserId",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "PaidAmountTzs",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "PaymentMode",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "PaymentStatus",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "UpdatedAt",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "VenueTableId",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "VoidReason",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "WaiterName",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "WaiterUserId",
                schema: "hospitality",
                table: "bar_orders");

            migrationBuilder.DropColumn(
                name: "BarStationId",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "BarStationTicketId",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "IsVoided",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "SaleMode",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "VoidApprovedByUserId",
                schema: "hospitality",
                table: "bar_order_items");

            migrationBuilder.DropColumn(
                name: "VoidReason",
                schema: "hospitality",
                table: "bar_order_items");
        }
    }
}
