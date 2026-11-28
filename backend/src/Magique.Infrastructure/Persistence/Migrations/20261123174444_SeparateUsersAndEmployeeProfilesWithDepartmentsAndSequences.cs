using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class SeparateUsersAndEmployeeProfilesWithDepartmentsAndSequences : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropPrimaryKey(
                name: "PK_employee_users",
                table: "employee_users");

            migrationBuilder.RenameTable(
                name: "employee_users",
                newName: "users");

            migrationBuilder.RenameIndex(
                name: "IX_employee_users_EmployeeCode",
                table: "users",
                newName: "IX_users_EmployeeCode");

            migrationBuilder.RenameIndex(
                name: "IX_employee_users_Email",
                table: "users",
                newName: "IX_users_Email");

            migrationBuilder.AddColumn<Guid>(
                name: "DepartmentId",
                table: "users",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "UserType",
                table: "users",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddPrimaryKey(
                name: "PK_users",
                table: "users",
                column: "Id");

            migrationBuilder.CreateTable(
                name: "departments",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    Name = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    Description = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: true),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_departments", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "employee_profiles",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    UserId = table.Column<Guid>(type: "uuid", nullable: false),
                    EmployeeCode = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    EmploymentType = table.Column<int>(type: "integer", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: true),
                    DepartmentId = table.Column<Guid>(type: "uuid", nullable: true),
                    DepartmentName = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    JobTitle = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    OfficeLocation = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: true),
                    HireDate = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_employee_profiles", x => x.Id);
                    table.ForeignKey(
                        name: "FK_employee_profiles_users_UserId",
                        column: x => x.UserId,
                        principalTable: "users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "identity_code_sequences",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Prefix = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                    CurrentValue = table.Column<int>(type: "integer", nullable: false),
                    MinPadding = table.Column<int>(type: "integer", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_identity_code_sequences", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_departments_BusinessUnitId_Code",
                table: "departments",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_departments_BusinessUnitId_Name",
                table: "departments",
                columns: new[] { "BusinessUnitId", "Name" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_BusinessUnitId_DepartmentId",
                table: "employee_profiles",
                columns: new[] { "BusinessUnitId", "DepartmentId" });

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_EmployeeCode",
                table: "employee_profiles",
                column: "EmployeeCode",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_employee_profiles_UserId",
                table: "employee_profiles",
                column: "UserId",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_identity_code_sequences_Prefix",
                table: "identity_code_sequences",
                column: "Prefix",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "departments");

            migrationBuilder.DropTable(
                name: "employee_profiles");

            migrationBuilder.DropTable(
                name: "identity_code_sequences");

            migrationBuilder.DropPrimaryKey(
                name: "PK_users",
                table: "users");

            migrationBuilder.DropColumn(
                name: "DepartmentId",
                table: "users");

            migrationBuilder.DropColumn(
                name: "UserType",
                table: "users");

            migrationBuilder.RenameTable(
                name: "users",
                newName: "employee_users");

            migrationBuilder.RenameIndex(
                name: "IX_users_EmployeeCode",
                table: "employee_users",
                newName: "IX_employee_users_EmployeeCode");

            migrationBuilder.RenameIndex(
                name: "IX_users_Email",
                table: "employee_users",
                newName: "IX_employee_users_Email");

            migrationBuilder.AddPrimaryKey(
                name: "PK_employee_users",
                table: "employee_users",
                column: "Id");
        }
    }
}
