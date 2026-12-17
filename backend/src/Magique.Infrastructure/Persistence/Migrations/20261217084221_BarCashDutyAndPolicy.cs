using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class BarCashDutyAndPolicy : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<decimal>(
                name: "CashInTransitTzs",
                schema: "hospitality",
                table: "bar_orders",
                type: "numeric(18,2)",
                precision: 18,
                scale: 2,
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.CreateTable(
                name: "bar_cash_custody",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    OrderId = table.Column<Guid>(type: "uuid", nullable: false),
                    CollectorId = table.Column<Guid>(type: "uuid", nullable: false),
                    Amount = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false),
                    CollectedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    BatchId = table.Column<Guid>(type: "uuid", nullable: true),
                    SubmittedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    CashierId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReceivedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true),
                    Received = table.Column<decimal>(type: "numeric(18,2)", precision: 18, scale: 2, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_cash_custody", x => x.Id);
                    table.ForeignKey(
                        name: "FK_bar_cash_custody_bar_orders_OrderId",
                        column: x => x.OrderId,
                        principalSchema: "hospitality",
                        principalTable: "bar_orders",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bar_counter_policies",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    StationId = table.Column<Guid>(type: "uuid", nullable: false),
                    ManagerId = table.Column<Guid>(type: "uuid", nullable: false),
                    Mode = table.Column<string>(type: "text", nullable: false),
                    Reason = table.Column<string>(type: "text", nullable: false),
                    FromUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UntilUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_counter_policies", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "bar_duties",
                schema: "hospitality",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    StationId = table.Column<Guid>(type: "uuid", nullable: false),
                    EmployeeId = table.Column<Guid>(type: "uuid", nullable: false),
                    ManagerId = table.Column<Guid>(type: "uuid", nullable: false),
                    Reason = table.Column<string>(type: "text", nullable: false),
                    FromUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UntilUtc = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    AcceptedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_duties", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_bar_cash_custody_BatchId",
                schema: "hospitality",
                table: "bar_cash_custody",
                column: "BatchId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_cash_custody_BusinessUnitId_CollectorId_ReceivedAt",
                schema: "hospitality",
                table: "bar_cash_custody",
                columns: new[] { "BusinessUnitId", "CollectorId", "ReceivedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_cash_custody_OrderId",
                schema: "hospitality",
                table: "bar_cash_custody",
                column: "OrderId");

            migrationBuilder.CreateIndex(
                name: "IX_bar_counter_policies_StationId_FromUtc",
                schema: "hospitality",
                table: "bar_counter_policies",
                columns: new[] { "StationId", "FromUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_bar_duties_EmployeeId_StationId_UntilUtc",
                schema: "hospitality",
                table: "bar_duties",
                columns: new[] { "EmployeeId", "StationId", "UntilUtc" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "bar_cash_custody",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_counter_policies",
                schema: "hospitality");

            migrationBuilder.DropTable(
                name: "bar_duties",
                schema: "hospitality");

            migrationBuilder.DropColumn(
                name: "CashInTransitTzs",
                schema: "hospitality",
                table: "bar_orders");
        }
    }
}
