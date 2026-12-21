using Magique.Api.Middleware;
using Magique.Application;
using Magique.Application.Common.Interfaces;
using Magique.Infrastructure;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Seed;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.EntityFrameworkCore;
using Microsoft.OpenApi.Models;

AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

var builder = WebApplication.CreateBuilder(args);
builder.Host.UseWindowsService();

// 1. Register Clean Architecture Application & Infrastructure Layers (includes FluentValidation, PBAC, SecurityStamp revocation)
builder.Services.AddApplication();
builder.Services.AddInfrastructure(builder.Configuration, builder.Environment.IsDevelopment());
builder.Services.AddSingleton<Magique.Api.Security.PrivateFileStore>();
builder.Services.AddScoped<Magique.Api.Services.MyPosCatalogSeedService>();
builder.Services.AddResponseCompression(options =>
{
    options.EnableForHttps = true;
    options.MimeTypes = ["application/json"];
});

// 2. Add API Controllers (accept both string and numeric enum values for clean REST interoperability)
builder.Services.AddControllers()
    .AddJsonOptions(options =>
    {
        options.JsonSerializerOptions.Converters.Add(new System.Text.Json.Serialization.JsonStringEnumConverter());
    });

// 3. Configure Forwarded Headers (Behind Cloudflare Proxy / Azure Container Apps / Caddy)
builder.Services.Configure<ForwardedHeadersOptions>(options =>
{
    options.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
    options.ForwardLimit = 2;
    options.KnownIPNetworks.Clear();
    options.KnownProxies.Clear();
});

// 4. Configure Strict CORS (No wildcard *.pages.dev; localhost allowed only in Development)
var configuredOrigins = (builder.Configuration["Cors:AllowedOrigins"] ?? "")
    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
    .Select(o => o.TrimEnd('/'))
    .ToHashSet(StringComparer.OrdinalIgnoreCase);
configuredOrigins.Add("https://magique.joberthix.xyz");
configuredOrigins.Add("https://clients.joberthix.xyz");

var isDev = builder.Environment.IsDevelopment();
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowFlutterClients", policy =>
    {
        policy.SetIsOriginAllowed(origin =>
              {
                  if (!Uri.TryCreate(origin, UriKind.Absolute, out var uri)) return false;
                  if (isDev && uri.Host is "localhost" or "127.0.0.1") return true;
                  return configuredOrigins.Contains(origin.TrimEnd('/'));
              })
              .AllowAnyHeader()
              .AllowAnyMethod()
              .AllowCredentials();
    });
});

// 5. Configure Sliding-Window IP Rate Limiter (Uses validated RemoteIpAddress after UseForwardedHeaders)
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.OnRejected = async (context, token) =>
    {
        context.HttpContext.Response.ContentType = "application/json";
        context.HttpContext.Response.Headers.RetryAfter = "60";
        await context.HttpContext.Response.WriteAsync(
            "{\"message\":\"Rate limit exceeded. Too many authentication attempts from your IP address. Please wait 60 seconds before retrying.\",\"retryAfterSeconds\":60}",
            cancellationToken: token);
    };

    options.AddPolicy("OfflineJournalRateLimit", httpContext =>
        System.Threading.RateLimiting.RateLimitPartition.GetSlidingWindowLimiter(
            httpContext.Connection.RemoteIpAddress?.ToString() ?? "client_loopback",
            _ => new System.Threading.RateLimiting.SlidingWindowRateLimiterOptions
            {
                PermitLimit = 300, Window = TimeSpan.FromMinutes(1), SegmentsPerWindow = 6, QueueLimit = 0
            }));

    options.AddPolicy("AuthRateLimit", httpContext =>
    {
        var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "client_loopback";

        return System.Threading.RateLimiting.RateLimitPartition.GetSlidingWindowLimiter(
            clientIp,
            _ => new System.Threading.RateLimiting.SlidingWindowRateLimiterOptions
            {
                PermitLimit = 10,
                Window = TimeSpan.FromMinutes(1),
                SegmentsPerWindow = 6,
                QueueLimit = 0
            });
    });

    options.AddPolicy("GuestQrRateLimit", httpContext =>
    {
        var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "guest_loopback";
        return System.Threading.RateLimiting.RateLimitPartition.GetSlidingWindowLimiter(
            clientIp,
            _ => new System.Threading.RateLimiting.SlidingWindowRateLimiterOptions
            {
                PermitLimit = 60,
                Window = TimeSpan.FromMinutes(1),
                SegmentsPerWindow = 6,
                QueueLimit = 0
            });
    });
});

// 6. Configure Swagger / OpenAPI (Development only)
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.CustomSchemaIds(type => type.FullName?.Replace("+", ".") ?? type.Name);
    c.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "Magique Business OS (MBOS) API",
        Version = "v1",
        Description = "Enterprise Multi-Business Asset, Bar Inventory, Invoicing & IAM Operations API for Magique Group."
    });

    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Description = "JWT Authorization header using the Bearer scheme. Example: \"Authorization: Bearer {token}\"",
        Name = "Authorization",
        In = ParameterLocation.Header,
        Type = SecuritySchemeType.Http,
        Scheme = "Bearer",
        BearerFormat = "JWT"
    });

    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        {
            new OpenApiSecurityScheme
            {
                Reference = new OpenApiReference
                {
                    Type = ReferenceType.SecurityScheme,
                    Id = "Bearer"
                }
            },
            Array.Empty<string>()
        }
    });
});

var app = builder.Build();

// One-off catalog maintenance. Never migrate, reseed users or start the web host here.
if (args is ["lounge-catalog-preview"] or ["lounge-catalog-import"])
{
    using var catalogScope = app.Services.CreateScope();
    var db = catalogScope.ServiceProvider.GetRequiredService<MagiqueDbContext>();
    var unit = await db.BusinessUnits.Where(b => b.Code == "MQ-LOUNGE" && b.IsActive)
        .Select(b => new { b.Id, b.Name }).SingleAsync();
    var applyCatalog = args[0] == "lounge-catalog-import";
    foreach (var counter in await db.BarStations.Where(s => s.BusinessUnitId == unit.Id && s.IsActive)
        .Select(s => new {s.Name, s.StationType, s.TracksStock}).ToListAsync())
        Console.WriteLine($"Counter: {counter.Name} / {counter.StationType} / stock={counter.TracksStock}");
    if (!applyCatalog)
    {
        var names = await db.BarProducts.Where(p => p.BusinessUnitId == unit.Id).Select(p => p.Name).ToListAsync();
        Console.WriteLine($"Catalog sample: {names.Count} items, {string.Join(", ", names.Take(20))}");
    }
    var prices = Magique.Api.Controllers.MagicalItem.Rows
        .GroupBy(i => Magique.Api.Controllers.BarController.CatalogKey(i.Name))
        .Where(g => g.All(i => i.Price > 0) && g.Select(i => i.Price).Distinct().Count() == 1)
        .SelectMany(g => g).ToDictionary(i => i.Number, i => i.Price);
    var result = await Magique.Api.Controllers.BarController.ImportLoungeAsync(db, unit.Id,
        applyCatalog ? prices : null, CancellationToken.None);
    var json = System.Text.Json.JsonSerializer.SerializeToElement(result);
    var items = json.GetProperty("preview").EnumerateArray().ToArray();
    Console.WriteLine($"Lounge catalog: {unit.Name}, {items.Length} unique, " +
        $"{items.Count(i => i.GetProperty("matched").GetBoolean())} existing, " +
        $"{items.Count(i => i.GetProperty("price").GetDecimal() == 0)} price checks, " +
        $"{json.GetProperty("added")} added.");
    return;
}

// One-off idempotent MyPOS v5.8 catalog + opening stock seed CLI.
if (args.Contains("--seed-mypos", StringComparer.OrdinalIgnoreCase))
{
    string? GetArg(string name)
    {
        var idx = Array.FindIndex(args, a => string.Equals(a, name, StringComparison.OrdinalIgnoreCase));
        return idx >= 0 && idx + 1 < args.Length ? args[idx + 1] : null;
    }

    var jsonPath = GetArg("--seed-mypos");
    var buRaw = GetArg("--business-unit");
    var dryRun = args.Contains("--dry-run", StringComparer.OrdinalIgnoreCase);

    if (string.IsNullOrWhiteSpace(jsonPath) || !File.Exists(jsonPath))
    {
        Console.Error.WriteLine("ERROR: Provide a valid path to --seed-mypos <jsonPath>.");
        Environment.ExitCode = 1;
        return;
    }
    if (!Guid.TryParse(buRaw, out var buId))
    {
        Console.Error.WriteLine("ERROR: Provide a valid GUID for --business-unit <guid>.");
        Environment.ExitCode = 1;
        return;
    }

    var seedJson = await File.ReadAllTextAsync(jsonPath);
    var seedItems = System.Text.Json.JsonSerializer.Deserialize<List<Magique.Api.Services.MyPosSeedItem>>(
        seedJson,
        new System.Text.Json.JsonSerializerOptions { PropertyNameCaseInsensitive = true })
        ?? throw new InvalidOperationException("Seed JSON deserialized to null.");

    using var seedScope = app.Services.CreateScope();
    var seeder = seedScope.ServiceProvider.GetRequiredService<Magique.Api.Services.MyPosCatalogSeedService>();
    var seedResult = await seeder.SeedAsync(buId, seedItems, dryRun, CancellationToken.None);
    Console.WriteLine(System.Text.Json.JsonSerializer.Serialize(seedResult, new System.Text.Json.JsonSerializerOptions { WriteIndented = true }));
    return;
}

// 7. Database Auto-Migration & Controlled Master Data Seeding
using (var scope = app.Services.CreateScope())
{
    var services = scope.ServiceProvider;
    var logger = services.GetRequiredService<ILogger<Program>>();
    try
    {
        var context = services.GetRequiredService<MagiqueDbContext>();
        var passwordHasher = services.GetRequiredService<IPasswordHasher>();
        var pinHasher = services.GetRequiredService<IPinHasher>();

        // 1. Run migrations first so all tables (including hospitality.bar_stations) and schemas exist
        try
        {
            await context.Database.MigrateAsync();
        }
        catch (Exception ex)
        {
            if (!app.Environment.IsDevelopment())
            {
                throw;
            }
            logger.LogWarning("EF Migration note (non-fatal): {Msg}", ex.Message);
        }

        // 2. Auto-heal PostgreSQL IAM users schema columns for Google SSO & Workstation Terminals if needed
        try
        {
            await context.Database.ExecuteSqlRawAsync(@"
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""GoogleSubjectId"" VARCHAR(128);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""LastKnownIp"" VARCHAR(64);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""LastKnownDeviceName"" VARCHAR(128);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""PinSalt"" VARCHAR(128);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""PinHash"" VARCHAR(256);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""SecondaryRolesCsv"" VARCHAR(512);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""AdditionalBusinessUnitIdsCsv"" VARCHAR(1024);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""PendingInitialPassword"" VARCHAR(64);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""PendingInitialPin"" VARCHAR(16);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""MustChangePassword"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""IsBarDutyBlocked"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""BarDutyBlockReason"" VARCHAR(240);
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""RequiresEmptyBottleReturn"" BOOLEAN NOT NULL DEFAULT TRUE;
                ALTER TABLE hospitality.bar_shifts ADD COLUMN IF NOT EXISTS ""OpeningCashFloatTzs"" NUMERIC(18,2) NOT NULL DEFAULT 0;
                ALTER TABLE hospitality.bar_shifts ADD COLUMN IF NOT EXISTS ""OvernightVarianceUnits"" NUMERIC(18,4) NOT NULL DEFAULT 0;
                ALTER TABLE hospitality.bar_shifts ADD COLUMN IF NOT EXISTS ""OvernightVarianceCostTzs"" NUMERIC(18,2) NOT NULL DEFAULT 0;
                ALTER TABLE hospitality.bar_restock_transfers ADD COLUMN IF NOT EXISTS ""ReceiverPinConfirmed"" TEXT;
                ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS ""InvoiceAttachmentName"" VARCHAR(200);
                ALTER TABLE hospitality.bar_grn_receipts ADD COLUMN IF NOT EXISTS ""InvoiceAttachmentDataUrl"" TEXT;
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""ImageUrl"" VARCHAR(1024);
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""AllergenTags"" VARCHAR(240);
                ALTER TABLE hospitality.bar_products ADD COLUMN IF NOT EXISTS ""IsPopularQuickPick"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE hospitality.venue_zones ADD COLUMN IF NOT EXISTS ""ZoneMode"" VARCHAR(24) NOT NULL DEFAULT 'TableTracked';
                ALTER TABLE hospitality.venue_zones ADD COLUMN IF NOT EXISTS ""AllowGuestSelfOrder"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""FloorStatus"" VARCHAR(24) NOT NULL DEFAULT 'Free';
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""SeatedAtUtc"" TIMESTAMP;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""LastOrderAtUtc"" TIMESTAMP;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""WaiterCallRequested"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""BillRequested"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""ServiceRequestedAtUtc"" TIMESTAMP;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""QrToken"" VARCHAR(32) NOT NULL DEFAULT '';
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""LockedByUserId"" UUID;
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""LockedByName"" VARCHAR(120);
                ALTER TABLE hospitality.venue_tables ADD COLUMN IF NOT EXISTS ""LockedUntilUtc"" TIMESTAMP;
                ALTER TABLE hospitality.venue_zones ADD COLUMN IF NOT EXISTS ""DefaultBarStationId"" UUID;
                UPDATE hospitality.venue_tables SET ""QrToken"" = UPPER(SUBSTR(MD5(random()::text || clock_timestamp()::text || ""Id""::text), 1, 12)) WHERE ""QrToken"" IS NULL OR ""QrToken"" = '';
                ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS ""BarGuestProfileId"" UUID;
                ALTER TABLE hospitality.bar_orders ADD COLUMN IF NOT EXISTS ""AppliedVoucherCode"" VARCHAR(40);
                ALTER TABLE assets.asset_items ADD COLUMN IF NOT EXISTS ""CurrentDueReturnAtUtc"" TIMESTAMP;
                ALTER TABLE assets.asset_items ADD COLUMN IF NOT EXISTS ""IsLongTermCustody"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE assets.asset_checkout_logs ADD COLUMN IF NOT EXISTS ""ExpectedReturnAtUtc"" TIMESTAMP;
                ALTER TABLE assets.asset_checkout_logs ADD COLUMN IF NOT EXISTS ""IsLongTermCustody"" BOOLEAN NOT NULL DEFAULT FALSE;
                ALTER TABLE assets.asset_checkout_logs ADD COLUMN IF NOT EXISTS ""DurationLabel"" VARCHAR(64);
                ALTER TABLE iam.users ADD COLUMN IF NOT EXISTS ""AssignedCategory"" VARCHAR(64);
                ALTER TABLE org.business_units ADD COLUMN IF NOT EXISTS ""Category"" VARCHAR(64) NOT NULL DEFAULT 'Corporate';
                ALTER TABLE org.business_units ADD COLUMN IF NOT EXISTS ""EnabledModulesCsv"" VARCHAR(512) NOT NULL DEFAULT 'FinanceAccounting,AssetManagement,InvoiceManagement,UsersAccess,AuditLogs,Settings';
                CREATE TABLE IF NOT EXISTS hospitality.pos_terminals (
                    ""Id"" UUID PRIMARY KEY,
                    ""BusinessUnitId"" UUID NOT NULL,
                    ""BarStationId"" UUID NULL,
                    ""TerminalCode"" VARCHAR(64) NOT NULL,
                    ""Name"" VARCHAR(128) NOT NULL,
                    ""DeviceToken"" VARCHAR(128) NOT NULL UNIQUE,
                    ""PairingCode"" VARCHAR(16) NULL,
                    ""PairingCodeExpiresAt"" TIMESTAMP NULL,
                    ""IsPaired"" BOOLEAN NOT NULL DEFAULT FALSE,
                    ""IsActive"" BOOLEAN NOT NULL DEFAULT TRUE,
                    ""RegisteredByUserId"" UUID NULL,
                    ""PairedAt"" TIMESTAMP NULL,
                    ""LastSeenAt"" TIMESTAMP NULL,
                    ""CreatedAt"" TIMESTAMP NOT NULL DEFAULT NOW()
                );
            ");

            // 3. Maintenance: Wipe all data when requested, retaining ONLY the SuperAdmin account
            var shouldWipe = args.Contains("--wipe-data") || app.Configuration.GetValue<bool>("Maintenance:WipeDataToSuperAdminOnly", false);
            if (shouldWipe)
            {
                if (app.Environment.IsProduction())
                {
                    throw new InvalidOperationException("Destructive startup maintenance is disabled in production.");
                }
                logger.LogWarning("MAINTENANCE: Wiping all system data, retaining ONLY SuperAdmin 'josephmutayoba662@gmail.com' and base tenant config.");
                await context.Database.ExecuteSqlRawAsync(@"
                    TRUNCATE TABLE
                        assets.asset_checkout_logs,
                        assets.asset_depreciation_ledgers,
                        assets.asset_maintenance_incidents,
                        assets.asset_requests,
                        assets.preventive_maintenance_schedules,
                        assets.asset_items,
                        assets.asset_categories,
                        finance.payments,
                        finance.invoice_line_items,
                        finance.invoices,
                        finance.clients,
                        finance.vendors,
                        hospitality.bar_breakage_records,
                        hospitality.bar_order_items,
                        hospitality.bar_order_payments,
                        hospitality.bar_orders,
                        hospitality.bar_station_tickets,
                        hospitality.station_stock_balances,
                        hospitality.bar_restock_transfers,
                        hospitality.bar_grn_receipts,
                        hospitality.bar_stock_movements,
                        hospitality.bar_shift_count_lines,
                        hospitality.bar_shifts,
                        hospitality.drink_recipe_ingredients,
                        hospitality.drink_recipes,
                        hospitality.bar_products,
                        hospitality.venue_tables,
                        hospitality.venue_zones,
                        hospitality.bar_stations,
                        audit.notifications,
                        audit.security_audit_logs,
                        audit.user_device_tokens,
                        iam.refresh_tokens,
                        iam.user_business_unit_roles
                    CASCADE;

                    DELETE FROM org.employee_profiles
                    WHERE ""UserId"" IS NULL OR ""UserId"" NOT IN (
                        SELECT ""Id"" FROM iam.users WHERE lower(""Email"") = 'josephmutayoba662@gmail.com'
                    );

                    DELETE FROM iam.users
                    WHERE lower(""Email"") <> 'josephmutayoba662@gmail.com';
                ");
                logger.LogInformation("MAINTENANCE: Data wipe complete. All transactional data cleared, non-superadmin accounts removed.");
            }

            await context.SaveChangesAsync();
        }
        catch (Exception ex)
        {
            logger.LogWarning("Auto-heal and user provision note: {Msg}", ex.Message);
        }

        // Explicit, one-time owner provisioning. Never reset an existing user's credentials or role.
        if (app.Configuration.GetValue<bool>("OwnerBootstrap:Enabled"))
        {
            var email = (app.Configuration["OwnerBootstrap:Email"] ?? "").Trim().ToLowerInvariant();
            var password = app.Configuration["OwnerBootstrap:Password"] ?? "";
            var pin = app.Configuration["OwnerBootstrap:Pin"] ?? "";
            if (!System.Net.Mail.MailAddress.TryCreate(email, out var parsed) || parsed.Address != email ||
                password.Length < 14 || pin.Length != 4 || !pin.All(char.IsAsciiDigit))
                throw new InvalidOperationException("Valid owner email, a password of at least 14 characters and a four-digit PIN are required.");

            if (!await context.Users.AnyAsync())
            {
                var (passwordHash, passwordSalt) = passwordHasher.HashPassword(password);
                var (pinHash, pinSalt) = pinHasher.HashPin(pin);
                context.Users.Add(new Magique.Domain.Entities.EmployeeUser
                {
                    EmployeeCode = "OWNER-001",
                    FullName = "Magique Owner",
                    Initials = "MO",
                    Email = email,
                    Department = "Executive Governance",
                    Role = Magique.Domain.Enums.UserRole.ExecutiveOwner,
                    AccountStatus = Magique.Domain.Enums.AccountStatus.Active,
                    Scope = Magique.Domain.Enums.UserScope.Global,
                    BusinessUnitName = "Magique Group Holding",
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    MustChangePassword = true,
                    PinResetDue = true
                });
                await context.SaveChangesAsync();
            }
            else if (!await context.Users.AnyAsync(u => u.Email == email && u.Role == Magique.Domain.Enums.UserRole.ExecutiveOwner))
            {
                throw new InvalidOperationException("Owner bootstrap requires an empty user database.");
            }
        }

        if (app.Environment.IsProduction())
        {
            using (Magique.Application.Common.Sync.SyncSuppressionContext.Enter("bootstrap"))
            {
                if (!await context.BusinessUnits.AnyAsync(b => b.Code == "MN-HQ" || b.Name.ToLower() == "magical network"))
                    context.BusinessUnits.Add(new Magique.Domain.Entities.BusinessUnit {
                        Id = Guid.Parse("b795b920-1297-4c94-8bf0-c43ecab89829"), Code = "MN-HQ",
                        Name = "Magical Network", BusinessType = "Holding", OfficeLocation = "Tanzania" });
                foreach (var b in await context.BusinessUnits.Where(b => b.IsActive).ToListAsync())
                {
                    if ((b.Id.ToString(), b.Code, b.Name) is
                        ("11111111-1111-1111-1111-111111111111","MQ-MEDIA","Magique Media & Film Studios Ltd") or
                        ("22222222-2222-2222-2222-222222222222","MQ-LOUNGE","Magique Luxury Lounge Ltd") or
                        ("33333333-3333-3333-3333-333333333333","MQ-EVENTS","Magique Events & Sound Ltd"))
                    {
                        if (b.UpdatedAt > b.CreatedAt.AddSeconds(1)) continue;
                        b.IsActive = false;
                        b.DeletedAt = b.UpdatedAt = DateTime.UtcNow;
                    }
                }
                await context.SaveChangesAsync();
            }
        }
        var enableSeed = app.Configuration.GetValue<bool>("Seed:EnableInitialSeed", false);

        if (enableSeed && !app.Environment.IsProduction())
        {
            var initialPassword = app.Configuration["Seed:InitialPassword"];
            var initialPin = app.Configuration["Seed:InitialPin"];
            await DatabaseSeeder.SeedInitialUsersAsync(context, passwordHasher, pinHasher, initialPassword, initialPin);
            if (app.Environment.IsStaging())
            {
                await StagingSampleSeeder.SeedAsync(context, passwordHasher);
                logger.LogInformation("Staging sample tools, clients, invoices & bar activity verified/seeded.");
            }
            logger.LogInformation("Database verified and master data seeded successfully.");
        }
        else
        {
            logger.LogInformation("Database verified. Demo seeding disabled (Seed:EnableInitialSeed=false).");
        }
    }
    catch (Exception ex)
    {
        logger.LogError(ex, "Database initialization failed: {Message}", ex.Message);
        if (!app.Environment.IsDevelopment())
        {
            throw;
        }
    }
}

// 8. HTTP Security Pipeline
app.UseForwardedHeaders();
app.UseMiddleware<GlobalExceptionMiddleware>();

// Security Response Headers
app.Use(async (context, next) =>
{
    context.Response.Headers["X-Content-Type-Options"] = "nosniff";
    context.Response.Headers["X-Frame-Options"] = "DENY";
    context.Response.Headers["Referrer-Policy"] = "strict-origin-when-cross-origin";
    await next();
});

if (app.Environment.IsDevelopment() || app.Environment.IsStaging())
{
    app.UseSwagger();
    app.UseSwaggerUI(c =>
    {
        c.SwaggerEndpoint("/swagger/v1/swagger.json", "Magique Business OS API v1");
        c.RoutePrefix = string.Empty;
    });
}
else
{
    app.UseHsts();
}

app.UseCors("AllowFlutterClients");
// Large venue snapshots must fit slow POS connections. Do not compress login/token responses.
app.UseWhen(context => context.Request.Path.StartsWithSegments("/api/v1/bar"),
    branch => branch.UseResponseCompression());

app.UseRateLimiter();

// Until private, tenant-authorized file delivery is configured, reject file uploads
// and prevent direct access to the local public uploads directory.
if (!app.Environment.IsDevelopment() || app.Configuration.GetValue<bool>("Storage:DisableUploads"))
{
    app.Use(async (context, next) =>
    {
        if (context.Request.Path.StartsWithSegments("/uploads") || (app.Configuration.GetValue<bool>("Storage:DisableUploads") && context.Request.HasFormContentType))
        {
            context.Response.StatusCode = StatusCodes.Status503ServiceUnavailable;
            await context.Response.WriteAsJsonAsync(new { message = "File storage is temporarily unavailable." });
            return;
        }
        await next();
    });
}

app.UseStaticFiles(new StaticFileOptions
{
    OnPrepareResponse = ctx =>
    {
        ctx.Context.Response.Headers["X-Content-Type-Options"] = "nosniff";
        ctx.Context.Response.Headers["Content-Security-Policy"] = "default-src 'none'; sandbox";
    }
});

app.UseAuthentication();

// 9. Zero-Trust Security Stamp Real-Time Revocation Middleware
app.UseMiddleware<SecurityStampValidationMiddleware>();

app.UseAuthorization();
app.UseMiddleware<ApiAuditMiddleware>();

app.MapGet("/health", () => Results.Ok(new
{
    status = "healthy",
    service = "Magique Business OS API",
    version = "2.0.0",
    build = "20261128.1",
    edition = "Enterprise",
    environment = app.Environment.EnvironmentName,
    timestampUtc = DateTime.UtcNow
}));

app.MapGet("/version", () => Results.Ok(new
{
    product = "Magique Business Operating System (MBOS)",
    version = "2.0.0",
    build = "20261128.1",
    edition = "Enterprise",
    releaseTag = "v2.0.0-ENTERPRISE",
    releaseDate = "2026-11-28",
    environment = app.Environment.EnvironmentName,
    framework = ".NET 10.0",
    timestampUtc = DateTime.UtcNow
}));

app.MapControllers();

app.Run();
