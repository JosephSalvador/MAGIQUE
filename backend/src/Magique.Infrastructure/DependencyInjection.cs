using System.Text;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Sync;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Magique.Infrastructure.Storage;
using Magique.Infrastructure.Sync;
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
        IConfiguration configuration,
        bool isDevelopment = false)
    {
        var connectionString = configuration.GetConnectionString("DefaultConnection");
        if (string.IsNullOrWhiteSpace(connectionString))
        {
            if (!isDevelopment)
            {
                throw new InvalidOperationException(
                    "ConnectionStrings:DefaultConnection must be configured via environment variables or secret store in non-development environments.");
            }
            connectionString = "Host=localhost;Port=5432;Database=magique_business_os;Username=postgres;Password=SecretPostgresPassword123!";
        }

        var syncOptions = new SyncOptions();
        configuration.GetSection(SyncOptions.SectionName).Bind(syncOptions);
        services.AddSingleton(syncOptions);

        services.AddHttpContextAccessor();
        services.AddScoped<AuditSaveChangesInterceptor>();
        services.AddSingleton<SyncOutboxSaveChangesInterceptor>();

        services.AddDbContext<MagiqueDbContext>((sp, options) =>
        {
            options.UseNpgsql(connectionString, b => b.MigrationsAssembly(typeof(MagiqueDbContext).Assembly.FullName));
            options.AddInterceptors(
                sp.GetRequiredService<AuditSaveChangesInterceptor>(),
                sp.GetRequiredService<SyncOutboxSaveChangesInterceptor>());
            options.ConfigureWarnings(w => w.Ignore(Microsoft.EntityFrameworkCore.Diagnostics.RelationalEventId.PendingModelChangesWarning));
        });

        services.AddScoped<IMagiqueDbContext>(provider => provider.GetRequiredService<MagiqueDbContext>());

        services.AddSingleton<IPinHasher, Argon2PinHasher>();
        services.AddSingleton<IPasswordHasher, Pbkdf2PasswordHasher>();
        services.AddSingleton<IJwtTokenGenerator, JwtTokenGenerator>();

        var storageProvider = configuration["Storage:Provider"];
        if (string.Equals(storageProvider, "R2", StringComparison.OrdinalIgnoreCase))
        {
            services.AddSingleton<R2FileStorageService>();
            services.AddSingleton<IFileStorageService>(sp => sp.GetRequiredService<R2FileStorageService>());
            services.AddSingleton<IAppReleaseStorageService>(sp => sp.GetRequiredService<R2FileStorageService>());
        }
        else
        {
            services.AddScoped<LocalFileStorageService>();
            services.AddScoped<IFileStorageService>(sp => sp.GetRequiredService<LocalFileStorageService>());
            services.AddScoped<IAppReleaseStorageService>(sp => sp.GetRequiredService<LocalFileStorageService>());
        }

        services.AddScoped<ISecurityAuditService, SecurityAuditService>();
        services.AddScoped<IInvoiceSequenceGenerator, Magique.Infrastructure.Persistence.Services.InvoiceSequenceGenerator>();
        services.AddScoped<IEmployeeCodeGenerator, Magique.Infrastructure.Persistence.Services.EmployeeCodeGenerator>();
        services.AddScoped<ISystemSettingsProvider, Magique.Infrastructure.Persistence.Services.SystemSettingsProvider>();
        services.AddScoped<IStepUpPinVerifier, StepUpPinVerifier>();

        // Real-Time Notifications (Phase 1 DB, Phase 2 SSE Broadcaster, Phase 3 External Channels + Scheduler)
        services.AddSingleton<INotificationBroadcaster, Magique.Infrastructure.Notifications.NotificationBroadcaster>();
        services.AddSingleton<IExternalNotificationDispatcher, Magique.Infrastructure.Notifications.ExternalNotificationDispatcher>();
        services.AddScoped<INotificationService, Magique.Infrastructure.Notifications.NotificationService>();
        services.AddHostedService<Magique.Infrastructure.Notifications.NotificationSchedulerService>();

        // Two-Way Server-to-Server Synchronization (Transactional Outbox/Inbox + Resumable Attachments)
        services.AddScoped<SyncApplyEngine>();
        services.AddScoped<SyncAttachmentService>();
        services.AddSingleton<OfficeSyncBackgroundService>();
        services.AddSingleton<ISyncCoordinator>(sp => sp.GetRequiredService<OfficeSyncBackgroundService>());
        services.AddHostedService(sp => sp.GetRequiredService<OfficeSyncBackgroundService>());

        var jwtSecret = configuration["JwtSettings:Secret"];
        if (string.IsNullOrWhiteSpace(jwtSecret) || jwtSecret.Length < 32)
        {
            if (!isDevelopment)
            {
                throw new InvalidOperationException(
                    "JwtSettings:Secret must be configured with at least 32 characters in non-development environments.");
            }
            jwtSecret = "DevOnlyMagiqueBusinessOsJwtSigningKey_ChangeInProduction_AtLeast64Chars!";
        }

        var jwtIssuer = configuration["JwtSettings:Issuer"] ?? "MagiqueBusinessOS";
        var jwtAudience = configuration["JwtSettings:Audience"] ?? "MagiqueClients";

        services.AddAuthentication(options =>
        {
            options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
            options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
        })
        .AddJwtBearer(options =>
        {
            options.RequireHttpsMetadata = !isDevelopment;
            options.SaveToken = true;
            options.TokenValidationParameters = new TokenValidationParameters
            {
                ValidateIssuerSigningKey = true,
                IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtSecret)),
                ValidateIssuer = true,
                ValidIssuer = jwtIssuer,
                ValidateAudience = true,
                ValidAudience = jwtAudience,
                ValidateLifetime = true,
                ClockSkew = TimeSpan.Zero
            };
        });

        services.AddAuthorization(options =>
        {
            options.AddPolicy("ClientPortalOnly", policy =>
            {
                policy.RequireAuthenticatedUser();
                policy.RequireClaim("account_status", Magique.Domain.Enums.AccountStatus.Active.ToString());
                policy.RequireClaim("user_type", Magique.Domain.Enums.UserType.ClientPortal.ToString());
            });
        });
        services.AddSingleton<Microsoft.AspNetCore.Authorization.IAuthorizationPolicyProvider, Magique.Infrastructure.Security.Authorization.PermissionPolicyProvider>();
        services.AddScoped<Microsoft.AspNetCore.Authorization.IAuthorizationHandler, Magique.Infrastructure.Security.Authorization.PermissionAuthorizationHandler>();

        return services;
    }
}
