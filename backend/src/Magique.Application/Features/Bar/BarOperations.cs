using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Bar;

// --- DTOs ---

public record BarProductDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    string OfficeLocation,
    string Code,
    string Name,
    string Category,
    string UnitType,
    int VolumeMl,
    decimal PriceTzs,
    int MainStoreUnits,
    int FrontBarUnits,
    int FrontBarOpenMl,
    int MinReorderPoint,
    bool NeedsRestock,
    bool IsActive,
    bool RequiresEmptyBottleReturn = true
);

public record DrinkRecipeIngredientDto(
    Guid BarProductId,
    string ProductCode,
    string ProductName,
    int PortionMl,
    int ServingsCount
);

public record DrinkRecipeDto(
    Guid Id,
    Guid BusinessUnitId,
    string BusinessUnitName,
    string Code,
    string Name,
    string Category,
    decimal SellingPriceTzs,
    bool IsActive,
    List<DrinkRecipeIngredientDto> Ingredients
);

public record DispenseResultDto(
    bool IsSuccess,
    string RecipeName,
    int QuantityDispensed,
    List<string> LowStockAlerts
);

public record BlindAuditVarianceDto(
    Guid BarProductId,
    string ProductCode,
    string ProductName,
    int ExpectedUnits,
    int PhysicalCountUnits,
    int VarianceUnits,
    decimal VarianceValueTzs
);

// --- Queries ---

public record GetBarProductsQuery(Guid? BusinessUnitId = null, string? Category = null) : IRequest<List<BarProductDto>>;

public class GetBarProductsQueryHandler : IRequestHandler<GetBarProductsQuery, List<BarProductDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetBarProductsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<BarProductDto>> Handle(GetBarProductsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.BarProducts.AsNoTracking().Where(p => p.IsActive);
        if (request.BusinessUnitId.HasValue)
        {
            query = query.Where(p => p.BusinessUnitId == request.BusinessUnitId.Value);
        }
        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            var cat = request.Category.Trim().ToLower();
            query = query.Where(p => p.Category.ToLower() == cat);
        }

        return await query
            .OrderBy(p => p.Category)
            .ThenBy(p => p.Name)
            .Select(p => new BarProductDto(
                p.Id, p.BusinessUnitId, p.BusinessUnitName, p.OfficeLocation,
                p.Code, p.Name, p.Category, p.UnitType, p.VolumeMl, p.PriceTzs,
                p.MainStoreUnits, p.FrontBarUnits, p.FrontBarOpenMl, p.MinReorderPoint,
                p.FrontBarUnits <= p.MinReorderPoint, p.IsActive, p.RequiresEmptyBottleReturn))
            .ToListAsync(cancellationToken);
    }
}

public record GetDrinkRecipesQuery(Guid? BusinessUnitId = null) : IRequest<List<DrinkRecipeDto>>;

public class GetDrinkRecipesQueryHandler : IRequestHandler<GetDrinkRecipesQuery, List<DrinkRecipeDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetDrinkRecipesQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<DrinkRecipeDto>> Handle(GetDrinkRecipesQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.DrinkRecipes
            .AsNoTracking()
            .Include(r => r.Ingredients)
            .ThenInclude(i => i.BarProduct)
            .Where(r => r.IsActive);

        if (request.BusinessUnitId.HasValue)
        {
            query = query.Where(r => r.BusinessUnitId == request.BusinessUnitId.Value);
        }

        var recipes = await query.OrderBy(r => r.Category).ThenBy(r => r.Name).ToListAsync(cancellationToken);
        return recipes.Select(r => new DrinkRecipeDto(
            r.Id, r.BusinessUnitId, r.BusinessUnitName, r.Code, r.Name, r.Category, r.SellingPriceTzs, r.IsActive,
            r.Ingredients.Select(i => new DrinkRecipeIngredientDto(
                i.BarProductId,
                i.BarProduct?.Code ?? string.Empty,
                i.BarProduct?.Name ?? string.Empty,
                i.PortionMl,
                i.ServingsCount)).ToList()
        )).ToList();
    }
}

// --- Commands ---

public record CreateBarProductCommand(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string Category,
    string UnitType,
    int VolumeMl,
    decimal PriceTzs,
    int InitialMainStoreUnits,
    int InitialFrontBarUnits,
    int MinReorderPoint,
    Guid ActorUserId,
    Guid? DefaultStationId = null,
    string? TrackingMode = null,
    int UnitsPerCrate = 24,
    int TotsPerBottle = 25,
    bool AllowWholeBottleSale = true,
    bool AllowTotSale = false,
    bool RequiresEmptyBottleReturn = true,
    decimal CostPriceTzs = 0m,
    decimal TotSellingPriceTzs = 0m,
    string? ImageUrl = null,
    string? AllergenTags = null,
    bool IsPopularQuickPick = false
) : IRequest<BarProductDto>;

public class CreateBarProductCommandHandler : IRequestHandler<CreateBarProductCommand, BarProductDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public CreateBarProductCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<BarProductDto> Handle(CreateBarProductCommand request, CancellationToken cancellationToken)
    {
        var bu = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken)
            ?? throw new KeyNotFoundException("Business Unit not found.");

        var cleanCode = request.Code.Trim().ToUpperInvariant();
        bool duplicate = await _dbContext.BarProducts.AnyAsync(
            p => p.BusinessUnitId == request.BusinessUnitId && p.Code.ToUpper() == cleanCode, cancellationToken);
        if (duplicate)
        {
            throw new InvalidOperationException($"Bar product code '{cleanCode}' already exists in this business unit.");
        }

        if (!Enum.TryParse<BarProductTrackingMode>(request.TrackingMode, true, out var trackingMode))
        {
            trackingMode = request.AllowTotSale
                ? BarProductTrackingMode.BottleAndTot
                : BarProductTrackingMode.CrateAndUnit;
        }

        var product = new BarProduct
        {
            BusinessUnitId = bu.Id,
            DefaultStationId = request.DefaultStationId,
            BusinessUnitName = bu.Name,
            OfficeLocation = bu.OfficeLocation,
            Code = cleanCode,
            Name = request.Name.Trim(),
            Category = request.Category.Trim(),
            UnitType = request.UnitType.Trim().ToUpperInvariant(),
            TrackingMode = trackingMode,
            VolumeMl = request.VolumeMl,
            UnitsPerCrate = request.UnitsPerCrate > 0 ? request.UnitsPerCrate : 24,
            TotsPerBottle = request.TotsPerBottle > 0 ? request.TotsPerBottle : 25,
            AllowWholeBottleSale = request.AllowWholeBottleSale,
            AllowTotSale = request.AllowTotSale,
            RequiresEmptyBottleReturn = request.RequiresEmptyBottleReturn,
            CostPriceTzs = request.CostPriceTzs,
            PriceTzs = request.PriceTzs,
            TotSellingPriceTzs = request.TotSellingPriceTzs,
            MainStoreUnits = request.InitialMainStoreUnits,
            FrontBarUnits = request.InitialFrontBarUnits,
            MinReorderPoint = request.MinReorderPoint,
            ImageUrl = string.IsNullOrWhiteSpace(request.ImageUrl) ? null : request.ImageUrl.Trim(),
            AllergenTags = string.IsNullOrWhiteSpace(request.AllergenTags) ? null : request.AllergenTags.Trim(),
            IsPopularQuickPick = request.IsPopularQuickPick,
            IsActive = true
        };

        await _dbContext.BarProducts.AddAsync(product, cancellationToken);

        if (request.DefaultStationId.HasValue)
        {
            await _dbContext.StationStockBalances.AddAsync(new StationStockBalance
            {
                BusinessUnitId = bu.Id,
                BarStationId = request.DefaultStationId.Value,
                BarProductId = product.Id,
                SealedUnits = request.InitialFrontBarUnits,
                OpenFraction = 0m,
                EmptyBottlesOnHand = 0,
                MinReorderPoint = request.MinReorderPoint
            }, cancellationToken);
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "BAR_PRODUCT_CREATED",
            category: "BAR_INVENTORY",
            resource: "BarProduct",
            resourceId: product.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: bu.Id,
            businessUnitName: bu.Name,
            isSuccess: true,
            cancellationToken: cancellationToken);

        return new BarProductDto(
            product.Id, product.BusinessUnitId, product.BusinessUnitName, product.OfficeLocation,
            product.Code, product.Name, product.Category, product.UnitType, product.VolumeMl, product.PriceTzs,
            product.MainStoreUnits, product.FrontBarUnits, product.FrontBarOpenMl, product.MinReorderPoint,
            product.FrontBarUnits <= product.MinReorderPoint, product.IsActive, product.RequiresEmptyBottleReturn);
    }
}

public record ReceiveBarStockCommand(Guid BarProductId, int Units, string? GrnReference, Guid ActorUserId, string? Pin = null) : IRequest<BarProductDto>;

public class ReceiveBarStockCommandHandler : IRequestHandler<ReceiveBarStockCommand, BarProductDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ReceiveBarStockCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
    }

    public async Task<BarProductDto> Handle(ReceiveBarStockCommand request, CancellationToken cancellationToken)
    {
        var product = await _dbContext.BarProducts.FirstOrDefaultAsync(p => p.Id == request.BarProductId, cancellationToken)
            ?? throw new KeyNotFoundException("Bar product not found.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_GRN_RECEIVED",
                category: "BAR_INVENTORY",
                resource: "BarProduct",
                resourceId: product.Code,
                notes: $"GRN received (+{request.Units} units). Ref: {request.GrnReference ?? "N/A"}",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["Units"] = request.Units,
                    ["GrnReference"] = request.GrnReference ?? "",
                    ["ProductCode"] = product.Code
                },
                cancellationToken: cancellationToken);
        }

        product.ReceiveStockToMainStore(request.Units);

        await _dbContext.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = product.BusinessUnitId,
            BarProductId = product.Id,
            LocationId = product.LocationId,
            MovementType = BarStockMovementType.PurchaseReceive,
            DeltaMainStoreUnits = request.Units,
            DeltaFrontBarUnits = 0,
            DeltaOpenMl = 0,
            BalanceMainStoreAfter = product.MainStoreUnits,
            BalanceFrontBarAfter = product.FrontBarUnits,
            BalanceOpenMlAfter = product.FrontBarOpenMl,
            UnitCostTzs = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs,
            PerformedByUserId = request.ActorUserId,
            ReferenceCode = request.GrnReference,
            Notes = $"GRN stock received (+{request.Units} units to Main Store)"
        }, cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "BAR_GRN_RECEIVED",
            category: "BAR_INVENTORY",
            resource: "BarProduct",
            resourceId: product.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: product.BusinessUnitId,
            businessUnitName: product.BusinessUnitName,
            isSuccess: true,
            metadataJson: $"{{\"UnitsAdded\":{request.Units},\"GrnRef\":\"{request.GrnReference ?? "N/A"}\",\"NewMainStoreUnits\":{product.MainStoreUnits}}}",
            cancellationToken: cancellationToken);

        return new BarProductDto(
            product.Id, product.BusinessUnitId, product.BusinessUnitName, product.OfficeLocation,
            product.Code, product.Name, product.Category, product.UnitType, product.VolumeMl, product.PriceTzs,
            product.MainStoreUnits, product.FrontBarUnits, product.FrontBarOpenMl, product.MinReorderPoint,
            product.FrontBarUnits <= product.MinReorderPoint, product.IsActive, product.RequiresEmptyBottleReturn);
    }
}

public record TransferToFrontBarCommand(Guid BarProductId, int Units, Guid ActorUserId, string? Pin = null) : IRequest<BarProductDto>;

public class TransferToFrontBarCommandHandler : IRequestHandler<TransferToFrontBarCommand, BarProductDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public TransferToFrontBarCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
    }

    public async Task<BarProductDto> Handle(TransferToFrontBarCommand request, CancellationToken cancellationToken)
    {
        var product = await _dbContext.BarProducts.FirstOrDefaultAsync(p => p.Id == request.BarProductId, cancellationToken)
            ?? throw new KeyNotFoundException("Bar product not found.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_TRANSFER_TO_FRONT",
                category: "BAR_INVENTORY",
                resource: "BarProduct",
                resourceId: product.Code,
                notes: $"Transferred {request.Units} units from Main Store to Front Bar",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["Units"] = request.Units,
                    ["ProductCode"] = product.Code
                },
                cancellationToken: cancellationToken);
        }

        product.TransferToFrontBar(request.Units);

        await _dbContext.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = product.BusinessUnitId,
            BarProductId = product.Id,
            LocationId = product.LocationId,
            MovementType = BarStockMovementType.TransferToFrontBar,
            DeltaMainStoreUnits = -request.Units,
            DeltaFrontBarUnits = request.Units,
            DeltaOpenMl = 0,
            BalanceMainStoreAfter = product.MainStoreUnits,
            BalanceFrontBarAfter = product.FrontBarUnits,
            BalanceOpenMlAfter = product.FrontBarOpenMl,
            UnitCostTzs = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs,
            PerformedByUserId = request.ActorUserId,
            Notes = $"Transferred {request.Units} units from Main Store to Front Bar"
        }, cancellationToken);

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "BAR_TRANSFER_TO_FRONT",
            category: "BAR_INVENTORY",
            resource: "BarProduct",
            resourceId: product.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: product.BusinessUnitId,
            businessUnitName: product.BusinessUnitName,
            isSuccess: true,
            metadataJson: $"{{\"UnitsTransferred\":{request.Units},\"MainStoreRemaining\":{product.MainStoreUnits},\"FrontBarUnits\":{product.FrontBarUnits}}}",
            cancellationToken: cancellationToken);

        return new BarProductDto(
            product.Id, product.BusinessUnitId, product.BusinessUnitName, product.OfficeLocation,
            product.Code, product.Name, product.Category, product.UnitType, product.VolumeMl, product.PriceTzs,
            product.MainStoreUnits, product.FrontBarUnits, product.FrontBarOpenMl, product.MinReorderPoint,
            product.FrontBarUnits <= product.MinReorderPoint, product.IsActive, product.RequiresEmptyBottleReturn);
    }
}

public record DispenseRecipeOrderCommand(Guid DrinkRecipeId, int Quantity, Guid ActorUserId) : IRequest<DispenseResultDto>;

public class DispenseRecipeOrderCommandHandler : IRequestHandler<DispenseRecipeOrderCommand, DispenseResultDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly INotificationService? _notificationService;
    private readonly ISystemSettingsProvider? _settingsProvider;

    public DispenseRecipeOrderCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        INotificationService? notificationService = null,
        ISystemSettingsProvider? settingsProvider = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _notificationService = notificationService;
        _settingsProvider = settingsProvider;
    }

    public async Task<DispenseResultDto> Handle(DispenseRecipeOrderCommand request, CancellationToken cancellationToken)
    {
        var recipe = await _dbContext.DrinkRecipes
            .Include(r => r.Ingredients)
            .ThenInclude(i => i.BarProduct)
            .FirstOrDefaultAsync(r => r.Id == request.DrinkRecipeId && r.IsActive, cancellationToken)
            ?? throw new KeyNotFoundException("Drink recipe not found.");

        // Create persisted POS order in hospitality.bar_orders + hospitality.bar_order_items
        var orderCount = await _dbContext.BarOrders.CountAsync(cancellationToken) + 1;
        var barOrder = new BarOrder
        {
            OrderNumber = $"BAR-{DateTime.UtcNow:yyyyMMdd}-{orderCount:D4}",
            BusinessUnitId = recipe.BusinessUnitId,
            BartenderUserId = request.ActorUserId,
            TotalAmountTzs = recipe.SellingPriceTzs * request.Quantity,
            PaymentMethod = "POS",
            Status = BarOrderStatus.Completed,
            Items =
            {
                new BarOrderItem
                {
                    DrinkRecipeId = recipe.Id,
                    ItemName = recipe.Name,
                    Quantity = request.Quantity,
                    UnitPriceTzs = recipe.SellingPriceTzs,
                    LineTotalTzs = recipe.SellingPriceTzs * request.Quantity
                }
            }
        };
        await _dbContext.BarOrders.AddAsync(barOrder, cancellationToken);

        var lowStockAlerts = new List<string>();
        foreach (var ingredient in recipe.Ingredients)
        {
            if (ingredient.BarProduct == null) continue;
            var prevMain = ingredient.BarProduct.MainStoreUnits;
            var prevFront = ingredient.BarProduct.FrontBarUnits;
            var prevOpen = ingredient.BarProduct.FrontBarOpenMl;

            var totalServings = ingredient.ServingsCount * request.Quantity;
            ingredient.BarProduct.DepleteRecipe(totalServings, ingredient.PortionMl > 0 ? ingredient.PortionMl : 30);

            await _dbContext.BarStockMovements.AddAsync(new BarStockMovement
            {
                BusinessUnitId = ingredient.BarProduct.BusinessUnitId,
                BarProductId = ingredient.BarProduct.Id,
                LocationId = ingredient.BarProduct.LocationId,
                MovementType = BarStockMovementType.RecipeDepletion,
                DeltaMainStoreUnits = ingredient.BarProduct.MainStoreUnits - prevMain,
                DeltaFrontBarUnits = ingredient.BarProduct.FrontBarUnits - prevFront,
                DeltaOpenMl = ingredient.BarProduct.FrontBarOpenMl - prevOpen,
                BalanceMainStoreAfter = ingredient.BarProduct.MainStoreUnits,
                BalanceFrontBarAfter = ingredient.BarProduct.FrontBarUnits,
                BalanceOpenMlAfter = ingredient.BarProduct.FrontBarOpenMl,
                UnitCostTzs = ingredient.BarProduct.CostPriceTzs > 0 ? ingredient.BarProduct.CostPriceTzs : ingredient.BarProduct.PriceTzs,
                PerformedByUserId = request.ActorUserId,
                ReferenceCode = barOrder.OrderNumber,
                ReferenceEntityId = barOrder.Id,
                Notes = $"Dispensed {request.Quantity}x {recipe.Name}"
            }, cancellationToken);

            if (ingredient.BarProduct.FrontBarUnits <= ingredient.BarProduct.MinReorderPoint)
            {
                lowStockAlerts.Add($"{ingredient.BarProduct.Name} is low on Front Bar ({ingredient.BarProduct.FrontBarUnits} units left).");
            }
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "BAR_RECIPE_DISPENSED",
            category: "BAR_INVENTORY",
            resource: "DrinkRecipe",
            resourceId: recipe.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: recipe.BusinessUnitId,
            businessUnitName: recipe.BusinessUnitName,
            isSuccess: true,
            metadataJson: $"{{\"Recipe\":\"{recipe.Name}\",\"Quantity\":{request.Quantity}}}",
            cancellationToken: cancellationToken);

        bool barAutoRestockAlerts = _settingsProvider == null
            || await _settingsProvider.GetBoolAsync("operations.bar_auto_restock_alerts", true, recipe.BusinessUnitId, cancellationToken);

        if (barAutoRestockAlerts && lowStockAlerts.Count > 0 && _notificationService != null)
        {
            var todayKey = DateTime.UtcNow.ToString("yyyy-MM-dd");
            foreach (var ingredient in recipe.Ingredients)
            {
                if (ingredient.BarProduct == null || ingredient.BarProduct.FrontBarUnits > ingredient.BarProduct.MinReorderPoint)
                    continue;

                await _notificationService.NotifyRolesAsync(
                    roles: new[] { UserRole.ManagingDirector, UserRole.BarOperationsManager, UserRole.MainStoreManager },
                    businessUnitId: ingredient.BarProduct.BusinessUnitId,
                    type: "BAR_LOW_STOCK",
                    severity: NotificationSeverity.Warning,
                    title: $"Low Front Bar stock: {ingredient.BarProduct.Name}",
                    message: $"Only {ingredient.BarProduct.FrontBarUnits} unit(s) remaining on Front Bar (reorder threshold: {ingredient.BarProduct.MinReorderPoint}).",
                    targetModule: AppModule.BarInventory,
                    targetTab: "stock_alerts",
                    entityId: ingredient.BarProduct.Id.ToString(),
                    dedupeKey: $"BAR_LOW_STOCK:{ingredient.BarProduct.Id}:{todayKey}",
                    cancellationToken: cancellationToken
                );
            }
        }

        return new DispenseResultDto(true, recipe.Name, request.Quantity, lowStockAlerts);
    }
}

public record SubmitBlindShiftAuditCommand(
    Guid BarProductId,
    int PhysicalCountUnits,
    Guid ActorUserId,
    string? Pin = null
) : IRequest<BlindAuditVarianceDto>;

public class SubmitBlindShiftAuditCommandHandler : IRequestHandler<SubmitBlindShiftAuditCommand, BlindAuditVarianceDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public SubmitBlindShiftAuditCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
    }

    public async Task<BlindAuditVarianceDto> Handle(SubmitBlindShiftAuditCommand request, CancellationToken cancellationToken)
    {
        var product = await _dbContext.BarProducts.FirstOrDefaultAsync(p => p.Id == request.BarProductId, cancellationToken)
            ?? throw new KeyNotFoundException("Bar product not found.");

        int expected = product.FrontBarUnits;
        int variance = request.PhysicalCountUnits - expected;
        decimal varianceValue = variance * product.PriceTzs;

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_BLIND_AUDIT_SUBMITTED",
                category: "BAR_INVENTORY",
                resource: "BarProduct",
                resourceId: product.Code,
                notes: $"Physical count: {request.PhysicalCountUnits}, Expected: {expected}, Variance: {variance}",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["PhysicalCountUnits"] = request.PhysicalCountUnits,
                    ["ExpectedUnits"] = expected,
                    ["Variance"] = variance,
                    ["ProductCode"] = product.Code
                },
                cancellationToken: cancellationToken);
        }

        if (variance != 0)
        {
            product.FrontBarUnits = Math.Max(0, request.PhysicalCountUnits);
            product.UpdatedAt = DateTime.UtcNow;

            if (product.DefaultStationId.HasValue)
            {
                var bal = await _dbContext.StationStockBalances.FirstOrDefaultAsync(
                    b => b.BarStationId == product.DefaultStationId.Value && b.BarProductId == product.Id, cancellationToken);
                if (bal != null)
                {
                    bal.SealedUnits = product.FrontBarUnits;
                    bal.UpdatedAt = DateTime.UtcNow;
                }
            }

            await _dbContext.BarStockMovements.AddAsync(new BarStockMovement
            {
                BusinessUnitId = product.BusinessUnitId,
                BarProductId = product.Id,
                LocationId = product.LocationId,
                MovementType = BarStockMovementType.BlindAuditVariance,
                DeltaMainStoreUnits = 0,
                DeltaFrontBarUnits = variance,
                DeltaOpenMl = 0,
                BalanceMainStoreAfter = product.MainStoreUnits,
                BalanceFrontBarAfter = request.PhysicalCountUnits,
                BalanceOpenMlAfter = product.FrontBarOpenMl,
                UnitCostTzs = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs,
                PerformedByUserId = request.ActorUserId,
                Notes = $"Blind shift audit variance: expected {expected}, counted {request.PhysicalCountUnits}"
            }, cancellationToken);
            await _dbContext.SaveChangesAsync(cancellationToken);
        }

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: variance < 0 ? "BAR_SHIFT_VARIANCE_SHRINKAGE" : "BAR_SHIFT_AUDIT_RECORDED",
            category: variance < 0 ? "SECURITY_VIOLATION" : "BAR_INVENTORY",
            resource: "BarProduct",
            resourceId: product.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: product.BusinessUnitId,
            businessUnitName: product.BusinessUnitName,
            isSuccess: variance >= 0,
            failureReason: variance < 0 ? $"Shortage of {Math.Abs(variance)} unit(s) ({Math.Abs(varianceValue):N0} TZS)" : null,
            metadataJson: System.Text.Json.JsonSerializer.Serialize(new
            {
                Expected = expected,
                PhysicalCount = request.PhysicalCountUnits,
                Variance = variance
            }),
            cancellationToken: cancellationToken);

        return new BlindAuditVarianceDto(
            product.Id, product.Code, product.Name, expected, request.PhysicalCountUnits, variance, varianceValue);
    }
}
