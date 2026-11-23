using System.Text;
using Magique.Application.Common.Interfaces;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Magique.Infrastructure.Storage;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.IdentityModel.Tokens;

namespace Magique.Infrastructure;

public static class DependencyInjection
{
    public static IServiceCollection AddInfrastructure(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        var connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? "Host=localhost;Port=5432;Database=magique_business_os;Username=postgres;Password=SecretPostgresPassword123!";

        services.AddDbContext<MagiqueDbContext>(options =>
        {
            options.UseNpgsql(connectionString, b => b.MigrationsAssembly(typeof(MagiqueDbContext).Assembly.FullName));
            options.ConfigureWarnings(w => w.Ignore(Microsoft.EntityFrameworkCore.Diagnostics.RelationalEventId.PendingModelChangesWarning));
        });

        services.AddScoped<IMagiqueDbContext>(provider => provider.GetRequiredService<MagiqueDbContext>());

        services.AddHttpContextAccessor();

        services.AddSingleton<IPinHasher, Argon2PinHasher>();
        services.AddSingleton<IPasswordHasher, Pbkdf2PasswordHasher>();
        services.AddSingleton<IJwtTokenGenerator, JwtTokenGenerator>();
        var storageProvider = configuration["Storage:Provider"];
        if (string.Equals(storageProvider, "R2", StringComparison.OrdinalIgnoreCase))
        {
            services.AddSingleton<IFileStorageService, R2FileStorageService>();
        }
        else
        {
            services.AddScoped<IFileStorageService, LocalFileStorageService>();
        }
        services.AddScoped<ISecurityAuditService, SecurityAuditService>();
        services.AddScoped<Magique.Application.Common.Interfaces.IInvoiceSequenceGenerator, Magique.Infrastructure.Persistence.Services.InvoiceSequenceGenerator>();

        var jwtSecret = configuration["JwtSettings:Secret"] ?? "MagiqueGroupSuperSecretKey2026EnterpriseLengthMustBeLongerThan32Chars!";
        var jwtIssuer = configuration["JwtSettings:Issuer"] ?? "MagiqueBusinessOS";
        var jwtAudience = configuration["JwtSettings:Audience"] ?? "MagiqueClients";

        services.AddAuthentication(options =>
        {
            options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
            options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
        })
        .AddJwtBearer(options =>
        {
            options.RequireHttpsMetadata = false;
            options.SaveToken = true;
            options.TokenValidationParameters = new TokenValidationParameters
            {
                ValidateIssuerSigningKey = true,
                IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtSecret)),
                ValidateIssuer = true,
                ValidIssuer = jwtIssuer,
                ValidateAudience = true,
                ValidAudience = jwtAudience,
                ClockSkew = TimeSpan.Zero
            };
        });

        services.AddAuthorization();
        services.AddSingleton<Microsoft.AspNetCore.Authorization.IAuthorizationPolicyProvider, Magique.Infrastructure.Security.Authorization.PermissionPolicyProvider>();
        services.AddScoped<Microsoft.AspNetCore.Authorization.IAuthorizationHandler, Magique.Infrastructure.Security.Authorization.PermissionAuthorizationHandler>();

        return services;
    }
}
