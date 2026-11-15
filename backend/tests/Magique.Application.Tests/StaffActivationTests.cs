using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Xunit;

namespace Magique.Application.Tests;

public class StaffActivationTests
{
    [Fact]
    public void Unactivated_Staff_Must_Have_Zero_Authorized_Modules()
    {
        // Arrange
        var role = UserRole.FrontBarBartender;
        var unactivatedStatus = AccountStatus.PendingActivation;

        // Act
        var modules = RolePermissionMatrix.GetAuthorizedModules(role, unactivatedStatus);
        bool hasAccess = RolePermissionMatrix.HasAccessToModule(role, unactivatedStatus, AppModule.BarInventory);

        // Assert
        Assert.Empty(modules);
        Assert.False(hasAccess, "Unactivated staff must have zero module access");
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
    public void Active_Staff_Receives_Authorized_Modules()
    {
        // Arrange & Act
        var bartenderModules = RolePermissionMatrix.GetAuthorizedModules(UserRole.FrontBarBartender, AccountStatus.Active);
        var accountantModules = RolePermissionMatrix.GetAuthorizedModules(UserRole.AccountantBilling, AccountStatus.Active);

        // Assert
        Assert.Contains(AppModule.BarInventory, bartenderModules);
        Assert.Contains(AppModule.InvoiceManagement, accountantModules);
        Assert.DoesNotContain(AppModule.InvoiceManagement, bartenderModules);
    }

    [Fact]
    public void Activate_Method_Should_Set_Status_Active_And_Assign_Details()
    {
        // Arrange
        var user = new EmployeeUser
        {
            EmployeeCode = "REG-2026-001",
            FullName = "New Bartender",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.PendingActivation
        };
        var adminId = Guid.NewGuid();

        // Act
        user.Activate(adminId, "EMP-025", UserRole.FrontBarBartender, "Hospitality");

        // Assert
        Assert.Equal(AccountStatus.Active, user.AccountStatus);
        Assert.Equal("EMP-025", user.EmployeeCode);
        Assert.Equal(UserRole.FrontBarBartender, user.Role);
        Assert.Equal("Hospitality", user.Department);
        Assert.Equal(adminId, user.ActivatedByUserId);
        Assert.NotNull(user.ActivatedAt);
    }
}
