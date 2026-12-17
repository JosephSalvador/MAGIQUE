using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Models;
using Magique.Application.Features.Assets.Queries;
using Magique.Application.Features.Audit.Queries;
using Magique.Application.Features.ClientPortal;
using Magique.Application.Features.Clients;
using Magique.Application.Features.Invoices.Queries;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Xunit;

namespace Magique.Application.Tests;

public class ServerPaginationTests
{
    private static MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task PagedResult_Clamps_Out_Of_Range_Page_And_PageSize()
    {
        using var context = CreateInMemoryDbContext();
        for (var i = 1; i <= 5; i++)
        {
            context.ClientProfiles.Add(new ClientProfile
            {
                Id = Guid.NewGuid(),
                Name = $"Client {i:D2}",
                BillingAddress = "Dar es Salaam"
            });
        }
        await context.SaveChangesAsync();

        var overflowPage = await context.ClientProfiles
            .OrderBy(c => c.Name)
            .ToPagedResultAsync(page: 99, pageSize: 2, c => c.Name);

        Assert.Equal(5, overflowPage.TotalCount);
        Assert.Equal(3, overflowPage.TotalPages);
        Assert.Equal(3, overflowPage.Page);
        Assert.Single(overflowPage.Items);
        Assert.Equal("Client 05", overflowPage.Items[0]);

        var clampedSize = await context.ClientProfiles
            .OrderBy(c => c.Name)
            .ToPagedResultAsync(page: 0, pageSize: 500, c => c.Name);

        Assert.Equal(1, clampedSize.Page);
        Assert.Equal(100, clampedSize.PageSize);
        Assert.Equal(5, clampedSize.Items.Count);
    }

    [Fact]
    public async Task GetPagedAssetsQuery_Supports_Search_Sort_And_Pagination()
    {
        using var context = CreateInMemoryDbContext();
        var unitId = Guid.NewGuid();
        var assets = new[]
        {
            new AssetItem { Id = Guid.NewGuid(), Code = "AST-001", ShortTag = "A1", Name = "Shure Wireless Mic", Category = "Audio", BusinessUnitId = unitId, BusinessUnitName = "Events", OfficeLocation = "HQ", SerialNumber = "SN-1", ValueTzs = 1_500_000m, Status = AssetStatus.Available },
            new AssetItem { Id = Guid.NewGuid(), Code = "AST-002", ShortTag = "A2", Name = "QSC Line Array", Category = "Audio", BusinessUnitId = unitId, BusinessUnitName = "Events", OfficeLocation = "HQ", SerialNumber = "SN-2", ValueTzs = 8_500_000m, Status = AssetStatus.InUse },
            new AssetItem { Id = Guid.NewGuid(), Code = "AST-003", ShortTag = "A3", Name = "Allen & Heath Mixer", Category = "Audio", BusinessUnitId = unitId, BusinessUnitName = "Events", OfficeLocation = "Warehouse", SerialNumber = "SN-3", ValueTzs = 4_200_000m, Status = AssetStatus.Available },
            new AssetItem { Id = Guid.NewGuid(), Code = "AST-004", ShortTag = "A4", Name = "LED Wall Panel", Category = "Visual", BusinessUnitId = unitId, BusinessUnitName = "Events", OfficeLocation = "HQ", SerialNumber = "SN-4", ValueTzs = 3_000_000m, Status = AssetStatus.Available },
        };
        await context.Assets.AddRangeAsync(assets);
        await context.SaveChangesAsync();

        var handler = new GetPagedAssetsQueryHandler(context);
        var page1 = await handler.Handle(
            new GetPagedAssetsQuery(Page: 1, PageSize: 2, Category: "Audio", SortBy: "valuetzs", SortDir: "desc"),
            CancellationToken.None);

        Assert.Equal(3, page1.TotalCount);
        Assert.Equal(2, page1.TotalPages);
        Assert.Equal(2, page1.Items.Count);
        Assert.Equal("AST-002", page1.Items[0].Code);
        Assert.Equal("AST-003", page1.Items[1].Code);

        var searched = await handler.Handle(
            new GetPagedAssetsQuery(Page: 1, PageSize: 10, Search: "shure"),
            CancellationToken.None);

        Assert.Single(searched.Items);
        Assert.Equal("AST-001", searched.Items[0].Code);
    }

    [Fact]
    public async Task GetPagedInvoicesQuery_And_ClientsQuery_Filter_And_Paginate()
    {
        using var context = CreateInMemoryDbContext();
        var unitId = Guid.NewGuid();
        var actor = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-010",
            FullName = "Accountant",
            Email = "acc@magique.co.tz",
            Role = UserRole.AccountantBilling,
            Scope = UserScope.Global,
            AccountStatus = AccountStatus.Active
        };
        var client1 = new ClientProfile { Id = Guid.NewGuid(), Name = "Serena Hotel", TinNumber = "100-200-300", BillingAddress = "Dar" };
        var client2 = new ClientProfile { Id = Guid.NewGuid(), Name = "Hyatt Kilimanjaro", TinNumber = "400-500-600", BillingAddress = "Dar" };

        await context.Users.AddAsync(actor);
        await context.ClientProfiles.AddRangeAsync(client1, client2);
        await context.Invoices.AddRangeAsync(
            new Invoice { Id = Guid.NewGuid(), InvoiceNumber = "INV-101", BusinessUnitId = unitId, ClientProfileId = client1.Id, DocumentType = DocumentType.TaxInvoice, Status = InvoiceStatus.Sent, PersistedGrandTotal = 2_000_000m, DueDate = DateTime.UtcNow.AddDays(10) },
            new Invoice { Id = Guid.NewGuid(), InvoiceNumber = "INV-102", BusinessUnitId = unitId, ClientProfileId = client2.Id, DocumentType = DocumentType.TaxInvoice, Status = InvoiceStatus.Paid, PersistedGrandTotal = 5_000_000m, DueDate = DateTime.UtcNow.AddDays(5) },
            new Invoice { Id = Guid.NewGuid(), InvoiceNumber = "QT-103", BusinessUnitId = unitId, ClientProfileId = client1.Id, DocumentType = DocumentType.Quotation, Status = InvoiceStatus.Sent, PersistedGrandTotal = 1_000_000m, DueDate = DateTime.UtcNow.AddDays(15) }
        );
        await context.SaveChangesAsync();

        var invHandler = new GetPagedInvoicesQueryHandler(context);
        var invResult = await invHandler.Handle(
            new GetPagedInvoicesQuery(actor.Id, Page: 1, PageSize: 10, Search: "serena", Status: InvoiceStatus.Sent),
            CancellationToken.None);

        Assert.Equal(2, invResult.TotalCount);
        Assert.All(invResult.Items, item => Assert.Equal("Serena Hotel", item.ClientDisplayName));

        var clientHandler = new GetPagedClientsQueryHandler(context);
        var clientResult = await clientHandler.Handle(
            new GetPagedClientsQuery(Page: 1, PageSize: 1, Search: "100-200", SortBy: "name", SortDir: "asc"),
            CancellationToken.None);

        Assert.Equal(1, clientResult.TotalCount);
        Assert.Equal("Serena Hotel", clientResult.Items[0].Name);
    }

    [Fact]
    public async Task GetPagedAudit_And_ClientPortal_Respect_Filters_And_Isolation()
    {
        using var context = CreateInMemoryDbContext();
        var userA = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "CL-A", FullName = "Client A", Email = "a@co.tz", UserType = UserType.ClientPortal, AccountStatus = AccountStatus.Active };
        var userB = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "CL-B", FullName = "Client B", Email = "b@co.tz", UserType = UserType.ClientPortal, AccountStatus = AccountStatus.Active };
        var clientA = new ClientProfile { Id = Guid.NewGuid(), Name = "Alpha Events", BillingAddress = "Dar", PortalUserId = userA.Id };
        var clientB = new ClientProfile { Id = Guid.NewGuid(), Name = "Beta Events", BillingAddress = "Arusha", PortalUserId = userB.Id };

        await context.Users.AddRangeAsync(userA, userB);
        await context.ClientProfiles.AddRangeAsync(clientA, clientB);
        await context.Invoices.AddRangeAsync(
            new Invoice { Id = Guid.NewGuid(), InvoiceNumber = "INV-A1", BusinessUnitId = Guid.NewGuid(), ClientProfileId = clientA.Id, DocumentType = DocumentType.TaxInvoice, Status = InvoiceStatus.Sent, DueDate = DateTime.UtcNow.AddDays(7) },
            new Invoice { Id = Guid.NewGuid(), InvoiceNumber = "DRF-A2", BusinessUnitId = Guid.NewGuid(), ClientProfileId = clientA.Id, DocumentType = DocumentType.TaxInvoice, Status = InvoiceStatus.Draft, DueDate = DateTime.UtcNow.AddDays(7) },
            new Invoice { Id = Guid.NewGuid(), InvoiceNumber = "INV-B1", BusinessUnitId = Guid.NewGuid(), ClientProfileId = clientB.Id, DocumentType = DocumentType.TaxInvoice, Status = InvoiceStatus.Sent, DueDate = DateTime.UtcNow.AddDays(7) }
        );
        await context.SecurityAuditLogs.AddRangeAsync(
            new SecurityAuditLog { Id = Guid.NewGuid(), Action = "LOGIN_SUCCESS", Category = "AUTH", Resource = "Auth", ActorName = "Juma", IsSuccess = true, Timestamp = DateTime.UtcNow },
            new SecurityAuditLog { Id = Guid.NewGuid(), Action = "INVOICE_CREATED", Category = "BILLING", Resource = "Invoice", ActorName = "Neema", IsSuccess = true, Timestamp = DateTime.UtcNow.AddMinutes(-5) }
        );
        await context.SaveChangesAsync();

        var portalHandler = new GetPagedClientPortalInvoicesQueryHandler(context);
        var portalPage = await portalHandler.Handle(
            new GetPagedClientPortalInvoicesQuery(userA.Id, Page: 1, PageSize: 10),
            CancellationToken.None);

        Assert.Equal(1, portalPage.TotalCount);
        Assert.Equal("INV-A1", portalPage.Items[0].InvoiceNumber);

        var auditHandler = new GetPagedSecurityAuditLogsQueryHandler(context);
        var auditPage = await auditHandler.Handle(
            new GetPagedSecurityAuditLogsQuery(Page: 1, PageSize: 10, Category: "BILLING", Search: "neema"),
            CancellationToken.None);

        Assert.Equal(1, auditPage.TotalCount);
        Assert.Equal("INVOICE_CREATED", auditPage.Items[0].Action);
    }
}
