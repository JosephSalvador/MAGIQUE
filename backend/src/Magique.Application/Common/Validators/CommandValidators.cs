using FluentValidation;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Bar;
using Magique.Application.Features.Clients;
using Magique.Application.Features.Invoices.Commands;

namespace Magique.Application.Common.Validators;

public class LoginCommandValidator : AbstractValidator<LoginCommand>
{
    public LoginCommandValidator()
    {
        RuleFor(x => x.Email).NotEmpty().EmailAddress().MaximumLength(256);
        RuleFor(x => x.Password).NotEmpty().MaximumLength(128);
    }
}

public class RegisterStaffCommandValidator : AbstractValidator<RegisterStaffCommand>
{
    public RegisterStaffCommandValidator()
    {
        RuleFor(x => x.FullName).NotEmpty().MinimumLength(2).MaximumLength(150);
        RuleFor(x => x.Email).NotEmpty().EmailAddress().MaximumLength(256);
        RuleFor(x => x.DesiredDepartment).MaximumLength(100).When(x => !string.IsNullOrWhiteSpace(x.DesiredDepartment));
        RuleFor(x => x.Password).NotEmpty().MinimumLength(8).MaximumLength(128);
        RuleFor(x => x.Pin).Matches(@"^\d{4}$").WithMessage("PIN must be exactly 4 numeric digits.")
            .When(x => !string.IsNullOrWhiteSpace(x.Pin));
    }
}

public class VerifyPinCommandValidator : AbstractValidator<VerifyPinCommand>
{
    public VerifyPinCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.Pin).NotEmpty().Matches(@"^\d{4}$").WithMessage("PIN must be exactly 4 numeric digits.");
    }
}

public class ChangePinCommandValidator : AbstractValidator<ChangePinCommand>
{
    public ChangePinCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.OldPin).Matches(@"^\d{4}$").When(x => !string.IsNullOrWhiteSpace(x.OldPin));
        RuleFor(x => x.NewPin).NotEmpty().Matches(@"^\d{4}$").WithMessage("PIN must be exactly 4 numeric digits.");
        RuleFor(x => x.NewPin).NotEqual(x => x.OldPin)
            .When(x => !string.IsNullOrWhiteSpace(x.OldPin))
            .WithMessage("New PIN must differ from the current PIN.");
    }
}

public class CreateBusinessUnitCommandValidator : AbstractValidator<CreateBusinessUnitCommand>
{
    public CreateBusinessUnitCommandValidator()
    {
        RuleFor(x => x.Code).NotEmpty().MinimumLength(2).MaximumLength(32);
        RuleFor(x => x.Name).NotEmpty().MinimumLength(2).MaximumLength(200);
        RuleFor(x => x.BusinessType).NotEmpty().MaximumLength(100);
        RuleFor(x => x.OfficeLocation).NotEmpty().MaximumLength(200);
        RuleFor(x => x.Currency).NotEmpty().Length(3);
    }
}

public class QuickRegisterAssetCommandValidator : AbstractValidator<QuickRegisterAssetCommand>
{
    public QuickRegisterAssetCommandValidator()
    {
        RuleFor(x => x.BusinessUnitId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(200);
        RuleFor(x => x.Category).NotEmpty().MaximumLength(100);
        RuleFor(x => x.ValueTzs).GreaterThanOrEqualTo(0);
        RuleFor(x => x.SalvageValueTzs).GreaterThanOrEqualTo(0);
        RuleFor(x => x.UsefulLifeMonths).GreaterThan(0);
        RuleFor(x => x.TotalQuantity).GreaterThan(0);
    }
}

public class CreateInvoiceCommandValidator : AbstractValidator<CreateInvoiceCommand>
{
    public CreateInvoiceCommandValidator()
    {
        RuleFor(x => x.BusinessUnitId).NotEmpty();
        RuleFor(x => x.CurrencyCode).NotEmpty().Length(3);
        RuleFor(x => x.ExchangeRate).GreaterThan(0);
        RuleFor(x => x.Items).NotEmpty().WithMessage("Invoice must contain at least one line item.");
        RuleForEach(x => x.Items).ChildRules(item =>
        {
            item.RuleFor(i => i.Description).NotEmpty().MaximumLength(300);
            item.RuleFor(i => i.Quantity).GreaterThan(0);
            item.RuleFor(i => i.UnitPrice).GreaterThanOrEqualTo(0);
            item.RuleFor(i => i.Discount).GreaterThanOrEqualTo(0);
        });
    }
}

public class RegisterPaymentCommandValidator : AbstractValidator<RegisterPaymentCommand>
{
    public RegisterPaymentCommandValidator()
    {
        RuleFor(x => x.InvoiceId).NotEmpty();
        RuleFor(x => x.Amount).GreaterThan(0);
        RuleFor(x => x.PaymentMethod).NotEmpty().MaximumLength(80);
    }
}

public class CreateClientProfileCommandValidator : AbstractValidator<CreateClientProfileCommand>
{
    public CreateClientProfileCommandValidator()
    {
        RuleFor(x => x.Name).NotEmpty().MinimumLength(2).MaximumLength(200);
        RuleFor(x => x.Email).EmailAddress().When(x => !string.IsNullOrWhiteSpace(x.Email));
        RuleFor(x => x.MaxCreditLimit).GreaterThanOrEqualTo(0).When(x => x.MaxCreditLimit.HasValue);
    }
}

public class CreateBarProductCommandValidator : AbstractValidator<CreateBarProductCommand>
{
    public CreateBarProductCommandValidator()
    {
        RuleFor(x => x.BusinessUnitId).NotEmpty();
        RuleFor(x => x.Code).NotEmpty().MaximumLength(64);
        RuleFor(x => x.Name)
            .NotEmpty()
            .MaximumLength(200)
            .Must(Magique.Application.Features.Bar.BarProductNameValidator.IsValidDisplayName)
            .WithMessage("Product name must contain a real name (not empty or digits/ID only). Examples like '7UP' or 'Safari 500ml' are allowed.");
        RuleFor(x => x.Category).NotEmpty().MaximumLength(80);
        RuleFor(x => x.VolumeMl).GreaterThanOrEqualTo(0);
        RuleFor(x => x.PriceTzs).GreaterThanOrEqualTo(0);
        RuleFor(x => x.InitialMainStoreUnits).GreaterThanOrEqualTo(0);
        RuleFor(x => x.InitialFrontBarUnits).GreaterThanOrEqualTo(0);
    }
}

public class ReceiveBarStockCommandValidator : AbstractValidator<ReceiveBarStockCommand>
{
    public ReceiveBarStockCommandValidator()
    {
        RuleFor(x => x.BarProductId).NotEmpty();
        RuleFor(x => x.Units).GreaterThan(0);
    }
}

public class TransferToFrontBarCommandValidator : AbstractValidator<TransferToFrontBarCommand>
{
    public TransferToFrontBarCommandValidator()
    {
        RuleFor(x => x.BarProductId).NotEmpty();
        RuleFor(x => x.Units).GreaterThan(0);
    }
}

public class DispenseRecipeOrderCommandValidator : AbstractValidator<DispenseRecipeOrderCommand>
{
    public DispenseRecipeOrderCommandValidator()
    {
        RuleFor(x => x.DrinkRecipeId).NotEmpty();
        RuleFor(x => x.Quantity).GreaterThan(0).LessThanOrEqualTo(100);
    }
}

public class SubmitBlindShiftAuditCommandValidator : AbstractValidator<SubmitBlindShiftAuditCommand>
{
    public SubmitBlindShiftAuditCommandValidator()
    {
        RuleFor(x => x.BarProductId).NotEmpty();
        RuleFor(x => x.PhysicalCountUnits).GreaterThanOrEqualTo(0);
    }
}
