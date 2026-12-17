using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class BarCreditApproval : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "CreditApprovalReason",
                schema: "hospitality",
                table: "bar_station_tickets",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "CreditApprovedBy",
                schema: "hospitality",
                table: "bar_station_tickets",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "RequiresCreditApproval",
                schema: "hospitality",
                table: "bar_station_tickets",
                type: "boolean",
                nullable: false,
                defaultValue: false);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "CreditApprovalReason",
                schema: "hospitality",
                table: "bar_station_tickets");

            migrationBuilder.DropColumn(
                name: "CreditApprovedBy",
                schema: "hospitality",
                table: "bar_station_tickets");

            migrationBuilder.DropColumn(
                name: "RequiresCreditApproval",
                schema: "hospitality",
                table: "bar_station_tickets");
        }
    }
}
