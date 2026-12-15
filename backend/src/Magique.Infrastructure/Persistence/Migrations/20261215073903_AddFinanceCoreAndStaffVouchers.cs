using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddFinanceCoreAndStaffVouchers : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "AdditionalBusinessUnitIdsCsv",
                schema: "iam",
                table: "users",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SecondaryRolesCsv",
                schema: "iam",
                table: "users",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "FinancialAccountId",
                schema: "finance",
                table: "payments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "JournalEntryId",
                schema: "finance",
                table: "payments",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "WithholdingTaxTzs",
                schema: "finance",
                table: "payments",
                type: "numeric",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<Guid>(
                name: "JournalEntryId",
                schema: "finance",
                table: "invoices",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "CurrentDueReturnAtUtc",
                schema: "assets",
                table: "asset_items",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsLongTermCustody",
                schema: "assets",
                table: "asset_items",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "DurationLabel",
                schema: "assets",
                table: "asset_checkout_logs",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "ExpectedReturnAtUtc",
                schema: "assets",
                table: "asset_checkout_logs",
                type: "timestamp without time zone",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsLongTermCustody",
                schema: "assets",
                table: "asset_checkout_logs",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.CreateTable(
                name: "chart_of_accounts",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    AccountCode = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    Name = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    PlainLabel = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                    Category = table.Column<int>(type: "integer", nullable: false),
                    NormalBalance = table.Column<int>(type: "integer", nullable: false),
                    ParentAccountId = table.Column<Guid>(type: "uuid", nullable: true),
                    IsSystemAccount = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_chart_of_accounts", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "finance_requests",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    RequestNumber = table.Column<string>(type: "character varying(60)", maxLength: 60, nullable: false),
                    RequestType = table.Column<int>(type: "integer", nullable: false),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    DepartmentId = table.Column<Guid>(type: "uuid", nullable: true),
                    DepartmentName = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    RequesterUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    RequesterName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    Title = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    PlainCategory = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    Description = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: true),
                    PayeeName = table.Column<string>(type: "character varying(180)", maxLength: 180, nullable: true),
                    VendorId = table.Column<Guid>(type: "uuid", nullable: true),
                    AmountTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    CurrencyCode = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    AttachmentUrl = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    ChartOfAccountId = table.Column<Guid>(type: "uuid", nullable: true),
                    TaxCodeId = table.Column<Guid>(type: "uuid", nullable: true),
                    FinancialAccountId = table.Column<Guid>(type: "uuid", nullable: true),
                    RequiresFinalApproval = table.Column<bool>(type: "boolean", nullable: false),
                    DeptApproverUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    DeptApprovedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    AccountantVerifierUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    AccountantVerifiedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    FinalApproverUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    FinalApprovedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    DisbursedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    DisbursedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    PaymentMethod = table.Column<string>(type: "character varying(60)", maxLength: 60, nullable: true),
                    PaymentReference = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    JournalEntryId = table.Column<Guid>(type: "uuid", nullable: true),
                    RejectionReason = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    RejectedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ImprestDueDate = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    RetiredAmountTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    ReturnedCashTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    RetiredAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    xmin = table.Column<uint>(type: "xid", rowVersion: true, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_finance_requests", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "financial_accounts",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    Name = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    AccountType = table.Column<int>(type: "integer", nullable: false),
                    AccountNumber = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    BankOrProvider = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    CurrencyCode = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    ChartOfAccountId = table.Column<Guid>(type: "uuid", nullable: false),
                    CurrentBalanceTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    xmin = table.Column<uint>(type: "xid", rowVersion: true, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_financial_accounts", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "fiscal_periods",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    Year = table.Column<int>(type: "integer", nullable: false),
                    Month = table.Column<int>(type: "integer", nullable: false),
                    Name = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    StartDate = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    EndDate = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    ClosedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ClosedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_fiscal_periods", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "journal_entries",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    EntryNumber = table.Column<string>(type: "character varying(60)", maxLength: 60, nullable: false),
                    EntryDate = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    FiscalPeriodId = table.Column<Guid>(type: "uuid", nullable: true),
                    SourceType = table.Column<string>(type: "character varying(60)", maxLength: 60, nullable: false),
                    SourceEntityId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReferenceNumber = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    Description = table.Column<string>(type: "character varying(400)", maxLength: 400, nullable: false),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    CurrencyCode = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    ExchangeRate = table.Column<decimal>(type: "numeric(18,6)", precision: 18, scale: 6, nullable: false),
                    CreatedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    PostedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    PostedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    ReversedEntryId = table.Column<Guid>(type: "uuid", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_journal_entries", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "tax_codes",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    TaxType = table.Column<int>(type: "integer", nullable: false),
                    RatePercent = table.Column<decimal>(type: "numeric(9,4)", precision: 9, scale: 4, nullable: false),
                    OutputAccountId = table.Column<Guid>(type: "uuid", nullable: true),
                    InputAccountId = table.Column<Guid>(type: "uuid", nullable: true),
                    IsDefault = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_tax_codes", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "imprest_retirement_lines",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    FinanceRequestId = table.Column<Guid>(type: "uuid", nullable: false),
                    Description = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: false),
                    ReceiptNumber = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    AmountTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    AttachmentUrl = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    ChartOfAccountId = table.Column<Guid>(type: "uuid", nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_imprest_retirement_lines", x => x.Id);
                    table.ForeignKey(
                        name: "FK_imprest_retirement_lines_finance_requests_FinanceRequestId",
                        column: x => x.FinanceRequestId,
                        principalSchema: "finance",
                        principalTable: "finance_requests",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "journal_lines",
                schema: "finance",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    JournalEntryId = table.Column<Guid>(type: "uuid", nullable: false),
                    ChartOfAccountId = table.Column<Guid>(type: "uuid", nullable: false),
                    Description = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: true),
                    DebitTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    CreditTzs = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    DepartmentId = table.Column<Guid>(type: "uuid", nullable: true),
                    CostCenter = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_journal_lines", x => x.Id);
                    table.ForeignKey(
                        name: "FK_journal_lines_chart_of_accounts_ChartOfAccountId",
                        column: x => x.ChartOfAccountId,
                        principalSchema: "finance",
                        principalTable: "chart_of_accounts",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_journal_lines_journal_entries_JournalEntryId",
                        column: x => x.JournalEntryId,
                        principalSchema: "finance",
                        principalTable: "journal_entries",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_chart_of_accounts_BusinessUnitId_AccountCode",
                schema: "finance",
                table: "chart_of_accounts",
                columns: new[] { "BusinessUnitId", "AccountCode" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_finance_requests_BusinessUnitId_Status_CreatedAt",
                schema: "finance",
                table: "finance_requests",
                columns: new[] { "BusinessUnitId", "Status", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_finance_requests_RequesterUserId_Status",
                schema: "finance",
                table: "finance_requests",
                columns: new[] { "RequesterUserId", "Status" });

            migrationBuilder.CreateIndex(
                name: "IX_finance_requests_RequestNumber",
                schema: "finance",
                table: "finance_requests",
                column: "RequestNumber",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_financial_accounts_BusinessUnitId_Name",
                schema: "finance",
                table: "financial_accounts",
                columns: new[] { "BusinessUnitId", "Name" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_fiscal_periods_BusinessUnitId_Year_Month",
                schema: "finance",
                table: "fiscal_periods",
                columns: new[] { "BusinessUnitId", "Year", "Month" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_imprest_retirement_lines_FinanceRequestId",
                schema: "finance",
                table: "imprest_retirement_lines",
                column: "FinanceRequestId");

            migrationBuilder.CreateIndex(
                name: "IX_journal_entries_BusinessUnitId_EntryDate",
                schema: "finance",
                table: "journal_entries",
                columns: new[] { "BusinessUnitId", "EntryDate" });

            migrationBuilder.CreateIndex(
                name: "IX_journal_entries_EntryNumber",
                schema: "finance",
                table: "journal_entries",
                column: "EntryNumber",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_journal_entries_SourceType_SourceEntityId",
                schema: "finance",
                table: "journal_entries",
                columns: new[] { "SourceType", "SourceEntityId" });

            migrationBuilder.CreateIndex(
                name: "IX_journal_lines_ChartOfAccountId",
                schema: "finance",
                table: "journal_lines",
                column: "ChartOfAccountId");

            migrationBuilder.CreateIndex(
                name: "IX_journal_lines_JournalEntryId",
                schema: "finance",
                table: "journal_lines",
                column: "JournalEntryId");

            migrationBuilder.CreateIndex(
                name: "IX_tax_codes_BusinessUnitId_Code",
                schema: "finance",
                table: "tax_codes",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "financial_accounts",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "fiscal_periods",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "imprest_retirement_lines",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "journal_lines",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "tax_codes",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "finance_requests",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "chart_of_accounts",
                schema: "finance");

            migrationBuilder.DropTable(
                name: "journal_entries",
                schema: "finance");

            migrationBuilder.DropColumn(
                name: "AdditionalBusinessUnitIdsCsv",
                schema: "iam",
                table: "users");

            migrationBuilder.DropColumn(
                name: "SecondaryRolesCsv",
                schema: "iam",
                table: "users");

            migrationBuilder.DropColumn(
                name: "FinancialAccountId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "JournalEntryId",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "WithholdingTaxTzs",
                schema: "finance",
                table: "payments");

            migrationBuilder.DropColumn(
                name: "JournalEntryId",
                schema: "finance",
                table: "invoices");

            migrationBuilder.DropColumn(
                name: "CurrentDueReturnAtUtc",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "IsLongTermCustody",
                schema: "assets",
                table: "asset_items");

            migrationBuilder.DropColumn(
                name: "DurationLabel",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "ExpectedReturnAtUtc",
                schema: "assets",
                table: "asset_checkout_logs");

            migrationBuilder.DropColumn(
                name: "IsLongTermCustody",
                schema: "assets",
                table: "asset_checkout_logs");
        }
    }
}
