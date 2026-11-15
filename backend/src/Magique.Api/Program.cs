using Magique.Api.Middleware;
using Magique.Application;
using Magique.Application.Common.Interfaces;
using Magique.Infrastructure;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.OpenApi.Models;

AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

var builder = WebApplication.CreateBuilder(args);

// 1. Register Clean Architecture Application & Infrastructure Layers (includes PBAC and SecurityStamp revocation)
builder.Services.AddApplication();
builder.Services.AddInfrastructure(builder.Configuration);

// 2. Add API Controllers
builder.Services.AddControllers();

// 3. Configure CORS (Allows Flutter Web on Chrome and Desktop/Mobile clients)
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowFlutterClients", policy =>
    {
        policy.SetIsOriginAllowed(origin => new Uri(origin).Host == "localhost")
              .AllowAnyHeader()
              .AllowAnyMethod()
              .AllowCredentials();
    });
});

// 4. Configure Sliding-Window IP Rate Limiter for Authentication Endpoints (Brute-Force & DoS Defense)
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

    options.AddPolicy("AuthRateLimit", httpContext =>
    {
        var clientIp = httpContext.Request.Headers["X-Forwarded-For"].FirstOrDefault()
            ?? httpContext.Connection.RemoteIpAddress?.ToString()
            ?? "client_loopback";

        return System.Threading.RateLimiting.RateLimitPartition.GetSlidingWindowLimiter(
            clientIp,
            _ => new System.Threading.RateLimiting.SlidingWindowRateLimiterOptions
            {
                PermitLimit = 5,
                Window = TimeSpan.FromMinutes(1),
                SegmentsPerWindow = 6,
                QueueLimit = 0
            });
    });
});

// 4. Configure Swagger / OpenAPI with JWT Bearer Authorization support
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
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

// 5. Database Auto-Migration & Seed Data Execution
using (var scope = app.Services.CreateScope())
{
    var services = scope.ServiceProvider;
    var logger = services.GetRequiredService<ILogger<Program>>();
    try
    {
        var context = services.GetRequiredService<MagiqueDbContext>();
        var passwordHasher = services.GetRequiredService<IPasswordHasher>();
        var pinHasher = services.GetRequiredService<IPinHasher>();

        // Ensure database is created and apply migrations
        await context.Database.MigrateAsync();

        // Seed default personas and multi-business entities
        await DatabaseSeeder.SeedInitialUsersAsync(context, passwordHasher, pinHasher);
        logger.LogInformation("Database verified and initial employee personas seeded successfully.");
    }
    catch (Exception ex)
    {
        logger.LogWarning("Database initialization skipped or deferred: {Message}", ex.Message);
    }
}

// 6. HTTP Pipeline
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI(c =>
    {
        c.SwaggerEndpoint("/swagger/v1/swagger.json", "Magique Business OS API v1");
        c.RoutePrefix = string.Empty; // Set Swagger UI at root (http://localhost:5000/)
    });
}

app.UseCors("AllowFlutterClients");

app.UseRateLimiter();

app.UseStaticFiles();

app.UseAuthentication();

// 7. Zero-Trust Security Stamp Real-Time Revocation Middleware
app.UseMiddleware<SecurityStampValidationMiddleware>();

app.UseAuthorization();

app.MapControllers();

app.Run();
