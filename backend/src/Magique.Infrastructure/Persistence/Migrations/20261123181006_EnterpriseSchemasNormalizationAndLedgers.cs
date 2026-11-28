using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class EnterpriseSchemasNormalizationAndLedgers : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_employee_profiles_users_UserId",
                table: "employee_profiles");

            migrationBuilder.DropForeignKey(
                name: "FK_InvoiceLineItems_Invoices_InvoiceId",
                table: "InvoiceLineItems");

            migrationBuilder.DropForeignKey(
                name: "FK_Invoices_ClientProfiles_ClientProfileId",
                table: "Invoices");

            migrationBuilder.DropForeignKey(
                name: "FK_PaymentRecords_Invoices_InvoiceId",
                table: "PaymentRecords");

            migrationBuilder.DropPrimaryKey(
                name: "PK_Invoices",
                table: "Invoices");

            migrationBuilder.DropIndex(
                name: "IX_employee_profiles_UserId",
                table: "employee_profiles");

            migrationBuilder.DropPrimaryKey(
                name: "PK_PaymentRecords",
                table: "PaymentRecords");

            migrationBuilder.DropPrimaryKey(
                name: "PK_InvoiceSequences",
                table: "InvoiceSequences");

            migrationBuilder.DropPrimaryKey(
                name: "PK_InvoiceLineItems",
                table: "InvoiceLineItems");

            migrationBuilder.DropPrimaryKey(
                name: "PK_ClientProfiles",
                table: "ClientProfiles");

            migrationBuilder.EnsureSchema(
                name: "assets");

            migrationBuilder.EnsureSchema(
                name: "hospitality");

            migrationBuilder.EnsureSchema(
                name: "org");

            migrationBuilder.EnsureSchema(
                name: "finance");

            migrationBuilder.EnsureSchema(
                name: "audit");

            migrationBuilder.EnsureSchema(
                name: "iam");

            migrationBuilder.RenameTable(
                name: "users",
                newName: "users",
                newSchema: "iam");

            migrationBuilder.RenameTable(
                name: "user_device_tokens",
                newName: "user_device_tokens",
                newSchema: "audit");

            migrationBuilder.RenameTable(
                name: "security_audit_logs",
                newName: "security_audit_logs",
                newSchema: "audit");

            migrationBuilder.RenameTable(
                name: "refresh_tokens",
                newName: "refresh_tokens",
                newSchema: "iam");

            migrationBuilder.RenameTable(
                name: "preventive_maintenance_schedules",
                newName: "preventive_maintenance_schedules",
                newSchema: "assets");

            migrationBuilder.RenameTable(
                name: "notifications",
                newName: "notifications",
                newSchema: "audit");

            migrationBuilder.RenameTable(
                name: "Invoices",
                newName: "invoices",
                newSchema: "finance");

            migrationBuilder.RenameTable(
                name: "identity_code_sequences",
                newName: "identity_code_sequences",
                newSchema: "org");

            migrationBuilder.RenameTable(
                name: "employee_profiles",
                newName: "employee_profiles",
                newSchema: "org");

            migrationBuilder.RenameTable(
                name: "drink_recipes",
                newName: "drink_recipes",
                newSchema: "hospitality");

            migrationBuilder.RenameTable(
                name: "drink_recipe_ingredients",
                newName: "drink_recipe_ingredients",
                newSchema: "hospitality");

            migrationBuilder.RenameTable(
                name: "departments",
                newName: "departments",
                newSchema: "org");

            migrationBuilder.RenameTable(
                name: "business_units",
                newName: "business_units",
                newSchema: "org");

            migrationBuilder.RenameTable(
                name: "bar_products",
                newName: "bar_products",
                newSchema: "hospitality");

            migrationBuilder.RenameTable(
                name: "asset_requests",
                newName: "asset_requests",
                newSchema: "assets");

            migrationBuilder.RenameTable(
                name: "asset_items",
                newName: "asset_items",
                newSchema: "assets");

            migrationBuilder.RenameTable(
                name: "asset_depreciation_ledgers",
                newName: "asset_depreciation_ledgers",
                newSchema: "assets");

            migrationBuilder.RenameTable(
                name: "asset_checkout_logs",
                newName: "asset_checkout_logs",
                newSchema: "assets");

            migrationBuilder.RenameTable(
                name: "PaymentRecords",
                newName: "payments",
                newSchema: "finance");

            migrationBuilder.RenameTable(
                name: "InvoiceSequences",
                newName: "invoice_sequences",
                newSchema: "finance");

            migrationBuilder.RenameTable(
                name: "InvoiceLineItems",
                newName: "invoice_line_items",
                newSchema: "finance");

            migrationBuilder.RenameTable(
                name: "ClientProfiles",
                newName: "clients",
                newSchema: "finance");

            migrationBuilder.RenameIndex(
                name: "IX_Invoices_ClientProfileId",
                schema: "finance",
                table: "invoices",
                newName: "IX_invoices_ClientProfileId");

            migrationBuilder.RenameIndex(
                name: "IX_Invoices_BusinessUnitId_InvoiceNumber",
                schema: "finance",
                table: "invoices",
                newName: "IX_invoices_BusinessUnitId_InvoiceNumber");

            migrationBuilder.RenameIndex(
                name: "IX_PaymentRecords_InvoiceId",
                schema: "finance",
                table: "payments",
                newName: "IX_payments_InvoiceId");

            migrationBuilder.RenameIndex(
                name: "IX_InvoiceSequences_BusinessUnitId_DocumentType_YearMonth",
                schema: "finance",
                table: "invoice_sequences",
                newName: "IX_invoice_sequences_BusinessUnitId_DocumentType_YearMonth");

            migrationBuilder.RenameIndex(
                name: "IX_InvoiceLineItems_InvoiceId",
                schema: "finance",
                table: "invoice_line_items",
                newName: "IX_invoice_line_items_InvoiceId");

            migrationBuilder.AddColumn<Guid>(
                name: "CreatedByUserId",
                schema: "finance",
                table: "invoices",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "finance",
                table: "invoices",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "EfdReceiptCode",
                schema: "finance",
                table: "invoices",
                type: "character varying(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "finance",
                table: "invoices",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "ParentInvoiceId",
                schema: "finance",
                table: "invoices",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "PersistedAmountPaid",
                schema: "finance",
                table: "invoices",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<decimal>(
                name: "PersistedGrandTotal",
                schema: "finance",
                table: "invoices",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<decimal>(
                name: "PersistedSubtotal",
                schema: "finance",
                table: "invoices",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<decimal>(
                name: "PersistedVat",
                schema: "finance",
                table: "invoices",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<uint>(
                name: "xmin",
                schema: "finance",
                table: "invoices",
                type: "xid",
                rowVersion: true,
                nullable: false,
                defaultValue: 0u);

            migrationBuilder.AddColumn<uint>(
                name: "xmin",
                schema: "org",
                table: "identity_code_sequences",
                type: "xid",
                rowVersion: true,
                nullable: false,
                defaultValue: 0u);

            migrationBuilder.AlterColumn<Guid>(
                name: "UserId",
                schema: "org",
                table: "employee_profiles",
                type: "uuid",
                nullable: true,
                oldClrType: typeof(Guid),
                oldType: "uuid");

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "org",
                table: "employee_profiles",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "org",
                table: "employee_profiles",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "LocationId",
                schema: "org",
                table: "employee_profiles",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ManagerProfileId",
                schema: "org",
                table: "employee_profiles",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "TerminationDate",
                schema: "org",
                table: "employee_profiles",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "org",
                table: "departments",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "org",
                table: "departments",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "ManagerUserId",
                schema: "org",
                table: "departments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ParentDepartmentId",
                schema: "org",
                table: "departments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "UpdatedAt",
                schema: "org",
                table: "departments",
                type: "timestamp without time zone",
                nullable: false,
                defaultValue: new DateTime(1, 1, 1, 0, 0, 0, 0, DateTimeKind.Unspecified));

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "org",
                table: "business_units",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "org",
                table: "business_units",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "VrnNumber",
                schema: "org",
                table: "business_units",
                type: "character varying(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "CostPriceTzs",
                schema: "hospitality",
                table: "bar_products",
                type: "numeric(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "hospitality",
                table: "bar_products",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "hospitality",
                table: "bar_products",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "LocationId",
                schema: "hospitality",
                table: "bar_products",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "SupplierVendorId",
                schema: "hospitality",
                table: "bar_products",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<uint>(
                name: "xmin",
                schema: "hospitality",
                table: "bar_products",
                type: "xid",
                rowVersion: true,
                nullable: false,
                defaultValue: 0u);

            migrationBuilder.AddColumn<Guid>(
                name: "CategoryId",
                schema: "assets",
                table: "asset_items",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "assets",
                table: "asset_items",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "assets",
                table: "asset_items",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "LocationId",
                schema: "assets",
                table: "asset_items",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<uint>(
                name: "xmin",
                schema: "assets",
                table: "asset_items",
                type: "xid",
                rowVersion: true,
                nullable: false,
                defaultValue: 0u);

            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                schema: "finance",
                table: "payments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ExternalReference",
                schema: "finance",
                table: "payments",
                type: "character varying(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsVoided",
                schema: "finance",
                table: "payments",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "RecordedByUserId",
                schema: "finance",
                table: "payments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "VoidReason",
                schema: "finance",
                table: "payments",
                type: "character varying(300)",
                maxLength: 300,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "VoidedAt",
                schema: "finance",
                table: "payments",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "SourceEntityId",
                schema: "finance",
                table: "invoice_line_items",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SourceType",
                schema: "finance",
                table: "invoice_line_items",
                type: "character varying(48)",
                maxLength: 48,
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "BusinessUnitId",
                schema: "finance",
                table: "clients",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ClientCode",
                schema: "finance",
                table: "clients",
                type: "character varying(32)",
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAt",
                schema: "finance",
                table: "clients",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsActive",
                schema: "finance",
                table: "clients",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "IsDeleted",
                schema: "finance",
                table: "clients",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<int>(
                name: "PaymentTermsDays",
                schema: "finance",
                table: "clients",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<Guid>(
                name: "PortalUserId",
                schema: "finance",
                table: "clients",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddPrimaryKey(
                name: "PK_invoices",
                schema: "finance",
                table: "invoices",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_payments",
                schema: "finance",
                table: "payments",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_invoice_sequences",
                schema: "finance",
                table: "invoice_sequences",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_invoice_line_items",
                schema: "finance",
                table: "invoice_line_items",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_clients",
                schema: "finance",
                table: "clients",
                column: "Id");

            migrationBuilder.CreateTable(
                name: "asset_categories",
                schema: "assets",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    AssetClass = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    DefaultDepreciationMethod = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    DefaultUsefulLifeMonths = table.Column<int>(type: "integer", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_asset_categories", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "locations",
                schema: "org",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    LocationType = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Address = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: false),
                    IsPrimary = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false),
                    DeletedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_locations", x => x.Id);
                    table.ForeignKey(
                        name: "FK_locations_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "permissions",
                schema: "iam",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    Module = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    DisplayName = table.Column<string>(type: "character varying(140)", maxLength: 140, nullable: false),
                    Description = table.Column<string>(type: "character varying(400)", maxLength: 400, nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_permissions", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "roles",
                schema: "iam",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    RoleEnum = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Code = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    DisplayName = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    Description = table.Column<string>(type: "character varying(400)", maxLength: 400, nullable: false),
                    IsSystemRole = table.Column<bool>(type: "boolean", nullable: false),
                    IsGlobalScopeAllowed = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_roles", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "vendors",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    VendorCode = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Category = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    TinNumber = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    VrnNumber = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    ContactPerson = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    Email = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: true),
                    Phone = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    Address = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: true),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: true),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false),
                    DeletedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_vendors", x => x.Id);
                    table.ForeignKey(
                        name: "FK_vendors_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bar_orders",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    OrderNumber = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    LocationId = table.Column<Guid>(type: "uuid", nullable: true),
                    TableOrTabLabel = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    BartenderUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    TotalAmountTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    PaymentMethod = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    InvoiceId = table.Column<Guid>(type: "uuid", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_orders", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_orders_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_bar_orders_invoices_InvoiceId",
                        column: x => x.InvoiceId,
                        principalSchema: "finance",
                        principalTable: "invoices",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_bar_orders_locations_LocationId",
                        column: x => x.LocationId,
                        principalSchema: "org",
                        principalTable: "locations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "bar_stock_movements",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    LocationId = table.Column<Guid>(type: "uuid", nullable: true),
                    MovementType = table.Column<string>(type: "character varying(48)", maxLength: 48, nullable: false),
                    DeltaMainStoreUnits = table.Column<int>(type: "integer", nullable: false),
                    DeltaFrontBarUnits = table.Column<int>(type: "integer", nullable: false),
                    DeltaOpenMl = table.Column<int>(type: "integer", nullable: false),
                    BalanceMainStoreAfter = table.Column<int>(type: "integer", nullable: false),
                    BalanceFrontBarAfter = table.Column<int>(type: "integer", nullable: false),
                    BalanceOpenMlAfter = table.Column<int>(type: "integer", nullable: false),
                    UnitCostTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    PerformedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReferenceCode = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    ReferenceEntityId = table.Column<Guid>(type: "uuid", nullable: true),
                    Notes = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_stock_movements", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_stock_movements_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_bar_stock_movements_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_bar_stock_movements_locations_LocationId",
                        column: x => x.LocationId,
                        principalSchema: "org",
                        principalTable: "locations",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "role_permissions",
                schema: "iam",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    RoleId = table.Column<Guid>(type: "uuid", nullable: false),
                    PermissionId = table.Column<Guid>(type: "uuid", nullable: false),
                    GrantedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_role_permissions", x => x.Id);
                    table.ForeignKey(
                        name: "FK_role_permissions_permissions_PermissionId",
                        column: x => x.PermissionId,
                        principalSchema: "iam",
                        principalTable: "permissions",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_role_permissions_roles_RoleId",
                        column: x => x.RoleId,
                        principalSchema: "iam",
                        principalTable: "roles",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "user_business_unit_roles",
                schema: "iam",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    UserId = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: true),
                    DepartmentId = table.Column<Guid>(type: "uuid", nullable: true),
                    Role = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    RoleId = table.Column<Guid>(type: "uuid", nullable: true),
                    IsPrimary = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    AssignedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    AssignedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_user_business_unit_roles", x => x.Id);
                    table.ForeignKey(
                        name: "FK_user_business_unit_roles_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_user_business_unit_roles_departments_DepartmentId",
                        column: x => x.DepartmentId,
                        principalSchema: "org",
                        principalTable: "departments",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_user_business_unit_roles_roles_RoleId",
                        column: x => x.RoleId,
                        principalSchema: "iam",
                        principalTable: "roles",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_user_business_unit_roles_users_UserId",
                        column: x => x.UserId,
                        principalSchema: "iam",
                        principalTable: "users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "asset_maintenance_incidents",
                schema: "assets",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    IncidentCode = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    AssetItemId = table.Column<Guid>(type: "uuid", nullable: false),
                    CheckoutLogId = table.Column<Guid>(type: "uuid", nullable: true),
                    VendorId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReportedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    SettledByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    Status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    DamageDescription = table.Column<string>(type: "character varying(2048)", maxLength: 2048, nullable: false),
                    DamagePhotoUrl = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    DamagePhotoSha256 = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    EstimatedRepairCostTzs = table.Column<decimal>(type: "numeric(15,2)", nullable: true),
                    ActualRepairCostTzs = table.Column<decimal>(type: "numeric(15,2)", nullable: true),
                    BillToCustodian = table.Column<bool>(type: "boolean", nullable: false),
                    RepairInvoiceRef = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: true),
                    ResolutionNotes = table.Column<string>(type: "character varying(1024)", maxLength: 1024, nullable: true),
                    ReportedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    SettledAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_asset_maintenance_incidents", x => x.Id);
                    table.ForeignKey(
                        name: "FK_asset_maintenance_incidents_asset_checkout_logs_CheckoutLog~",
                        column: x => x.CheckoutLogId,
                        principalSchema: "assets",
                        principalTable: "asset_checkout_logs",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_asset_maintenance_incidents_asset_items_AssetItemId",
                        column: x => x.AssetItemId,
                        principalSchema: "assets",
                        principalTable: "asset_items",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_asset_maintenance_incidents_business_units_BusinessUnitId",
                        column: x => x.BusinessUnitId,
                        principalSchema: "org",
                        principalTable: "business_units",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_asset_maintenance_incidents_vendors_VendorId",
                        column: x => x.VendorId,
                        principalSchema: "finance",
                        principalTable: "vendors",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "bar_order_items",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BarOrderId = table.Column<Guid>(type: "uuid", nullable: false),
                    DrinkRecipeId = table.Column<Guid>(type: "uuid", nullable: true),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: true),
                    ItemName = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Quantity = table.Column<int>(type: "integer", nullable: false),
                    UnitPriceTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    LineTotalTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_order_items", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_order_items_bar_orders_BarOrderId",
                        column: x => x.BarOrderId,
                        principalSchema: "hospitality",
                        principalTable: "bar_orders",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_bar_order_items_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalSchema: "hospitality",
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_bar_order_items_drink_recipes_DrinkRecipeId",
                        column: x => x.DrinkRecipeId,
                        principalSchema: "hospitality",
                        principalTable: "drink_recipes",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateIndex(
                name: "IX_users_BusinessUnitId",
                schema: "iam",
                table: "users",
                column: "BusinessUnitId");

            migrationBuilder.CreateIndex(
                name: "IX_users_DepartmentId",
                schema: "iam",
                table: "users",
                column: "DepartmentId");

            migrationBuilder.CreateIndex(
                name: "IX_invoices_CreatedByUserId",
                schema: "finance",
                table: "invoices",
                column: "CreatedByUserId");

            migrationBuilder.CreateIndex(
                name: "IX_invoices_ParentInvoiceId",
                schema: "finance",
                table: "invoices",
                column: "ParentInvoiceId");

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_DepartmentId",
                schema: "org",
                table: "employee_profiles",
                column: "DepartmentId");

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_LocationId",
                schema: "org",
                table: "employee_profiles",
                column: "LocationId");

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_ManagerProfileId",
                schema: "org",
                table: "employee_profiles",
                column: "ManagerProfileId");

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_UserId",
                schema: "org",
                table: "employee_profiles",
                column: "UserId",
                unique: true,
                filter: "\"UserId\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_departments_ManagerUserId",
                schema: "org",
                table: "departments",
                column: "ManagerUserId");

            migrationBuilder.CreateIndex(
                name: "IX_departments_ParentDepartmentId",
                schema: "org",
                table: "departments",
                column: "ParentDepartmentId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_products_LocationId",
                schema: "hospitality",
                table: "bar_products",
                column: "LocationId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_products_SupplierVendorId",
                schema: "hospitality",
                table: "bar_products",
                column: "SupplierVendorId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_requests_AssetId",
                schema: "assets",
                table: "asset_requests",
                column: "AssetId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_requests_BusinessUnitId",
                schema: "assets",
                table: "asset_requests",
                column: "BusinessUnitId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_items_BusinessUnitId",
                schema: "assets",
                table: "asset_items",
                column: "BusinessUnitId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_items_CategoryId",
                schema: "assets",
                table: "asset_items",
                column: "CategoryId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_items_LocationId",
                schema: "assets",
                table: "asset_items",
                column: "LocationId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_checkout_logs_AssetId",
                schema: "assets",
                table: "asset_checkout_logs",
                column: "AssetId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_checkout_logs_BusinessUnitId",
                schema: "assets",
                table: "asset_checkout_logs",
                column: "BusinessUnitId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_checkout_logs_RequestId",
                schema: "assets",
                table: "asset_checkout_logs",
                column: "RequestId");

            migrationBuilder.CreateIndex(
                name: "IX_payments_BusinessUnitId_PaymentDate",
                schema: "finance",
                table: "payments",
                columns: new[] { "BusinessUnitId", "PaymentDate" });

            migrationBuilder.CreateIndex(
                name: "IX_payments_RecordedByUserId",
                schema: "finance",
                table: "payments",
                column: "RecordedByUserId");

            migrationBuilder.CreateIndex(
                name: "IX_clients_BusinessUnitId",
                schema: "finance",
                table: "clients",
                column: "BusinessUnitId");

            migrationBuilder.CreateIndex(
                name: "IX_clients_ClientCode",
                schema: "finance",
                table: "clients",
                column: "ClientCode",
                unique: true,
                filter: "\"ClientCode\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_clients_PortalUserId",
                schema: "finance",
                table: "clients",
                column: "PortalUserId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_categories_Code",
                schema: "assets",
                table: "asset_categories",
                column: "Code",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_asset_categories_Name",
                schema: "assets",
                table: "asset_categories",
                column: "Name",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_asset_maintenance_incidents_AssetItemId_Status",
                schema: "assets",
                table: "asset_maintenance_incidents",
                columns: new[] { "AssetItemId", "Status" });

            migrationBuilder.CreateIndex(
                name: "IX_asset_maintenance_incidents_BusinessUnitId_ReportedAt",
                schema: "assets",
                table: "asset_maintenance_incidents",
                columns: new[] { "BusinessUnitId", "ReportedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_asset_maintenance_incidents_CheckoutLogId",
                schema: "assets",
                table: "asset_maintenance_incidents",
                column: "CheckoutLogId");

            migrationBuilder.CreateIndex(
                name: "IX_asset_maintenance_incidents_IncidentCode",
                schema: "assets",
                table: "asset_maintenance_incidents",
                column: "IncidentCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_asset_maintenance_incidents_VendorId",
                schema: "assets",
                table: "asset_maintenance_incidents",
                column: "VendorId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_order_items_BarOrderId",
                schema: "hospitality",
                table: "bar_order_items",
                column: "BarOrderId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_order_items_BarProductId",
                schema: "hospitality",
                table: "bar_order_items",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_order_items_DrinkRecipeId",
                schema: "hospitality",
                table: "bar_order_items",
                column: "DrinkRecipeId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_orders_BusinessUnitId_CreatedAt",
                schema: "hospitality",
                table: "bar_orders",
                columns: new[] { "BusinessUnitId", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_orders_InvoiceId",
                schema: "hospitality",
                table: "bar_orders",
                column: "InvoiceId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_orders_LocationId",
                schema: "hospitality",
                table: "bar_orders",
                column: "LocationId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_orders_OrderNumber",
                schema: "hospitality",
                table: "bar_orders",
                column: "OrderNumber",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_bar_stock_movements_BarProductId_CreatedAt",
                schema: "hospitality",
                table: "bar_stock_movements",
                columns: new[] { "BarProductId", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_stock_movements_BusinessUnitId_MovementType_CreatedAt",
                schema: "hospitality",
                table: "bar_stock_movements",
                columns: new[] { "BusinessUnitId", "MovementType", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_stock_movements_LocationId",
                schema: "hospitality",
                table: "bar_stock_movements",
                column: "LocationId");

            migrationBuilder.CreateIndex(
                name: "IX_locations_BusinessUnitId_Code",
                schema: "org",
                table: "locations",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_locations_BusinessUnitId_IsActive",
                schema: "org",
                table: "locations",
                columns: new[] { "BusinessUnitId", "IsActive" });

            migrationBuilder.CreateIndex(
                name: "IX_permissions_Code",
                schema: "iam",
                table: "permissions",
                column: "Code",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_role_permissions_PermissionId",
                schema: "iam",
                table: "role_permissions",
                column: "PermissionId");

            migrationBuilder.CreateIndex(
                name: "IX_role_permissions_RoleId_PermissionId",
                schema: "iam",
                table: "role_permissions",
                columns: new[] { "RoleId", "PermissionId" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_roles_Code",
                schema: "iam",
                table: "roles",
                column: "Code",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_roles_RoleEnum",
                schema: "iam",
                table: "roles",
                column: "RoleEnum",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_user_business_unit_roles_BusinessUnitId_IsActive",
                schema: "iam",
                table: "user_business_unit_roles",
                columns: new[] { "BusinessUnitId", "IsActive" });

            migrationBuilder.CreateIndex(
                name: "IX_user_business_unit_roles_DepartmentId",
                schema: "iam",
                table: "user_business_unit_roles",
                column: "DepartmentId");

            migrationBuilder.CreateIndex(
                name: "IX_user_business_unit_roles_RoleId",
                schema: "iam",
                table: "user_business_unit_roles",
                column: "RoleId");

            migrationBuilder.CreateIndex(
                name: "IX_user_business_unit_roles_UserId_BusinessUnitId_Role",
                schema: "iam",
                table: "user_business_unit_roles",
                columns: new[] { "UserId", "BusinessUnitId", "Role" });

            migrationBuilder.CreateIndex(
                name: "IX_vendors_BusinessUnitId",
                schema: "finance",
                table: "vendors",
                column: "BusinessUnitId");

            migrationBuilder.CreateIndex(
                name: "IX_vendors_Category_IsActive",
                schema: "finance",
                table: "vendors",
                columns: new[] { "Category", "IsActive" });

            migrationBuilder.CreateIndex(
                name: "IX_vendors_VendorCode",
                schema: "finance",
                table: "vendors",
                column: "VendorCode",
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_checkout_logs_asset_items_AssetId",
                schema: "assets",
                table: "asset_checkout_logs",
                column: "AssetId",
                principalSchema: "assets",
                principalTable: "asset_items",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_checkout_logs_asset_requests_RequestId",
                schema: "assets",
                table: "asset_checkout_logs",
                column: "RequestId",
                principalSchema: "assets",
                principalTable: "asset_requests",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_checkout_logs_business_units_BusinessUnitId",
                schema: "assets",
                table: "asset_checkout_logs",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_depreciation_ledgers_asset_items_AssetItemId",
                schema: "assets",
                table: "asset_depreciation_ledgers",
                column: "AssetItemId",
                principalSchema: "assets",
                principalTable: "asset_items",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_items_asset_categories_CategoryId",
                schema: "assets",
                table: "asset_items",
                column: "CategoryId",
                principalSchema: "assets",
                principalTable: "asset_categories",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_items_business_units_BusinessUnitId",
                schema: "assets",
                table: "asset_items",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_items_locations_LocationId",
                schema: "assets",
                table: "asset_items",
                column: "LocationId",
                principalSchema: "org",
                principalTable: "locations",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_requests_asset_items_AssetId",
                schema: "assets",
                table: "asset_requests",
                column: "AssetId",
                principalSchema: "assets",
                principalTable: "asset_items",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_asset_requests_business_units_BusinessUnitId",
                schema: "assets",
                table: "asset_requests",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_bar_products_business_units_BusinessUnitId",
                schema: "hospitality",
                table: "bar_products",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_bar_products_locations_LocationId",
                schema: "hospitality",
                table: "bar_products",
                column: "LocationId",
                principalSchema: "org",
                principalTable: "locations",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_bar_products_vendors_SupplierVendorId",
                schema: "hospitality",
                table: "bar_products",
                column: "SupplierVendorId",
                principalSchema: "finance",
                principalTable: "vendors",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_clients_business_units_BusinessUnitId",
                schema: "finance",
                table: "clients",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_clients_users_PortalUserId",
                schema: "finance",
                table: "clients",
                column: "PortalUserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_departments_business_units_BusinessUnitId",
                schema: "org",
                table: "departments",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_departments_departments_ParentDepartmentId",
                schema: "org",
                table: "departments",
                column: "ParentDepartmentId",
                principalSchema: "org",
                principalTable: "departments",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_departments_users_ManagerUserId",
                schema: "org",
                table: "departments",
                column: "ManagerUserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_drink_recipes_business_units_BusinessUnitId",
                schema: "hospitality",
                table: "drink_recipes",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_employee_profiles_business_units_BusinessUnitId",
                schema: "org",
                table: "employee_profiles",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_employee_profiles_departments_DepartmentId",
                schema: "org",
                table: "employee_profiles",
                column: "DepartmentId",
                principalSchema: "org",
                principalTable: "departments",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_employee_profiles_employee_profiles_ManagerProfileId",
                schema: "org",
                table: "employee_profiles",
                column: "ManagerProfileId",
                principalSchema: "org",
                principalTable: "employee_profiles",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_employee_profiles_locations_LocationId",
                schema: "org",
                table: "employee_profiles",
                column: "LocationId",
                principalSchema: "org",
                principalTable: "locations",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_employee_profiles_users_UserId",
                schema: "org",
                table: "employee_profiles",
                column: "UserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_invoice_line_items_invoices_InvoiceId",
                schema: "finance",
                table: "invoice_line_items",
                column: "InvoiceId",
                principalSchema: "finance",
                principalTable: "invoices",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_invoice_sequences_business_units_BusinessUnitId",
                schema: "finance",
                table: "invoice_sequences",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_invoices_business_units_BusinessUnitId",
                schema: "finance",
                table: "invoices",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_invoices_clients_ClientProfileId",
                schema: "finance",
                table: "invoices",
                column: "ClientProfileId",
                principalSchema: "finance",
                principalTable: "clients",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_invoices_invoices_ParentInvoiceId",
                schema: "finance",
                table: "invoices",
                column: "ParentInvoiceId",
                principalSchema: "finance",
                principalTable: "invoices",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_invoices_users_CreatedByUserId",
                schema: "finance",
                table: "invoices",
                column: "CreatedByUserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_notifications_users_RecipientUserId",
                schema: "audit",
                table: "notifications",
                column: "RecipientUserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_payments_business_units_BusinessUnitId",
                schema: "finance",
                table: "payments",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_payments_invoices_InvoiceId",
                schema: "finance",
                table: "payments",
                column: "InvoiceId",
                principalSchema: "finance",
                principalTable: "invoices",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_payments_users_RecordedByUserId",
                schema: "finance",
                table: "payments",
                column: "RecordedByUserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_preventive_maintenance_schedules_asset_items_AssetItemId",
                schema: "assets",
                table: "preventive_maintenance_schedules",
                column: "AssetItemId",
                principalSchema: "assets",
                principalTable: "asset_items",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_refresh_tokens_users_UserId",
                schema: "iam",
                table: "refresh_tokens",
                column: "UserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_user_device_tokens_users_UserId",
                schema: "audit",
                table: "user_device_tokens",
                column: "UserId",
                principalSchema: "iam",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_users_business_units_BusinessUnitId",
                schema: "iam",
                table: "users",
                column: "BusinessUnitId",
                principalSchema: "org",
                principalTable: "business_units",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_users_departments_DepartmentId",
                schema: "iam",
                table: "users",
                column: "DepartmentId",
                principalSchema: "org",
                principalTable: "departments",
                principalColumn: "Id",
                onDelete: ReferentialAction.SetNull);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_asset_checkout_logs_asset_items_AssetId",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_checkout_logs_asset_requests_RequestId",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_checkout_logs_business_units_BusinessUnitId",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_depreciation_ledgers_asset_items_AssetItemId",
                schema: "assets",
                table: "asset_depreciation_ledgers");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_items_asset_categories_CategoryId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_items_business_units_BusinessUnitId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_items_locations_LocationId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_requests_asset_items_AssetId",
                schema: "assets",
                table: "asset_requests");

            migrationBuilder.DropForeignKey(
                name: "FK_asset_requests_business_units_BusinessUnitId",
                schema: "assets",
                table: "asset_requests");

            migrationBuilder.DropForeignKey(
                name: "FK_bar_products_business_units_BusinessUnitId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropForeignKey(
                name: "FK_bar_products_locations_LocationId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropForeignKey(
                name: "FK_bar_products_vendors_SupplierVendorId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropForeignKey(
                name: "FK_clients_business_units_BusinessUnitId",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropForeignKey(
                name: "FK_clients_users_PortalUserId",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropForeignKey(
                name: "FK_departments_business_units_BusinessUnitId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropForeignKey(
                name: "FK_departments_departments_ParentDepartmentId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropForeignKey(
                name: "FK_departments_users_ManagerUserId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropForeignKey(
                name: "FK_drink_recipes_business_units_BusinessUnitId",
                schema: "hospitality",
                table: "drink_recipes");

            migrationBuilder.DropForeignKey(
                name: "FK_employee_profiles_business_units_BusinessUnitId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropForeignKey(
                name: "FK_employee_profiles_departments_DepartmentId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropForeignKey(
                name: "FK_employee_profiles_employee_profiles_ManagerProfileId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropForeignKey(
                name: "FK_employee_profiles_locations_LocationId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropForeignKey(
                name: "FK_employee_profiles_users_UserId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropForeignKey(
                name: "FK_invoice_line_items_invoices_InvoiceId",
                schema: "finance",
                table: "invoice_line_items");

            migrationBuilder.DropForeignKey(
                name: "FK_invoice_sequences_business_units_BusinessUnitId",
                schema: "finance",
                table: "invoice_sequences");

            migrationBuilder.DropForeignKey(
                name: "FK_invoices_business_units_BusinessUnitId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropForeignKey(
                name: "FK_invoices_clients_ClientProfileId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropForeignKey(
                name: "FK_invoices_invoices_ParentInvoiceId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropForeignKey(
                name: "FK_invoices_users_CreatedByUserId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropForeignKey(
                name: "FK_notifications_users_RecipientUserId",
                schema: "audit",
                table: "notifications");

            migrationBuilder.DropForeignKey(
                name: "FK_payments_business_units_BusinessUnitId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropForeignKey(
                name: "FK_payments_invoices_InvoiceId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropForeignKey(
                name: "FK_payments_users_RecordedByUserId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropForeignKey(
                name: "FK_preventive_maintenance_schedules_asset_items_AssetItemId",
                schema: "assets",
                table: "preventive_maintenance_schedules");

            migrationBuilder.DropForeignKey(
                name: "FK_refresh_tokens_users_UserId",
                schema: "iam",
                table: "refresh_tokens");

            migrationBuilder.DropForeignKey(
                name: "FK_user_device_tokens_users_UserId",
                schema: "audit",
                table: "user_device_tokens");

            migrationBuilder.DropForeignKey(
                name: "FK_users_business_units_BusinessUnitId",
                schema: "iam",
                table: "users");

            migrationBuilder.DropForeignKey(
                name: "FK_users_departments_DepartmentId",
                schema: "iam",
                table: "users");

            migrationBuilder.DropTable(
                name: "asset_categories",
                schema: "assets");

            migrationBuilder.DropTable(
                name: "asset_maintenance_incidents",
                schema: "assets");

            migrationBuilder.DropTable(
                name: "bar_order_items",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_stock_movements",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "role_permissions",
                schema: "iam");

            migrationBuilder.DropTable(
                name: "user_business_unit_roles",
                schema: "iam");

            migrationBuilder.DropTable(
                name: "vendors",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "bar_orders",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "permissions",
                schema: "iam");

            migrationBuilder.DropTable(
                name: "roles",
                schema: "iam");

            migrationBuilder.DropTable(
                name: "locations",
                schema: "org");

            migrationBuilder.DropIndex(
                name: "IX_users_BusinessUnitId",
                schema: "iam",
                table: "users");

            migrationBuilder.DropIndex(
                name: "IX_users_DepartmentId",
                schema: "iam",
                table: "users");

            migrationBuilder.DropPrimaryKey(
                name: "PK_invoices",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropIndex(
                name: "IX_invoices_CreatedByUserId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropIndex(
                name: "IX_invoices_ParentInvoiceId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropIndex(
                name: "IX_employee_profiles_DepartmentId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropIndex(
                name: "IX_employee_profiles_LocationId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropIndex(
                name: "IX_employee_profiles_ManagerProfileId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropIndex(
                name: "IX_employee_profiles_UserId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropIndex(
                name: "IX_departments_ManagerUserId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropIndex(
                name: "IX_departments_ParentDepartmentId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropIndex(
                name: "IX_bar_products_LocationId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropIndex(
                name: "IX_bar_products_SupplierVendorId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropIndex(
                name: "IX_asset_requests_AssetId",
                schema: "assets",
                table: "asset_requests");

            migrationBuilder.DropIndex(
                name: "IX_asset_requests_BusinessUnitId",
                schema: "assets",
                table: "asset_requests");

            migrationBuilder.DropIndex(
                name: "IX_asset_items_BusinessUnitId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropIndex(
                name: "IX_asset_items_CategoryId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropIndex(
                name: "IX_asset_items_LocationId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropIndex(
                name: "IX_asset_checkout_logs_AssetId",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropIndex(
                name: "IX_asset_checkout_logs_BusinessUnitId",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropIndex(
                name: "IX_asset_checkout_logs_RequestId",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropPrimaryKey(
                name: "PK_payments",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropIndex(
                name: "IX_payments_BusinessUnitId_PaymentDate",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropIndex(
                name: "IX_payments_RecordedByUserId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropPrimaryKey(
                name: "PK_invoice_sequences",
                schema: "finance",
                table: "invoice_sequences");

            migrationBuilder.DropPrimaryKey(
                name: "PK_invoice_line_items",
                schema: "finance",
                table: "invoice_line_items");

            migrationBuilder.DropPrimaryKey(
                name: "PK_clients",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropIndex(
                name: "IX_clients_BusinessUnitId",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropIndex(
                name: "IX_clients_ClientCode",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropIndex(
                name: "IX_clients_PortalUserId",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "CreatedByUserId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "EfdReceiptCode",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "ParentInvoiceId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "PersistedAmountPaid",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "PersistedGrandTotal",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "PersistedSubtotal",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "PersistedVat",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "xmin",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "xmin",
                schema: "org",
                table: "identity_code_sequences");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropColumn(
                name: "LocationId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropColumn(
                name: "ManagerProfileId",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropColumn(
                name: "TerminationDate",
                schema: "org",
                table: "employee_profiles");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "org",
                table: "departments");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "org",
                table: "departments");

            migrationBuilder.DropColumn(
                name: "ManagerUserId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropColumn(
                name: "ParentDepartmentId",
                schema: "org",
                table: "departments");

            migrationBuilder.DropColumn(
                name: "UpdatedAt",
                schema: "org",
                table: "departments");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "org",
                table: "business_units");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "org",
                table: "business_units");

            migrationBuilder.DropColumn(
                name: "VrnNumber",
                schema: "org",
                table: "business_units");

            migrationBuilder.DropColumn(
                name: "CostPriceTzs",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "LocationId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "SupplierVendorId",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "xmin",
                schema: "hospitality",
                table: "bar_products");

            migrationBuilder.DropColumn(
                name: "CategoryId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "LocationId",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "xmin",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "ExternalReference",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "IsVoided",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "RecordedByUserId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "VoidReason",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "VoidedAt",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "SourceEntityId",
                schema: "finance",
                table: "invoice_line_items");

            migrationBuilder.DropColumn(
                name: "SourceType",
                schema: "finance",
                table: "invoice_line_items");

            migrationBuilder.DropColumn(
                name: "BusinessUnitId",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "ClientCode",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "DeletedAt",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "IsActive",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "IsDeleted",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "PaymentTermsDays",
                schema: "finance",
                table: "clients");

            migrationBuilder.DropColumn(
                name: "PortalUserId",
                schema: "finance",
                table: "clients");

            migrationBuilder.RenameTable(
                name: "users",
                schema: "iam",
                newName: "users");

            migrationBuilder.RenameTable(
                name: "user_device_tokens",
                schema: "audit",
                newName: "user_device_tokens");

            migrationBuilder.RenameTable(
                name: "security_audit_logs",
                schema: "audit",
                newName: "security_audit_logs");

            migrationBuilder.RenameTable(
                name: "refresh_tokens",
                schema: "iam",
                newName: "refresh_tokens");

            migrationBuilder.RenameTable(
                name: "preventive_maintenance_schedules",
                schema: "assets",
                newName: "preventive_maintenance_schedules");

            migrationBuilder.RenameTable(
                name: "notifications",
                schema: "audit",
                newName: "notifications");

            migrationBuilder.RenameTable(
                name: "invoices",
                schema: "finance",
                newName: "Invoices");

            migrationBuilder.RenameTable(
                name: "identity_code_sequences",
                schema: "org",
                newName: "identity_code_sequences");

            migrationBuilder.RenameTable(
                name: "employee_profiles",
                schema: "org",
                newName: "employee_profiles");

            migrationBuilder.RenameTable(
                name: "drink_recipes",
                schema: "hospitality",
                newName: "drink_recipes");

            migrationBuilder.RenameTable(
                name: "drink_recipe_ingredients",
                schema: "hospitality",
                newName: "drink_recipe_ingredients");

            migrationBuilder.RenameTable(
                name: "departments",
                schema: "org",
                newName: "departments");

            migrationBuilder.RenameTable(
                name: "business_units",
                schema: "org",
                newName: "business_units");

            migrationBuilder.RenameTable(
                name: "bar_products",
                schema: "hospitality",
                newName: "bar_products");

            migrationBuilder.RenameTable(
                name: "asset_requests",
                schema: "assets",
                newName: "asset_requests");

            migrationBuilder.RenameTable(
                name: "asset_items",
                schema: "assets",
                newName: "asset_items");

            migrationBuilder.RenameTable(
                name: "asset_depreciation_ledgers",
                schema: "assets",
                newName: "asset_depreciation_ledgers");

            migrationBuilder.RenameTable(
                name: "asset_checkout_logs",
                schema: "assets",
                newName: "asset_checkout_logs");

            migrationBuilder.RenameTable(
                name: "payments",
                schema: "finance",
                newName: "PaymentRecords");

            migrationBuilder.RenameTable(
                name: "invoice_sequences",
                schema: "finance",
                newName: "InvoiceSequences");

            migrationBuilder.RenameTable(
                name: "invoice_line_items",
                schema: "finance",
                newName: "InvoiceLineItems");

            migrationBuilder.RenameTable(
                name: "clients",
                schema: "finance",
                newName: "ClientProfiles");

            migrationBuilder.RenameIndex(
                name: "IX_invoices_ClientProfileId",
                table: "Invoices",
                newName: "IX_Invoices_ClientProfileId");

            migrationBuilder.RenameIndex(
                name: "IX_invoices_BusinessUnitId_InvoiceNumber",
                table: "Invoices",
                newName: "IX_Invoices_BusinessUnitId_InvoiceNumber");

            migrationBuilder.RenameIndex(
                name: "IX_payments_InvoiceId",
                table: "PaymentRecords",
                newName: "IX_PaymentRecords_InvoiceId");

            migrationBuilder.RenameIndex(
                name: "IX_invoice_sequences_BusinessUnitId_DocumentType_YearMonth",
                table: "InvoiceSequences",
                newName: "IX_InvoiceSequences_BusinessUnitId_DocumentType_YearMonth");

            migrationBuilder.RenameIndex(
                name: "IX_invoice_line_items_InvoiceId",
                table: "InvoiceLineItems",
                newName: "IX_InvoiceLineItems_InvoiceId");

            migrationBuilder.AlterColumn<Guid>(
                name: "UserId",
                table: "employee_profiles",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
                oldClrType: typeof(Guid),
                oldType: "uuid",
                oldNullable: true);

            migrationBuilder.AddPrimaryKey(
                name: "PK_Invoices",
                table: "Invoices",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_PaymentRecords",
                table: "PaymentRecords",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_InvoiceSequences",
                table: "InvoiceSequences",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_InvoiceLineItems",
                table: "InvoiceLineItems",
                column: "Id");

            migrationBuilder.AddPrimaryKey(
                name: "PK_ClientProfiles",
                table: "ClientProfiles",
                column: "Id");

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_UserId",
                table: "employee_profiles",
                column: "UserId",
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "FK_employee_profiles_users_UserId",
                table: "employee_profiles",
                column: "UserId",
                principalTable: "users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_InvoiceLineItems_Invoices_InvoiceId",
                table: "InvoiceLineItems",
                column: "InvoiceId",
                principalTable: "Invoices",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_Invoices_ClientProfiles_ClientProfileId",
                table: "Invoices",
                column: "ClientProfileId",
                principalTable: "ClientProfiles",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_PaymentRecords_Invoices_InvoiceId",
                table: "PaymentRecords",
                column: "InvoiceId",
                principalTable: "Invoices",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }
    }
}
