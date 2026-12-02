using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.ClientPortal;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Magique.Infrastructure.Security.Authorization;
using Xunit;

namespace Magique.Application.Tests;

public class ClientPortalIsolationTests
{
    private static MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAuditService(MagiqueDbContext context)
    {
        return new SecurityAuditService(
            context,
            new HttpContextAccessor(),
            NullLogger<SecurityAuditService>.Instance
        );
    }

    [Fact]
    public async Task EnableClientPortalAccess_Links_ClientProfile_With_ClientPortal_UserType()
    {
        using var context = CreateInMemoryDbContext();
        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Finance Admin",
            Email = "finance@magique.co.tz",
            Role = UserRole.AccountantBilling,
            AccountStatus = AccountStatus.Active
        };
        var client = new ClientProfile
        {
            Id = Guid.NewGuid(),
            ClientCode = "CLT-2001",
            Name = "Vodacom Tanzania PLC",
            BillingAddress = "Mlimani City Tower",
            Email = "ap@vodacom.co.tz"
        };
        await context.Users.AddAsync(admin);
        await context.ClientProfiles.AddAsync(client);
        await context.SaveChangesAsync();

        var handler = new EnableClientPortalAccessCommandHandler(
            context,
            new Pbkdf2PasswordHasher(),
            CreateAuditService(context)
        );

        var result = await handler.Handle(
            new EnableClientPortalAccessCommand(
                client.Id,
                "portal@vodacom.co.tz",
                "Vodacom Billing Team",
                "VodaPortal#2026!",
                admin.Id
            ),
            CancellationToken.None
        );

        var updatedClient = await context.ClientProfiles.FirstAsync(c => c.Id == client.Id);
        var portalUser = await context.Users.FirstAsync(u => u.Id == result.PortalUserId);

        Assert.Equal(portalUser.Id, updatedClient.PortalUserId);
        Assert.Equal(UserType.ClientPortal, portalUser.UserType);
        Assert.Equal(AccountStatus.Active, portalUser.AccountStatus);
    }

    [Fact]
    public async Task ClientPortal_Invoices_Query_Strictly_Isolates_Tenant_And_Excludes_Drafts()
    {
        using var context = CreateInMemoryDbContext();

        var userA = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "CLT-A",
            FullName = "Client A",
            Email = "a@clienta.com",
            UserType = UserType.ClientPortal,
            AccountStatus = AccountStatus.Active
        };
        var userB = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "CLT-B",
            FullName = "Client B",
            Email = "b@clientb.com",
            UserType = UserType.ClientPortal,
            AccountStatus = AccountStatus.Active
        };

        var clientA = new ClientProfile
        {
            Id = Guid.NewGuid(),
            Name = "Client A Ltd",
            BillingAddress = "Dar es Salaam",
            PortalUserId = userA.Id
        };
        var clientB = new ClientProfile
        {
            Id = Guid.NewGuid(),
            Name = "Client B Ltd",
            BillingAddress = "Arusha",
            PortalUserId = userB.Id
        };

        var invAVisible = new Invoice
        {
            Id = Guid.NewGuid(),
            InvoiceNumber = "INV-A-001",
            BusinessUnitId = Guid.NewGuid(),
            ClientProfileId = clientA.Id,
            DocumentType = DocumentType.TaxInvoice,
            Status = InvoiceStatus.Sent,
            DueDate = DateTime.UtcNow.AddDays(14)
        };
        var invADraft = new Invoice
        {
            Id = Guid.NewGuid(),
            InvoiceNumber = "DRF-A-002",
            BusinessUnitId = Guid.NewGuid(),
            ClientProfileId = clientA.Id,
            DocumentType = DocumentType.TaxInvoice,
            Status = InvoiceStatus.Draft,
            DueDate = DateTime.UtcNow.AddDays(14)
        };
        var invB = new Invoice
        {
            Id = Guid.NewGuid(),
            InvoiceNumber = "INV-B-001",
            BusinessUnitId = Guid.NewGuid(),
            ClientProfileId = clientB.Id,
            DocumentType = DocumentType.TaxInvoice,
            Status = InvoiceStatus.Sent,
            DueDate = DateTime.UtcNow.AddDays(14)
        };

        await context.Users.AddRangeAsync(userA, userB);
        await context.ClientProfiles.AddRangeAsync(clientA, clientB);
        await context.Invoices.AddRangeAsync(invAVisible, invADraft, invB);
        await context.SaveChangesAsync();

        var listHandler = new GetClientPortalInvoicesQueryHandler(context);
        var clientAInvoices = await listHandler.Handle(new GetClientPortalInvoicesQuery(userA.Id), CancellationToken.None);

        Assert.Single(clientAInvoices);
        Assert.Equal("INV-A-001", clientAInvoices[0].InvoiceNumber);

        var detailHandler = new GetClientPortalInvoiceByIdQueryHandler(context);
        await Assert.ThrowsAsync<KeyNotFoundException>(() =>
            detailHandler.Handle(new GetClientPortalInvoiceByIdQuery(userA.Id, invB.Id), CancellationToken.None));
        await Assert.ThrowsAsync<KeyNotFoundException>(() =>
            detailHandler.Handle(new GetClientPortalInvoiceByIdQuery(userA.Id, invADraft.Id), CancellationToken.None));
    }

    [Fact]
    public async Task ClientPortal_User_JWT_Cannot_Satisfy_Internal_Permissions()
    {
        var config = new ConfigurationBuilder().AddInMemoryCollection().Build();
        var jwtGen = new JwtTokenGenerator(config);

        var clientUser = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "CLT-999",
            FullName = "External Client",
            Email = "client@external.co.tz",
            UserType = UserType.ClientPortal,
            Role = UserRole.ManagingDirector, // Even if misconfigured, UserType.ClientPortal must win!
            AccountStatus = AccountStatus.Active
        };

        var tokenStr = jwtGen.GenerateToken(clientUser, Array.Empty<AppModule>());
        var jwt = new JwtSecurityTokenHandler().ReadJwtToken(tokenStr);
        var principal = new ClaimsPrincipal(new ClaimsIdentity(jwt.Claims, "TestAuth"));

        var handler = new PermissionAuthorizationHandler();

        var internalReq = new PermissionRequirement(Permissions.InvoicesRead);
        var internalCtx = new AuthorizationHandlerContext(new[] { internalReq }, principal, null);
        await handler.HandleAsync(internalCtx);
        Assert.False(internalCtx.HasSucceeded, "ClientPortal user must never pass internal InvoicesRead permission");

        var portalReq = new PermissionRequirement(Permissions.ClientPortalRead);
        var portalCtx = new AuthorizationHandlerContext(new[] { portalReq }, principal, null);
        await handler.HandleAsync(portalCtx);
        Assert.True(portalCtx.HasSucceeded, "ClientPortal user must pass scoped ClientPortalRead permission");
    }

    [Fact]
    public async Task TerminalPinLogin_Rejects_ClientPortal_Users()
    {
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("4829");

        var clientUser = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "CLT-101",
            FullName = "Client User",
            Email = "client101@partner.co.tz",
            UserType = UserType.ClientPortal,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };
        await context.Users.AddAsync(clientUser);
        await context.SaveChangesAsync();

        var config = new ConfigurationBuilder().AddInMemoryCollection().Build();
        var handler = new TerminalPinLoginCommandHandler(
            context,
            pinHasher,
            new JwtTokenGenerator(config),
            CreateAuditService(context)
        );

        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.Handle(new TerminalPinLoginCommand("CLT-101", "4829", "POS-BAR-SHARED"), CancellationToken.None));
    }
}
