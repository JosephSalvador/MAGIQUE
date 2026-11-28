using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class DrinkRecipeConfiguration : IEntityTypeConfiguration<DrinkRecipe>
{
    public void Configure(EntityTypeBuilder<DrinkRecipe> builder)
    {
        builder.ToTable("drink_recipes", DbSchemas.Hospitality);

        builder.HasKey(r => r.Id);

        builder.Property(r => r.Code).IsRequired().HasMaxLength(64);
        builder.HasIndex(r => new { r.BusinessUnitId, r.Code }).IsUnique();

        builder.Property(r => r.Name).IsRequired().HasMaxLength(200);
        builder.Property(r => r.Category).IsRequired().HasMaxLength(80);
        builder.Property(r => r.BusinessUnitName).HasMaxLength(200);
        builder.Property(r => r.SellingPriceTzs).HasColumnType("numeric(18,2)");

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(r => r.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasMany(r => r.Ingredients)
            .WithOne(i => i.DrinkRecipe)
            .HasForeignKey(i => i.DrinkRecipeId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class DrinkRecipeIngredientConfiguration : IEntityTypeConfiguration<DrinkRecipeIngredient>
{
    public void Configure(EntityTypeBuilder<DrinkRecipeIngredient> builder)
    {
        builder.ToTable("drink_recipe_ingredients", DbSchemas.Hospitality);

        builder.HasKey(i => i.Id);

        builder.HasOne(i => i.BarProduct)
            .WithMany()
            .HasForeignKey(i => i.BarProductId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}
