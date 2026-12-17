using Magique.Application.Features.Audit.Queries;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Tests;

public class UniversalAuditModuleTests
{
    private static MagiqueDbContext CreateAuditedDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .AddInterceptors(new AuditSaveChangesInterceptor())
            .Options;
        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task SaveChangesInterceptor_CapturesInsertUpdateDelete_And_RedactsSecrets()
    {
        using var db = CreateAuditedDbContext();

        var user = new EmployeeUser
        {
            EmployeeCode = "EMP-900",
            FullName = "Audit Target",
            Email = "target@magique.tz",
            PasswordHash = "super-secret-hash",
            PinHash = "secret-pin-hash",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.Active
        };

        db.Users.Add(user);
        await db.SaveChangesAsync();

        user.FullName = "Audit Target Updated";
        await db.SaveChangesAsync();

        db.Users.Remove(user);
        await db.SaveChangesAsync();

        var logs = await db.EntityChangeAuditLogs.OrderBy(l => l.Timestamp).ToListAsync();
        Assert.Equal(3, logs.Count);

        var insertLog = logs[0];
        Assert.Equal("Insert", insertLog.Operation);
        Assert.Equal("IAM", insertLog.Module);
        Assert.Contains("***REDACTED***", insertLog.NewValuesJson);
        Assert.DoesNotContain("super-secret-hash", insertLog.NewValuesJson);
        Assert.DoesNotContain("secret-pin-hash", insertLog.NewValuesJson);

        var updateLog = logs[1];
        Assert.Equal("Update", updateLog.Operation);
        Assert.Equal("FullName", updateLog.ChangedColumns);
        Assert.Contains("Audit Target", updateLog.OldValuesJson);
        Assert.Contains("Audit Target Updated", updateLog.NewValuesJson);

        var deleteLog = logs[2];
        Assert.Equal("Delete", deleteLog.Operation);

        // Query handler filters cleanly
        var paged = await new GetPagedEntityChangeAuditLogsQueryHandler(db)
            .Handle(new GetPagedEntityChangeAuditLogsQuery(1, 10, Module: "IAM", Operation: "Update", Search: "Updated"), CancellationToken.None);
        Assert.Equal(1, paged.TotalCount);
        Assert.Equal("FullName", paged.Items[0].ChangedColumns);
    }

    [Fact]
    public void RolePermissionMatrix_ScopesAuditLogsModule_ToAuthorizedRolesOnly()
    {
        Assert.True(RolePermissionMatrix.HasAccessToModule(UserRole.ManagingDirector, AccountStatus.Active, AppModule.AuditLogs));
        Assert.True(RolePermissionMatrix.HasAccessToModule(UserRole.SystemAdministrator, AccountStatus.Active, AppModule.AuditLogs));
        Assert.True(RolePermissionMatrix.HasAccessToModule(UserRole.InventoryAuditor, AccountStatus.Active, AppModule.AuditLogs));

        Assert.False(RolePermissionMatrix.HasAccessToModule(UserRole.EmployeeRequester, AccountStatus.Active, AppModule.AuditLogs));
        Assert.False(RolePermissionMatrix.HasAccessToModule(UserRole.WaiterFloorStaff, AccountStatus.Active, AppModule.AuditLogs));
    }
}
