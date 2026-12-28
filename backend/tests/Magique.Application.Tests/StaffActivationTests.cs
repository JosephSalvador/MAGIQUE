using Microsoft.EntityFrameworkCore;
using Magique.Application.Features.Auth.Commands;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class StaffActivationTests
{
    private MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;

        return new MagiqueDbContext(options);
    }

    [Fact]
    public void Unactivated_Staff_Must_Have_Zero_Authorized_Modules_And_Zero_Permissions()
    {
        // Arrange
        var role = UserRole.FrontBarBartender;
        var unactivatedStatus = AccountStatus.PendingActivation;

        // Act
        var modules = RolePermissionMatrix.GetAuthorizedModules(role, unactivatedStatus);
        var permissions = RolePermissionMatrix.GetPermissions(role, unactivatedStatus);
        bool hasAccess = RolePermissionMatrix.HasAccessToModule(role, unactivatedStatus, AppModule.BarInventory);
        bool hasPerm = RolePermissionMatrix.HasPermission(role, unactivatedStatus, Permissions.BarDispense);

        // Assert
        Assert.Empty(modules);
        Assert.Empty(permissions);
        Assert.False(hasAccess, "Unactivated staff must have zero module access");
        Assert.False(hasPerm, "Unactivated staff must have zero permissions");
    }

    [Fact]
    public void Rejected_Or_Deactivated_Staff_Must_Have_Zero_Authorized_Modules()
    {
        // Act & Assert
        Assert.Empty(RolePermissionMatrix.GetAuthorizedModules(UserRole.ManagingDirector, AccountStatus.Rejected));
        Assert.Empty(RolePermissionMatrix.GetAuthorizedModules(UserRole.AccountantBilling, AccountStatus.Deactivated));
        Assert.Empty(RolePermissionMatrix.GetAuthorizedModules(UserRole.SystemAdministrator, AccountStatus.Locked));
    }

    [Fact]
    public void Active_Staff_Receives_Authorized_Modules_And_Granular_Permissions()
    {
        // Arrange & Act
        var waiterModules = RolePermissionMatrix.GetAuthorizedModules(UserRole.WaiterFloorStaff, AccountStatus.Active);
        var waiterPerms = RolePermissionMatrix.GetPermissions(UserRole.WaiterFloorStaff, AccountStatus.Active);
        var managerPerms = RolePermissionMatrix.GetPermissions(UserRole.BarOperationsManager, AccountStatus.Active);
        var accountantPerms = RolePermissionMatrix.GetPermissions(UserRole.AccountantBilling, AccountStatus.Active);

        // Assert
        Assert.Contains(AppModule.BarInventory, waiterModules);
        Assert.Contains(Permissions.BarOrderCreate, waiterPerms);
        Assert.Contains(Permissions.BarDispense, managerPerms);
        Assert.Contains(Permissions.InvoicesCreate, accountantPerms);
        Assert.DoesNotContain(Permissions.InvoicesCreate, waiterPerms);
    }

    [Fact]
    public async Task ActivateStaffCommand_Should_Activate_And_Write_Audit_Log()
    {
        // Arrange
        using var context = CreateInMemoryDbContext();
        var auditService = new SecurityAuditService(
            context,
            new Microsoft.AspNetCore.Http.HttpContextAccessor(),
            new Microsoft.Extensions.Logging.Abstractions.NullLogger<SecurityAuditService>()
        );

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-LOUNGE", Name = "Magique Lounge Ltd", BusinessType = "Hospitality", OfficeLocation = "Oysterbay" };
        await context.BusinessUnits.AddAsync(bu);

        var admin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Amara Mushi",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active
        };

        var applicant = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "REG-2026-001",
            FullName = "New Bartender",
            Email = "bartender@magicalnetwork.co.tz",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.PendingActivation
        };

        await context.Users.AddRangeAsync(admin, applicant);
        await context.SaveChangesAsync();

        var handler = new ActivateStaffCommandHandler(context, auditService);
        var command = new ActivateStaffCommand(
            applicant.Id,
            admin.Id,
            "EMP-025",
            UserRole.FrontBarBartender,
            "Hospitality",
            bu.Id,
            UserScope.BusinessUnit
        );

        // Act
        var result = await handler.Handle(command, CancellationToken.None);

        // Assert
        Assert.Equal(AccountStatus.Active, result.AccountStatus);
        Assert.Equal("EMP-025", result.EmployeeCode);
        Assert.Equal(UserRole.FrontBarBartender, result.Role);
        Assert.NotEmpty(result.AuthorizedModules);

        var log = await context.SecurityAuditLogs.FirstOrDefaultAsync(l => l.Action == "STAFF_ACTIVATED");
        Assert.NotNull(log);
        Assert.True(log.IsSuccess);
        Assert.Equal(admin.FullName, log.ActorName);
        Assert.Equal(applicant.Id.ToString(), log.ResourceId);
    }
}
