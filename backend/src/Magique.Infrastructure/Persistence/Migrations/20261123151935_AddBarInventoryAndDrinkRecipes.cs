using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Magique.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddBarInventoryAndDrinkRecipes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "bar_products",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitName = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    OfficeLocation = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Code = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Name = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Category = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    UnitType = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    VolumeMl = table.Column<int>(type: "integer", nullable: false),
                    PriceTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    MainStoreUnits = table.Column<int>(type: "integer", nullable: false),
                    FrontBarUnits = table.Column<int>(type: "integer", nullable: false),
                    FrontBarOpenMl = table.Column<int>(type: "integer", nullable: false),
                    MinReorderPoint = table.Column<int>(type: "integer", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_bar_products", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "drink_recipes",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitId = table.Column<Guid>(type: "uuid", nullable: false),
                    BusinessUnitName = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Code = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    Name = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    Category = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    SellingPriceTzs = table.Column<decimal>(type: "numeric(18,2)", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "timestamp without time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_drink_recipes", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "drink_recipe_ingredients",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    DrinkRecipeId = table.Column<Guid>(type: "uuid", nullable: false),
                    BarProductId = table.Column<Guid>(type: "uuid", nullable: false),
                    PortionMl = table.Column<int>(type: "integer", nullable: false),
                    ServingsCount = table.Column<int>(type: "integer", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_drink_recipe_ingredients", x => x.Id);
                    table.ForeignKey(
                        name: "FK_drink_recipe_ingredients_bar_products_BarProductId",
                        column: x => x.BarProductId,
                        principalTable: "bar_products",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_drink_recipe_ingredients_drink_recipes_DrinkRecipeId",
                        column: x => x.DrinkRecipeId,
                        principalTable: "drink_recipes",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_bar_products_BusinessUnitId_Code",
                table: "bar_products",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_drink_recipe_ingredients_BarProductId",
                table: "drink_recipe_ingredients",
                column: "BarProductId");

            migrationBuilder.CreateIndex(
                name: "IX_drink_recipe_ingredients_DrinkRecipeId",
                table: "drink_recipe_ingredients",
                column: "DrinkRecipeId");

            migrationBuilder.CreateIndex(
                name: "IX_drink_recipes_BusinessUnitId_Code",
                table: "drink_recipes",
                columns: new[] { "BusinessUnitId", "Code" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "drink_recipe_ingredients");

            migrationBuilder.DropTable(
                name: "bar_products");

            migrationBuilder.DropTable(
                name: "drink_recipes");
        }
    }
}
