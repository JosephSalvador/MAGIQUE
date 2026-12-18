using System;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Magique.Infrastructure.Persistence;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    [DbContext(typeof(MagiqueDbContext))]
    [Migration("20261219000100_AddBarOrderAmendments")]
    public partial class AddBarOrderAmendments : Migration
    {
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(name: "ReplacedByItemId", schema: "hospitality", table: "bar_order_items", type: "uuid", nullable: true);
            migrationBuilder.AddColumn<string>(name: "AmendmentReason", schema: "hospitality", table: "bar_order_items", type: "text", nullable: true);
            migrationBuilder.AddColumn<Guid>(name: "AmendmentApprovedByUserId", schema: "hospitality", table: "bar_order_items", type: "uuid", nullable: true);
            migrationBuilder.AddColumn<DateTime>(name: "AmendedAtUtc", schema: "hospitality", table: "bar_order_items", type: "timestamp with time zone", nullable: true);
            migrationBuilder.AddColumn<string>(name: "AmendmentDisposition", schema: "hospitality", table: "bar_order_items", type: "text", nullable: true);
        }

        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(name: "ReplacedByItemId", schema: "hospitality", table: "bar_order_items");
            migrationBuilder.DropColumn(name: "AmendmentReason", schema: "hospitality", table: "bar_order_items");
            migrationBuilder.DropColumn(name: "AmendmentApprovedByUserId", schema: "hospitality", table: "bar_order_items");
            migrationBuilder.DropColumn(name: "AmendedAtUtc", schema: "hospitality", table: "bar_order_items");
            migrationBuilder.DropColumn(name: "AmendmentDisposition", schema: "hospitality", table: "bar_order_items");
        }
    }
}
