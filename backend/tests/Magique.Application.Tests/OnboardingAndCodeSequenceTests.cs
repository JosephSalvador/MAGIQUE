using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Organization;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Services;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class OnboardingAndCodeSequenceTests
{
    private static MagiqueDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;
        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAuditService(MagiqueDbContext context) =>
        new(context, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    [Fact]
    public async Task EmployeeCodeGenerator_ReservesUpTo1000_AndGeneratesTypedPrefixes()
    {
        using var context = CreateInMemoryDbContext();
        var generator = new EmployeeCodeGenerator(context);

        Assert.Equal("EMP-1001", await generator.PreviewNextCodeAsync(UserType.Employee));

        var emp1 = await generator.GenerateNextCodeAsync(UserType.Employee);
        var emp2 = await generator.GenerateNextCodeAsync(UserType.Employee);
        var con1 = await generator.GenerateNextCodeAsync(UserType.Contractor);
        var ext1 = await generator.GenerateNextCodeAsync(UserType.ExternalAuditor);

        Assert.Equal("EMP-1001", emp1);
        Assert.Equal("EMP-1002", emp2);
        Assert.Equal("CON-1001", con1);
        Assert.Equal("EXT-1001", ext1);
        Assert.Equal("EMP-1003", await generator.PreviewNextCodeAsync(UserType.Employee));
    }

    [Fact]
    public async Task OnboardingOptions_CascadesDepartmentsByCompany_AndEnforcesRoleHierarchy()
    {
        using var context = CreateInMemoryDbContext();
        var buMedia = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-MEDIA",
            Name = "Magique Media",
            BusinessType = "Production & Creative",
            OfficeLocation = "Masaki"
        };
        var buLounge = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-LOUNGE",
            Name = "Magique Luxury Lounge",
            BusinessType = "Hospitality & Beverage",
            OfficeLocation = "Oysterbay"
        };
        await context.BusinessUnits.AddRangeAsync(buMedia, buLounge);

        await context.Departments.AddRangeAsync(
            new Department { BusinessUnitId = buMedia.Id, Code = "PROD", Name = "Production & Media" },
            new Department { BusinessUnitId = buLounge.Id, Code = "BAR", Name = "Bar Dispensing" }
        );

        var md = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-001",
            FullName = "Owner",
            Email = "owner@magique.co.tz",
            Role = UserRole.ManagingDirector,
            AccountStatus = AccountStatus.Active
        };
        var sysAdmin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-011",
            FullName = "SysAdmin",
            Email = "sysadmin@magique.co.tz",
            Role = UserRole.SystemAdministrator,
            AccountStatus = AccountStatus.Active
        };
        await context.Users.AddRangeAsync(md, sysAdmin);
        await context.SaveChangesAsync();

        var handler = new GetCompanyOnboardingOptionsQueryHandler(context, new EmployeeCodeGenerator(context));

        // 1. Lounge options for SysAdmin: only Lounge departments, includes Bar roles, excludes ManagingDirector & SystemAdministrator
        var loungeOpts = await handler.Handle(new GetCompanyOnboardingOptionsQuery(buLounge.Id, sysAdmin.Id), CancellationToken.None);
        Assert.Single(loungeOpts.Departments);
        Assert.Equal("Bar Dispensing", loungeOpts.Departments[0].Name);
        Assert.Contains(loungeOpts.AssignableRoles, r => r.RoleKey == nameof(UserRole.FrontBarBartender));
        Assert.DoesNotContain(loungeOpts.AssignableRoles, r => r.RoleKey == nameof(UserRole.ManagingDirector));
        Assert.DoesNotContain(loungeOpts.AssignableRoles, r => r.RoleKey == nameof(UserRole.SystemAdministrator));

        // 2. Media options for MD: only Media departments, excludes Bartender, includes ManagingDirector & SystemAdministrator
        var mediaOpts = await handler.Handle(new GetCompanyOnboardingOptionsQuery(buMedia.Id, md.Id), CancellationToken.None);
        Assert.Single(mediaOpts.Departments);
        Assert.Equal("Production & Media", mediaOpts.Departments[0].Name);
        Assert.DoesNotContain(mediaOpts.AssignableRoles, r => r.RoleKey == nameof(UserRole.FrontBarBartender));
        Assert.Contains(mediaOpts.AssignableRoles, r => r.RoleKey == nameof(UserRole.ManagingDirector));
    }

    [Fact]
    public async Task ActivateStaff_AutoMintsCode_CreatesEmployeeProfile_AndBlocksPrivilegeEscalation()
    {
        using var context = CreateInMemoryDbContext();
        var pinHasher = new Argon2PinHasher();
        var (pinHash, pinSalt) = pinHasher.HashPin("4829");

        var buLounge = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-LOUNGE",
            Name = "Magique Luxury Lounge Ltd",
            BusinessType = "Hospitality & Beverage",
            OfficeLocation = "Oysterbay"
        };
        var buMedia = new BusinessUnit
        {
            Id = Guid.NewGuid(),
            Code = "MQ-MEDIA",
            Name = "Magique Media",
            BusinessType = "Production & Creative",
            OfficeLocation = "Masaki"
        };
        await context.BusinessUnits.AddRangeAsync(buLounge, buMedia);

        var barDept = new Department { BusinessUnitId = buLounge.Id, Code = "BAR", Name = "Bar Dispensing" };
        var prodDept = new Department { BusinessUnitId = buMedia.Id, Code = "PROD", Name = "Production & Media" };
        await context.Departments.AddRangeAsync(barDept, prodDept);

        var sysAdmin = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "EMP-011",
            FullName = "Linda Joseph",
            Email = "linda@magique.co.tz",
            Role = UserRole.SystemAdministrator,
            AccountStatus = AccountStatus.Active,
            PinHash = pinHash,
            PinSalt = pinSalt
        };
        var applicant = new EmployeeUser
        {
            Id = Guid.NewGuid(),
            EmployeeCode = "REG-2026-013",
            FullName = "Joseph Salvador",
            Email = "joseph@gmail.com",
            Role = UserRole.EmployeeRequester,
            AccountStatus = AccountStatus.PendingActivation
        };
        await context.Users.AddRangeAsync(sysAdmin, applicant);
        await context.SaveChangesAsync();

        var handler = new ActivateStaffCommandHandler(
            context,
            CreateAuditService(context),
            pinHasher,
            null,
            new EmployeeCodeGenerator(context));

        // 1. SysAdmin attempting to assign ManagingDirector must be blocked
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => handler.Handle(new ActivateStaffCommand(
            StaffUserId: applicant.Id,
            AdminUserId: sysAdmin.Id,
            OfficialEmployeeCode: null,
            AssignedRole: UserRole.ManagingDirector,
            Department: barDept.Name,
            BusinessUnitId: buLounge.Id,
            AdminPin: "4829",
            DepartmentId: barDept.Id,
            UserType: UserType.Employee), CancellationToken.None));

        // 2. Cross-company department mismatch must be rejected
        await Assert.ThrowsAsync<ArgumentException>(() => handler.Handle(new ActivateStaffCommand(
            StaffUserId: applicant.Id,
            AdminUserId: sysAdmin.Id,
            OfficialEmployeeCode: null,
            AssignedRole: UserRole.FrontBarBartender,
            Department: prodDept.Name,
            BusinessUnitId: buLounge.Id,
            AdminPin: "4829",
            DepartmentId: prodDept.Id,
            UserType: UserType.Employee), CancellationToken.None));

        // 3. Valid activation with null OfficialEmployeeCode auto-mints EMP-1001 and creates EmployeeProfile
        var activated = await handler.Handle(new ActivateStaffCommand(
            StaffUserId: applicant.Id,
            AdminUserId: sysAdmin.Id,
            OfficialEmployeeCode: null,
            AssignedRole: UserRole.FrontBarBartender,
            Department: barDept.Name,
            BusinessUnitId: buLounge.Id,
            AdminPin: "4829",
            DepartmentId: barDept.Id,
            UserType: UserType.Employee), CancellationToken.None);

        Assert.Equal("EMP-1001", activated.EmployeeCode);
        Assert.Equal("Bar Dispensing", activated.Department);
        Assert.Equal(AccountStatus.Active, activated.AccountStatus);

        var profile = await context.EmployeeProfiles.FirstOrDefaultAsync(p => p.UserId == applicant.Id);
        Assert.NotNull(profile);
        Assert.Equal("EMP-1001", profile!.EmployeeCode);
        Assert.Equal(barDept.Id, profile.DepartmentId);
        Assert.Equal(buLounge.Id, profile.BusinessUnitId);
    }
}
