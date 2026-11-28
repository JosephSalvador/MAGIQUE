using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record CheckoutHandshakeCommand(
    string AssetCode,
    Guid BorrowerUserId,
    Guid StoreKeeperUserId,
    string BorrowerPin,
    Guid? RequestId = null
) : IRequest<CheckoutHandshakeResponse>;

public class CheckoutHandshakeCommandHandler : IRequestHandler<CheckoutHandshakeCommand, CheckoutHandshakeResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService? _auditService;

    public CheckoutHandshakeCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService? auditService = null)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<CheckoutHandshakeResponse> Handle(CheckoutHandshakeCommand request, CancellationToken cancellationToken)
    {
        var cleanCode = request.AssetCode.Trim().ToUpperInvariant();
        var asset = await _dbContext.Assets.FirstOrDefaultAsync(a => a.Code.ToUpper() == cleanCode, cancellationToken);
        if (asset == null)
        {
            return new CheckoutHandshakeResponse(false, $"Asset with code '{request.AssetCode}' was not found.", null, null, null, null);
        }

        if (asset.Status != AssetStatus.Available)
        {
            return new CheckoutHandshakeResponse(false, $"Asset '{asset.Name}' is not available for checkout. Current status: {asset.Status}.", null, asset.Code, null, null);
        }

        var borrower = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.BorrowerUserId, cancellationToken);
        if (borrower == null)
        {
            return new CheckoutHandshakeResponse(false, "Borrower employee account not found.", null, asset.Code, null, null);
        }

        if (borrower.IsLocked)
        {
            if (_auditService != null)
            {
                await _auditService.LogAsync(
                    action: "CHECKOUT_BLOCKED_LOCKED_USER",
                    category: "ASSETS",
                    resource: "Asset",
                    resourceId: asset.Code,
                    actorUserId: borrower.Id,
                    actorEmployeeCode: borrower.EmployeeCode,
                    actorName: borrower.FullName,
                    businessUnitId: asset.BusinessUnitId,
                    businessUnitName: asset.BusinessUnitName,
                    isSuccess: false,
                    failureReason: "Locked borrower attempted asset checkout",
                    cancellationToken: cancellationToken
                );
            }
            return new CheckoutHandshakeResponse(false, "Borrower account is locked. Checkout prohibited.", null, asset.Code, borrower.FullName, null);
        }

        // Multi-Business Isolation Check: If borrower is restricted to a specific business unit, verify match
        if (borrower.Scope == UserScope.BusinessUnit && borrower.BusinessUnitId.HasValue && borrower.BusinessUnitId != asset.BusinessUnitId)
        {
            if (_auditService != null)
            {
                await _auditService.LogAsync(
                    action: "CROSS_BUSINESS_CHECKOUT_BLOCKED",
                    category: "SECURITY_VIOLATION",
                    resource: "Asset",
                    resourceId: asset.Code,
                    actorUserId: borrower.Id,
                    actorEmployeeCode: borrower.EmployeeCode,
                    actorName: borrower.FullName,
                    businessUnitId: asset.BusinessUnitId,
                    businessUnitName: asset.BusinessUnitName,
                    isSuccess: false,
                    failureReason: $"Cross-business security violation: Asset from '{asset.BusinessUnitName}' attempted by borrower from '{borrower.BusinessUnitName}'",
                    cancellationToken: cancellationToken
                );
            }

            return new CheckoutHandshakeResponse(
                false,
                $"Cross-business checkout prohibited. Asset belongs to '{asset.BusinessUnitName}', but borrower is assigned to '{borrower.BusinessUnitName}'.",
                null,
                asset.Code,
                borrower.FullName,
                null
            );
        }

        var storeKeeper = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StoreKeeperUserId, cancellationToken);
        if (storeKeeper == null)
        {
            return new CheckoutHandshakeResponse(false, "Store Keeper account not found.", null, asset.Code, borrower.FullName, null);
        }

        // 1. Digital Handshake: Verify Borrower's 4-digit PIN (strict Argon2id check, zero fallback)
        if (string.IsNullOrWhiteSpace(borrower.PinHash) || string.IsNullOrWhiteSpace(borrower.PinSalt))
        {
            return new CheckoutHandshakeResponse(false, "Borrower security PIN is not configured. Contact Admin.", null, asset.Code, borrower.FullName, null);
        }

        bool isPinValid = _pinHasher.VerifyPin(request.BorrowerPin, borrower.PinSalt, borrower.PinHash);

        if (!isPinValid)
        {
            borrower.RecordFailedPinAttempt(3);
            await _dbContext.SaveChangesAsync(cancellationToken);

            int remaining = Math.Max(0, 3 - borrower.FailedPinAttempts);
            string msg = borrower.IsLocked
                ? "Invalid PIN entered. Borrower account is now LOCKED due to 3 consecutive failures."
                : $"Invalid PIN. {remaining} attempt(s) remaining. Checkout rejected.";

            if (_auditService != null)
            {
                await _auditService.LogAsync(
                    action: borrower.IsLocked ? "ACCOUNT_LOCKED" : "PIN_VERIFICATION_FAILURE",
                    category: "SECURITY",
                    resource: "Asset",
                    resourceId: asset.Code,
                    actorUserId: borrower.Id,
                    actorEmployeeCode: borrower.EmployeeCode,
                    actorName: borrower.FullName,
                    businessUnitId: asset.BusinessUnitId,
                    businessUnitName: asset.BusinessUnitName,
                    isSuccess: false,
                    failureReason: $"Failed PIN attempt during asset checkout. Lockout: {borrower.IsLocked}",
                    cancellationToken: cancellationToken
                );
            }

            return new CheckoutHandshakeResponse(false, msg, null, asset.Code, borrower.FullName, null);
        }

        borrower.RecordSuccessfulPinVerification();

        // 2. Transfer physical and legal custody
        asset.AssignToUser(borrower);

        // 3. Create immutable checkout log stamped with BusinessUnit
        var checkoutLog = new AssetCheckoutLog
        {
            BusinessUnitId = asset.BusinessUnitId,
            BusinessUnitName = asset.BusinessUnitName,
            OfficeLocation = asset.OfficeLocation,
            AssetId = asset.Id,
            AssetCode = asset.Code,
            AssetName = asset.Name,
            RequestId = request.RequestId,
            BorrowerUserId = borrower.Id,
            BorrowerName = borrower.FullName,
            StoreKeeperUserId = storeKeeper.Id,
            StoreKeeperName = storeKeeper.FullName,
            CheckedOutAt = DateTime.UtcNow,
            PinVerified = true,
            BaselinePhotoUrlAtCheckout = asset.MasterPhotoUrl
        };

        await _dbContext.AssetCheckoutLogs.AddAsync(checkoutLog, cancellationToken);

        // 4. Update linked requisition if present
        if (request.RequestId.HasValue)
        {
            var req = await _dbContext.AssetRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId.Value, cancellationToken);
            req?.MarkCheckedOut();
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "CHECKOUT_HANDSHAKE_COMPLETED",
                category: "ASSETS",
                resource: "Asset",
                resourceId: asset.Code,
                actorUserId: borrower.Id,
                actorEmployeeCode: borrower.EmployeeCode,
                actorName: borrower.FullName,
                businessUnitId: asset.BusinessUnitId,
                businessUnitName: asset.BusinessUnitName,
                isSuccess: true,
                metadataJson: $"{{\"StoreKeeper\":\"{storeKeeper.FullName}\",\"AssetValuation\":{asset.ValueTzs}}}",
                cancellationToken: cancellationToken
            );
        }

        return new CheckoutHandshakeResponse(
            true,
            $"Digital Handshake verified. Custody of {asset.Name} ({asset.Code} - {asset.BusinessUnitName}) successfully transferred to {borrower.FullName}.",
            checkoutLog.Id,
            asset.Code,
            borrower.FullName,
            checkoutLog.CheckedOutAt
        );
    }
}
