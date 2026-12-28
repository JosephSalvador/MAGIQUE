using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

namespace Magique.Infrastructure.Persistence.Migrations;

[DbContext(typeof(MagiqueDbContext))]
[Migration("20261227090000_CashierWorkflowLedger")]
public sealed class CashierWorkflowLedger : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder) => migrationBuilder.AlterColumn<string>(
        name: "Value", schema: "org", table: "system_settings", type: "text", nullable: false,
        oldClrType: typeof(string), oldType: "character varying(2000)", oldMaxLength: 2000);
    protected override void Down(MigrationBuilder migrationBuilder) => migrationBuilder.AlterColumn<string>(
        name: "Value", schema: "org", table: "system_settings", type: "character varying(2000)", maxLength: 2000,
        nullable: false, oldClrType: typeof(string), oldType: "text");
}
