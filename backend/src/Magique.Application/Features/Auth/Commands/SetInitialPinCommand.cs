using System;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;

namespace Magique.Application.Features.Auth.Commands;

public record SetInitialPinCommand(Guid UserId, string Pin) : IRequest<bool>;

public class SetInitialPinCommandHandler : IRequestHandler<SetInitialPinCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;

    public SetInitialPinCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<bool> Handle(SetInitialPinCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Pin) || !Regex.IsMatch(request.Pin.Trim(), @"^\d{4}$"))
        {
            throw new ArgumentException("PIN must consist of exactly 4 numeric digits (0-9).");
        }

        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null)
        {
            throw new KeyNotFoundException("User account not found.");
        }
        if (!string.IsNullOrWhiteSpace(user.PinHash) || !string.IsNullOrWhiteSpace(user.PinSalt))
            throw new ArgumentException("A PIN is already configured. Use change PIN.");

        var (hash, salt) = _pinHasher.HashPin(request.Pin.Trim());
        user.PinSalt = salt;
        user.PinHash = hash;
        user.FailedPinAttempts = 0;
        user.PinResetDue = false;
        user.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "SECURITY_PIN_ENROLLED",
            category: "IAM_SECURITY",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: user.Id,
            actorEmployeeCode: user.EmployeeCode,
            actorName: user.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            metadataJson: "{\"Action\":\"Initial PIN Enrollment on Google SSO\"}",
            cancellationToken: cancellationToken
        );

        return true;
    }
}
