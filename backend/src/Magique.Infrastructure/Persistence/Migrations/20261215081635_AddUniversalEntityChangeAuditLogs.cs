using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddUniversalEntityChangeAuditLogs : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "entity_change_audit_logs",
                schema: "audit",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Timestamp = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    CorrelationId = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    ActorUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    ActorEmployeeCode = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    ActorName = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: true),
                    Module = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    EntityName = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    EntityId = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    Operation = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    ChangedColumns = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: true),
                    OldValuesJson = table.Column<string>(type: "text", nullable: true),
                    NewValuesJson = table.Column<string>(type: "text", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_entity_change_audit_logs", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_entity_change_audit_logs_ActorUserId",
                schema: "audit",
                table: "entity_change_audit_logs",
                column: "ActorUserId");

            migrationBuilder.CreateIndex(
                name: "IX_entity_change_audit_logs_EntityName_EntityId",
                schema: "audit",
                table: "entity_change_audit_logs",
                columns: new[] { "EntityName", "EntityId" });

            migrationBuilder.CreateIndex(
                name: "IX_entity_change_audit_logs_Module_Timestamp",
                schema: "audit",
                table: "entity_change_audit_logs",
                columns: new[] { "Module", "Timestamp" });

            migrationBuilder.CreateIndex(
                name: "IX_entity_change_audit_logs_Timestamp",
                schema: "audit",
                table: "entity_change_audit_logs",
                column: "Timestamp");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "entity_change_audit_logs",
                schema: "audit");
        }
    }
}
