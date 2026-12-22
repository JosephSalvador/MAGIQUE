using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.Extensions.Configuration;
using Microsoft.IdentityModel.Tokens;

namespace Magique.Infrastructure.Security;

public class JwtTokenGenerator : IJwtTokenGenerator
{
    private readonly IConfiguration _configuration;

    public JwtTokenGenerator(IConfiguration configuration)
    {
        _configuration = configuration;
    }

    public string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules)
        => GenerateToken(user, authorizedModules, null);

    public string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules, UserRole? activeRoleOverride)
    {
        var effectiveRole = activeRoleOverride ?? user.Role;
        var secret = _configuration["JwtSettings:Secret"];
        if (string.IsNullOrWhiteSpace(secret) || secret.Length < 32)
        {
            var env = Environment.GetEnvironmentVariable("ASPNETCORE_ENVIRONMENT");
            if (string.Equals(env, "Production", StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException("JwtSettings:Secret must be configured with at least 32 characters in Production.");
            }
            secret = "DevOnlyMagiqueBusinessOsJwtSigningKey_ChangeInProduction_AtLeast64Chars!";
        }
        var issuer = _configuration["JwtSettings:Issuer"] ?? "MagiqueBusinessOS";
        var audience = _configuration["JwtSettings:Audience"] ?? "MagiqueClients";
        // Enterprise Short-Lived Token: 15 minutes default
        var expiryMinutes = int.TryParse(_configuration["JwtSettings:ExpiryMinutes"], out var minutes) ? minutes : 15;

        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secret));
        var credentials = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);

        var claims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
            new(JwtRegisteredClaimNames.Email, user.Email),
            new("employee_code", user.EmployeeCode),
            new("full_name", user.FullName),
            new("initials", user.Initials),
            new("department", user.Department),
            new("account_status", user.AccountStatus.ToString()),
            new("user_type", user.UserType.ToString()),
            new("scope", user.Scope.ToString()),
            new("security_stamp", user.SecurityStamp.ToString()),
            new(ClaimTypes.Role, effectiveRole.ToString())
        };

        if (user.BusinessUnitId.HasValue)
        {
            claims.Add(new Claim("business_unit_id", user.BusinessUnitId.Value.ToString()));
            claims.Add(new Claim("business_unit_name", user.BusinessUnitName ?? string.Empty));
        }

        if (!string.IsNullOrWhiteSpace(user.OfficeLocation))
        {
            claims.Add(new Claim("office_location", user.OfficeLocation));
        }

        // Zero-Trust: only add module and granular permission claims if AccountStatus == Active
        if (user.AccountStatus == AccountStatus.Active)
        {
            if (user.UserType == UserType.ClientPortal)
            {
                // External Client Portal accounts receive zero internal staff modules or permissions
                claims.Add(new Claim("permission", Permissions.ClientPortalRead));
            }
            else
            {
                var roleSet = new HashSet<UserRole>(user.GetAllAssignedRoles()) { effectiveRole };

                var modules = authorizedModules
                    .Concat(roleSet.SelectMany(r => RolePermissionMatrix.GetAuthorizedModules(r, user.AccountStatus)))
                    .Distinct();
                foreach (var module in modules)
                {
                    claims.Add(new Claim("authorized_module", module.ToString()));
                }

                var permissions = roleSet
                    .SelectMany(r => RolePermissionMatrix.GetPermissions(r, user.AccountStatus))
                    .Distinct();
                foreach (var perm in permissions)
                {
                    claims.Add(new Claim("permission", perm));
                }
            }
        }

        var tokenDescriptor = new SecurityTokenDescriptor
        {
            Subject = new ClaimsIdentity(claims),
            Expires = DateTime.UtcNow.AddMinutes(expiryMinutes),
            Issuer = issuer,
            Audience = audience,
            SigningCredentials = credentials
        };

        var tokenHandler = new JwtSecurityTokenHandler();
        var token = tokenHandler.CreateToken(tokenDescriptor);
        return tokenHandler.WriteToken(token);
    }
}
