using System.Data;
using System.Text.Json;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    private const string StorekeeperWorkflowKey = "bar.storekeeper-workflow.v1";

    private static bool StorekeeperManager(EmployeeUser actor) => actor.GetAllAssignedRoles().Any(r =>
        r is UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations);

    private static bool StorekeeperOperator(EmployeeUser actor) =>
        StorekeeperManager(actor) || actor.GetAllAssignedRoles().Contains(UserRole.MainStoreManager);

    private async Task<(SystemSetting Row, StorekeeperWorkflow State)> StorekeeperState(Guid unit, CancellationToken ct)
    {
        var row = await _db.SystemSettings.SingleOrDefaultAsync(
            s => s.BusinessUnitId == unit && s.Key == StorekeeperWorkflowKey, ct);
        return row == null
            ? (new SystemSetting { BusinessUnitId = unit, Category = "BarStorekeeperWorkflow", Key = StorekeeperWorkflowKey, DataType = "Json" }, new())
            : (row, JsonSerializer.Deserialize<StorekeeperWorkflow>(row.Value)
                ?? throw new InvalidOperationException("Storekeeper ledger cannot be read."));
    }

    private async Task StorekeeperSave(SystemSetting row, StorekeeperWorkflow state, EmployeeUser actor,
        string action, Guid resource, CancellationToken ct, DateTime? occurredUtc = null, string? summary = null)
    {
        state.Audit.Add(new(actor.Id, actor.FullName, action, resource, occurredUtc ?? DateTime.UtcNow, summary));
        row.Value = JsonSerializer.Serialize(state);
        row.UpdatedAt = DateTime.UtcNow;
        row.UpdatedByUserId = actor.Id;
        if (((DbContext)_db).Entry(row).State == EntityState.Detached) _db.SystemSettings.Add(row);
        await _db.SaveChangesAsync(ct);
    }

    private async Task StorekeeperLock(Guid unit, CancellationToken ct)
    {
        var db = (DbContext)_db;
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
        {
            long key = BitConverter.ToInt64(unit.ToByteArray(), 8) ^ 0x53544F52;
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})", ct);
        }
    }

    public sealed record StoreLineInput(
        Guid ProductId,
        string? EntryUnitLabel,
        int PackFactor = 1,
        int Quantity = 1,
        decimal UnitBuyCostTzs = 0,
        string? ExpiryDate = null);

    public sealed record StoreCountLineInput(Guid ProductId, int CountedQty);

    public sealed record StorekeeperCommand(
        Guid RequestId,
        string Operation,
        Guid? DraftId = null,
        string? Kind = null,
        Guid? SupplierId = null,
        string? SupplierName = null,
        string? FromLocationId = null,
        string? ToLocationId = null,
        string? LocationId = null,
        string? Date = null,
        string? Reference = null,
        string? Notes = null,
        string? ReceivedByName = null,
        List<StoreLineInput>? Lines = null,
        List<StoreCountLineInput>? CountLines = null,
        Guid? ProductId = null,
        int Quantity = 0,
        string? Category = null,
        string? Reason = null,
        Guid? ResourceId = null,
        bool Approve = false,
        string? Decision = null,
        string? Pin = null,
        string? Name = null,
        string? CategoryName = null,
        string? UnitType = null,
        bool IsIngredient = false,
        decimal SellingPriceTzs = 0,
        int? UnitsPerCrate = null,
        string? PackageLabel = null,
        Guid? DefaultStationId = null,
        int? MinReorderPoint = null,
        string? TargetCategoryName = null,
        string? ReassignToCategoryName = null);

    [HttpPost("controls/{unit:guid}/storekeeper/workspace")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> StorekeeperWorkspace(Guid unit, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (!StorekeeperOperator(actor)) return Forbid();
        return Ok(await BuildStorekeeperWorkspace(unit, actor, ct));
    }

    private async Task<object> BuildStorekeeperWorkspace(Guid unit, EmployeeUser actor, CancellationToken ct)
    {
        var (_, state) = await StorekeeperState(unit, ct);
        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.IsActive)
            .OrderBy(s => s.Code).ThenBy(s => s.Name)
            .ToListAsync(ct);
        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && p.IsActive && !p.IsDeleted)
            .OrderBy(p => p.Code).ThenBy(p => p.Name)
            .ToListAsync(ct);
        var stationBalances = await _db.StationStockBalances.AsNoTracking()
            .Where(b => b.BusinessUnitId == unit)
            .ToListAsync(ct);
        var balanceMap = stationBalances
            .GroupBy(b => b.BarProductId)
            .ToDictionary(g => g.Key, g => g.ToDictionary(x => x.BarStationId.ToString(), x => x.SealedUnits));

        var productLookup = products.ToDictionary(p => p.Id);
        var movements = await _db.BarStockMovements.AsNoTracking()
            .Where(m => m.BusinessUnitId == unit)
            .OrderByDescending(m => m.CreatedAt)
            .Take(1500)
            .ToListAsync(ct);

        // Recipe-linked ingredient consumption (last 90 days) — kitchen transfers are NEVER counted as consumption.
        var sinceUtc = DateTime.UtcNow.AddDays(-90);
        var recipes = await _db.DrinkRecipes.AsNoTracking()
            .Include(r => r.Ingredients)
            .Where(r => r.BusinessUnitId == unit && r.IsActive)
            .ToListAsync(ct);
        var recipeMap = recipes.ToDictionary(r => r.Id);
        var soldRecipeItems = recipes.Count == 0
            ? new List<(Guid RecipeId, int Qty, DateTime CreatedAt)>()
            : (await _db.BarOrderItems.AsNoTracking()
                .Where(i => i.DrinkRecipeId != null && !i.IsVoided && i.BarOrder != null &&
                    i.BarOrder.BusinessUnitId == unit && i.BarOrder.Status != BarOrderStatus.Voided &&
                    i.BarOrder.CreatedAt >= sinceUtc)
                .Select(i => new { RecipeId = i.DrinkRecipeId!.Value, i.Quantity, i.BarOrder!.CreatedAt })
                .ToListAsync(ct))
                .Select(x => (RecipeId: x.RecipeId, Qty: x.Quantity, CreatedAt: x.CreatedAt))
                .ToList();

        var consumption = new List<object>();
        foreach (var sold in soldRecipeItems)
        {
            if (!recipeMap.TryGetValue(sold.RecipeId, out var recipe)) continue;
            foreach (var ing in recipe.Ingredients)
            {
                if (!productLookup.TryGetValue(ing.BarProductId, out var prod)) continue;
                var consumedUnits = ing.TotUnits > 0
                    ? Math.Round((ing.TotUnits * sold.Qty) / Math.Max(1, prod.TotsPerBottle), 3)
                    : (decimal)(Math.Max(1, ing.ServingsCount) * sold.Qty);
                consumption.Add(new
                {
                    date = sold.CreatedAt,
                    recipeName = recipe.Name,
                    productId = prod.Id,
                    productCode = prod.Code,
                    productName = prod.Name,
                    baseUnit = StorekeeperRules.BaseUnitDisplay(prod.UnitType),
                    soldQty = sold.Qty,
                    consumedUnits,
                    unitCostTzs = prod.CostPriceTzs,
                    estimatedCostTzs = Math.Round(consumedUnits * prod.CostPriceTzs, 2)
                });
            }
        }

        var suppliers = new List<StoreSupplier>
        {
            new(StorekeeperRules.GeneralSupplierId, StorekeeperRules.GeneralSupplierName, true, null)
        };
        foreach (var s in state.Suppliers.Where(s => s.IsActive))
        {
            if (!suppliers.Any(x => x.Id == s.Id || x.Name.Equals(s.Name, StringComparison.OrdinalIgnoreCase)))
                suppliers.Add(s);
        }

        var locations = new List<object>
        {
            new { id = StorekeeperRules.MainStoreId, name = "Stoo kuu", kind = "MainStore" }
        };
        foreach (var st in stations)
        {
            locations.Add(new { id = st.Id.ToString(), name = st.Name, kind = st.StationType.ToString() });
        }

        var isManager = StorekeeperManager(actor);
        var approvals = isManager
            ? state.Approvals.OrderByDescending(a => a.CreatedAt).ToList()
            : state.Approvals.Where(a => a.RequestedBy == actor.Id).OrderByDescending(a => a.CreatedAt).ToList();
        var drafts = isManager
            ? state.Drafts.OrderByDescending(d => d.UpdatedAt).ToList()
            : state.Drafts.Where(d => d.CreatedBy == actor.Id).OrderByDescending(d => d.UpdatedAt).ToList();
        var deletionRequests = isManager
            ? state.DeletionRequests.OrderByDescending(d => d.CreatedAt).ToList()
            : state.DeletionRequests.Where(d => d.RequestedBy == actor.Id).OrderByDescending(d => d.CreatedAt).ToList();

        var stationNameMap = stations.ToDictionary(s => s.Id, s => s.Name);
        var categoryMap = new Dictionary<string, StoreCategory>(StringComparer.OrdinalIgnoreCase);
        foreach (var cat in state.Categories.Where(c => c.IsActive))
            categoryMap[cat.Name] = cat;
        foreach (var catName in new[] { "Vinywaji", "Vyakula", "Ingredients" })
        {
            if (!categoryMap.ContainsKey(catName) && !state.Categories.Any(c => c.Name.Equals(catName, StringComparison.OrdinalIgnoreCase) && !c.IsActive))
                categoryMap[catName] = new StoreCategory { Id = Guid.Empty, Name = catName, IsActive = true };
        }
        foreach (var p in products)
        {
            var cn = string.IsNullOrWhiteSpace(p.Category) ? "Vinywaji" : p.Category.Trim();
            if (!categoryMap.ContainsKey(cn))
                categoryMap[cn] = new StoreCategory { Id = Guid.Empty, Name = cn, IsActive = true };
        }

        var pendingCatDeletes = state.DeletionRequests
            .Where(d => d.TargetType == "Category" && d.Status == "Pending" && !string.IsNullOrWhiteSpace(d.TargetCategoryName))
            .Select(d => d.TargetCategoryName!)
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
        var pendingProdDeletes = state.DeletionRequests
            .Where(d => d.TargetType == "Product" && d.Status == "Pending" && d.TargetProductId.HasValue)
            .Select(d => d.TargetProductId!.Value)
            .ToHashSet();

        var categories = categoryMap.Values
            .OrderBy(c => c.Name)
            .Select(c => new
            {
                id = c.Id == Guid.Empty ? c.Name : c.Id.ToString(),
                c.Name,
                productCount = products.Count(p => (string.IsNullOrWhiteSpace(p.Category) ? "Vinywaji" : p.Category.Trim()).Equals(c.Name, StringComparison.OrdinalIgnoreCase)),
                defaultStationId = c.DefaultStationId?.ToString(),
                defaultStationName = c.DefaultStationId.HasValue ? stationNameMap.GetValueOrDefault(c.DefaultStationId.Value) : c.DefaultStationName,
                status = pendingCatDeletes.Contains(c.Name) ? "Pending deletion approval" : "Active"
            })
            .ToList();

        return new
        {
            actor = new { actor.Id, actor.FullName, isManager, role = actor.Role.ToString() },
            locations,
            stations = stations.Select(s => new { id = s.Id.ToString(), s.Name, kind = s.StationType.ToString() }),
            categories,
            deletionRequests,
            products = products.Select(p =>
            {
                var perStation = balanceMap.GetValueOrDefault(p.Id) ?? new Dictionary<string, int>();
                var locMap = new Dictionary<string, int> { [StorekeeperRules.MainStoreId] = p.MainStoreUnits };
                foreach (var st in stations)
                    locMap[st.Id.ToString()] = perStation.GetValueOrDefault(st.Id.ToString(), 0);
                var outletSum = perStation.Values.Sum();
                var frontUnits = outletSum > 0 ? outletSum : p.FrontBarUnits;
                var isIngredient = !p.AllowWholeBottleSale && p.PriceTzs <= 0 &&
                    StorekeeperRules.ProductGroup(p.Category) == "Ingredients";
                return new
                {
                    p.Id,
                    p.Code,
                    p.Name,
                    p.Category,
                    group = StorekeeperRules.ProductGroup(p.Category),
                    unitType = p.UnitType,
                    baseUnit = StorekeeperRules.BaseUnitDisplay(p.UnitType),
                    unitsPerCrate = p.UnitsPerCrate > 1 ? p.UnitsPerCrate : 1,
                    isIngredient,
                    defaultStationId = p.DefaultStationId?.ToString(),
                    defaultStationName = p.DefaultStationId.HasValue ? stationNameMap.GetValueOrDefault(p.DefaultStationId.Value) : null,
                    status = pendingProdDeletes.Contains(p.Id) ? "Pending deletion approval" : "Active",
                    p.CostPriceTzs,
                    p.PriceTzs,
                    p.MinReorderPoint,
                    p.MainStoreUnits,
                    frontBarUnits = frontUnits,
                    totalUnits = p.MainStoreUnits + frontUnits,
                    locationBalances = locMap
                };
            }),
            suppliers,
            drafts,
            receivings = state.Receivings.OrderByDescending(r => r.SubmittedAt).ToList(),
            transfers = state.Transfers.OrderByDescending(t => t.CreatedAt).ToList(),
            stockCounts = state.StockCounts.OrderByDescending(c => c.SubmittedAt).ToList(),
            damages = state.Damages.OrderByDescending(d => d.SubmittedAt).ToList(),
            approvals,
            movements = movements.Select(m =>
            {
                productLookup.TryGetValue(m.BarProductId, out var p);
                return new
                {
                    m.Id,
                    m.BarProductId,
                    productCode = p?.Code ?? "",
                    productName = p?.Name ?? "Product",
                    baseUnit = StorekeeperRules.BaseUnitDisplay(p?.UnitType),
                    movementType = m.MovementType.ToString(),
                    m.DeltaMainStoreUnits,
                    m.DeltaFrontBarUnits,
                    m.BalanceMainStoreAfter,
                    m.BalanceFrontBarAfter,
                    m.UnitCostTzs,
                    m.ReferenceCode,
                    m.Notes,
                    m.CreatedAt
                };
            }),
            priceChanges = state.PriceChanges.OrderByDescending(x => x.OccurredAt).ToList(),
            expiryBatches = state.ExpiryBatches.OrderBy(x => x.ExpiryDate).ToList(),
            ingredientConsumption = consumption,
            recipesConfiguredCount = recipes.Count,
            audit = state.Audit.Where(a => isManager || a.ActorId == actor.Id).OrderByDescending(a => a.CreatedAt).Take(1000),
            appliedCommands = state.AppliedCommands,
            snapshotAt = DateTime.UtcNow
        };
    }

    [HttpPost("controls/{unit:guid}/storekeeper/command")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> StorekeeperExecute(Guid unit, [FromBody] StorekeeperCommand input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        return await StorekeeperExecuteCore(unit, input, actor, ct);
    }

    private async Task<IActionResult> StorekeeperExecuteCore(
        Guid unit,
        StorekeeperCommand input,
        EmployeeUser actor,
        CancellationToken ct,
        bool verifiedOfflineGrant = false,
        DateTime? occurredUtc = null)
    {
        if (!StorekeeperOperator(actor)) return Forbid();
        if (actor.IsLocked || actor.IsBarDutyBlocked || actor.AccountStatus != AccountStatus.Active ||
            (actor.Scope != UserScope.Global && !actor.GetAllBusinessUnitIds().Contains(unit))) return Forbid();
        if (input.RequestId == Guid.Empty) return BadRequest(new { error = "A request identifier is required." });
        if (input.Reference?.Length > 120) return BadRequest(new { error = "Reference must be at most 120 characters." });

        var eventTime = occurredUtc ?? DateTime.UtcNow;
        var db = (DbContext)_db;
        await using var tx = db.Database.CurrentTransaction != null
            ? null
            : db.Database.IsRelational()
                ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct)
                : await db.Database.BeginTransactionAsync(ct);

        await StorekeeperLock(unit, ct);
        var (row, state) = await StorekeeperState(unit, ct);
        var marker = "bar.storekeeper-command." + input.RequestId.ToString("N");
        var previous = await _db.SystemSettings.AsNoTracking()
            .SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == marker, ct);
        if (previous != null)
        {
            if (previous.UpdatedByUserId != actor.Id) return Forbid();
            return Ok(JsonSerializer.Deserialize<JsonElement>(previous.Value));
        }

        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.IsActive).ToListAsync(ct);
        var products = await _db.BarProducts
            .Where(p => p.BusinessUnitId == unit && p.IsActive && !p.IsDeleted).ToListAsync(ct);
        var productMap = products.ToDictionary(p => p.Id);

        (string Id, string Name, Guid? StationId) ResolveLocation(string? locationId, bool defaultMainStore = true)
        {
            if (string.IsNullOrWhiteSpace(locationId) || locationId == StorekeeperRules.MainStoreId)
            {
                if (!defaultMainStore && string.IsNullOrWhiteSpace(locationId))
                    throw new InvalidOperationException("Select a location.");
                return (StorekeeperRules.MainStoreId, "Stoo kuu", null);
            }
            if (!Guid.TryParse(locationId, out var sid))
                throw new InvalidOperationException("Select a valid location.");
            var station = stations.SingleOrDefault(s => s.Id == sid)
                ?? throw new InvalidOperationException("Selected location was not found.");
            return (station.Id.ToString(), station.Name, station.Id);
        }

        StoreSupplier ResolveSupplier(Guid? supplierId, string? supplierName)
        {
            if (supplierId == StorekeeperRules.GeneralSupplierId ||
                (!supplierId.HasValue && (string.IsNullOrWhiteSpace(supplierName) ||
                    supplierName.Trim().Equals(StorekeeperRules.GeneralSupplierName, StringComparison.OrdinalIgnoreCase))))
                return new(StorekeeperRules.GeneralSupplierId, StorekeeperRules.GeneralSupplierName);
            if (supplierId.HasValue)
            {
                var target = state.SupplierAliases.GetValueOrDefault(supplierId.Value, supplierId.Value);
                var existing = state.Suppliers.SingleOrDefault(s => s.Id == target);
                if (existing != null) return existing;
            }
            if (!string.IsNullOrWhiteSpace(supplierName))
            {
                var clean = StorekeeperRules.SupplierName(supplierName);
                var byName = state.Suppliers.FirstOrDefault(s => s.Name.Equals(clean, StringComparison.OrdinalIgnoreCase));
                if (byName != null) { state.SupplierAliases[input.RequestId] = byName.Id; return byName; }
                var created = new StoreSupplier(input.RequestId, clean, true, eventTime);
                state.Suppliers.Add(created);
                state.SupplierAliases[input.RequestId] = created.Id;
                return created;
            }
            return new(StorekeeperRules.GeneralSupplierId, StorekeeperRules.GeneralSupplierName);
        }

        List<StoreLine> BuildLines(List<StoreLineInput>? inputs, bool requireCost)
        {
            if (inputs == null || inputs.Count is < 1 or > 500)
                throw new InvalidOperationException("Add at least one product line.");
            var lines = new List<StoreLine>();
            foreach (var l in inputs)
            {
                if (!productMap.TryGetValue(l.ProductId, out var p))
                    throw new InvalidOperationException("A selected product is no longer active.");
                if (l.PackFactor < 1 || l.PackFactor > 10000)
                    throw new InvalidOperationException($"Invalid unit pack factor for {p.Name}.");
                if (l.Quantity < 1 || l.Quantity > 1000000)
                    throw new InvalidOperationException($"Enter a positive quantity for {p.Name}.");
                if (requireCost && l.UnitBuyCostTzs < 0)
                    throw new InvalidOperationException($"Enter a valid purchase cost for {p.Name}.");
                int baseUnits = checked(l.Quantity * l.PackFactor);
                decimal totalCost = requireCost
                    ? decimal.Round(l.Quantity * l.UnitBuyCostTzs, 2)
                    : decimal.Round(baseUnits * p.CostPriceTzs, 2);
                decimal costPerBase = baseUnits > 0
                    ? decimal.Round(totalCost / baseUnits, 2)
                    : p.CostPriceTzs;
                var baseUnit = StorekeeperRules.BaseUnitDisplay(p.UnitType);
                var entryLabel = string.IsNullOrWhiteSpace(l.EntryUnitLabel)
                    ? (l.PackFactor > 1 ? $"Pack {l.PackFactor}" : baseUnit)
                    : l.EntryUnitLabel.Trim();
                lines.Add(new StoreLine
                {
                    ProductId = p.Id,
                    ProductCode = p.Code,
                    ProductName = p.Name,
                    BaseUnit = baseUnit,
                    EntryUnitLabel = entryLabel,
                    PackFactor = l.PackFactor,
                    Quantity = l.Quantity,
                    BaseUnits = baseUnits,
                    UnitBuyCostTzs = requireCost ? decimal.Round(l.UnitBuyCostTzs, 2) : decimal.Round(p.CostPriceTzs * l.PackFactor, 2),
                    TotalCostTzs = totalCost,
                    CostPerBaseUnitTzs = costPerBase,
                    ExpiryDate = StorekeeperRules.NormalizeOptionalDate(l.ExpiryDate)
                });
            }
            return lines;
        }

        async Task<int> CurrentLocationQty(Guid productId, string locationId, Guid? stationId)
        {
            var prod = productMap[productId];
            if (locationId == StorekeeperRules.MainStoreId) return prod.MainStoreUnits;
            var bal = await _db.StationStockBalances.AsNoTracking()
                .SingleOrDefaultAsync(b => b.BusinessUnitId == unit && b.BarStationId == stationId && b.BarProductId == productId, ct);
            return bal?.SealedUnits ?? 0;
        }

        async Task<StationStockBalance> GetOrCreateBalance(Guid stationId, Guid productId)
        {
            var bal = await _db.StationStockBalances
                .SingleOrDefaultAsync(b => b.BusinessUnitId == unit && b.BarStationId == stationId && b.BarProductId == productId, ct);
            if (bal != null) return bal;
            bal = new StationStockBalance
            {
                BusinessUnitId = unit,
                BarStationId = stationId,
                BarProductId = productId,
                SealedUnits = 0,
                MinReorderPoint = productMap[productId].MinReorderPoint
            };
            _db.StationStockBalances.Add(bal);
            return bal;
        }

        object result;
        string? auditSummary = null;

        try
        {
            switch (input.Operation)
            {
                case "CreateSupplier":
                {
                    var name = StorekeeperRules.SupplierName(input.SupplierName);
                    var supplier = ResolveSupplier(null, name);
                    auditSummary = supplier.Name;
                    result = new { success = true, supplier };
                    break;
                }

                case "CreateCategory":
                {
                    var name = StorekeeperRules.CleanLabel(input.CategoryName ?? input.Name, "category name");
                    var existingCat = state.Categories.FirstOrDefault(c => c.Name.Equals(name, StringComparison.OrdinalIgnoreCase));
                    var st = input.DefaultStationId.HasValue ? stations.FirstOrDefault(s => s.Id == input.DefaultStationId.Value) : null;
                    if (existingCat != null)
                    {
                        existingCat.IsActive = true;
                        if (st != null) { existingCat.DefaultStationId = st.Id; existingCat.DefaultStationName = st.Name; }
                        auditSummary = $"Category {existingCat.Name}";
                        result = new { success = true, category = existingCat };
                    }
                    else
                    {
                        var created = new StoreCategory
                        {
                            Id = input.RequestId,
                            Name = name,
                            DefaultStationId = st?.Id,
                            DefaultStationName = st?.Name,
                            IsActive = true,
                            CreatedAt = eventTime
                        };
                        state.Categories.Add(created);
                        auditSummary = $"Created category {created.Name}";
                        result = new { success = true, category = created };
                    }
                    break;
                }

                case "UpdateCategory":
                {
                    var oldName = (input.TargetCategoryName ?? "").Trim();
                    var newName = StorekeeperRules.CleanLabel(input.CategoryName ?? input.Name, "category name");
                    if (string.IsNullOrWhiteSpace(oldName))
                        return BadRequest(new { error = "Select the category to edit." });
                    if (!oldName.Equals(newName, StringComparison.OrdinalIgnoreCase) &&
                        (state.Categories.Any(c => c.IsActive && c.Name.Equals(newName, StringComparison.OrdinalIgnoreCase)) ||
                         products.Any(p => p.Category.Equals(newName, StringComparison.OrdinalIgnoreCase))))
                        return Conflict(new { error = "Another category with this name already exists." });
                    var st = input.DefaultStationId.HasValue ? stations.FirstOrDefault(s => s.Id == input.DefaultStationId.Value) : null;
                    var cat = state.Categories.FirstOrDefault(c => c.Name.Equals(oldName, StringComparison.OrdinalIgnoreCase));
                    if (cat == null)
                    {
                        cat = new StoreCategory { Id = input.RequestId, Name = newName, IsActive = true, CreatedAt = eventTime };
                        state.Categories.Add(cat);
                    }
                    else
                    {
                        cat.Name = newName;
                    }
                    if (input.DefaultStationId.HasValue)
                    {
                        cat.DefaultStationId = st?.Id;
                        cat.DefaultStationName = st?.Name;
                    }
                    foreach (var p in products.Where(p => p.Category.Equals(oldName, StringComparison.OrdinalIgnoreCase)))
                    {
                        p.Category = newName;
                        p.UpdatedAt = eventTime;
                    }
                    auditSummary = $"Updated category {oldName} → {newName}";
                    result = new { success = true, category = cat };
                    break;
                }

                case "RequestDeleteCategory":
                {
                    var targetName = (input.TargetCategoryName ?? input.CategoryName ?? "").Trim();
                    if (string.IsNullOrWhiteSpace(targetName))
                        return BadRequest(new { error = "Select the category to delete." });
                    if (state.DeletionRequests.Any(d => d.TargetType == "Category" && d.Status == "Pending" &&
                        targetName.Equals(d.TargetCategoryName, StringComparison.OrdinalIgnoreCase)))
                        return Conflict(new { error = "A deletion request for this category is already pending manager approval." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length is < 2 or > 500)
                        return BadRequest(new { error = "Weka sababu ya kufuta category / Enter a reason for deleting this category." });
                    var affected = products.Count(p => p.Category.Equals(targetName, StringComparison.OrdinalIgnoreCase));
                    var reassignTo = (input.ReassignToCategoryName ?? "").Trim();
                    if (affected > 0)
                    {
                        if (string.IsNullOrWhiteSpace(reassignTo) || reassignTo.Equals(targetName, StringComparison.OrdinalIgnoreCase))
                            return BadRequest(new { error = "Chagua category nyingine ya kuhamishia bidhaa baada ya approval / Choose another category to reassign products to." });
                    }
                    var number = $"DEL-{Math.Abs(input.RequestId.GetHashCode()) % 9000000 + 1000000}";
                    var delReq = new StoreDeletionRequest
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Number = number,
                        TargetType = "Category",
                        TargetName = targetName,
                        TargetCategoryName = targetName,
                        ReassignToCategoryName = affected > 0 ? reassignTo : null,
                        AffectedProductCount = affected,
                        Reason = reason,
                        Status = "Pending",
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime
                    };
                    state.DeletionRequests.Add(delReq);
                    var approval = new StoreApproval
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Type = "DeleteCategory",
                        DocumentNumber = number,
                        Summary = affected > 0
                            ? $"Futa category {targetName} ({affected} bidhaa → {reassignTo})"
                            : $"Futa category {targetName}",
                        LocationName = "Catalog",
                        TotalValueTzs = 0,
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime,
                        ResourceId = delReq.Id,
                        Reason = reason,
                        Status = "Pending"
                    };
                    state.Approvals.Add(approval);
                    auditSummary = $"Requested delete category {targetName}";
                    result = new { success = true, deletionRequest = delReq, approval };
                    break;
                }

                case "CreateProduct":
                {
                    var name = StorekeeperRules.CleanLabel(input.Name, "product name");
                    var categoryName = StorekeeperRules.CleanLabel(input.CategoryName ?? (input.IsIngredient ? "Ingredients" : "Vinywaji"), "category");
                    if (products.Any(p => p.Name.Equals(name, StringComparison.OrdinalIgnoreCase)))
                        return Conflict(new { error = "Bidhaa yenye jina hili tayari ipo / A product with this name already exists." });
                    var unitType = string.IsNullOrWhiteSpace(input.UnitType) ? "BTL" : input.UnitType.Trim();
                    if (!input.IsIngredient && input.SellingPriceTzs < 0)
                        return BadRequest(new { error = "Enter a valid selling price." });
                    var catObj = state.Categories.FirstOrDefault(c => c.Name.Equals(categoryName, StringComparison.OrdinalIgnoreCase));
                    if (catObj == null)
                    {
                        catObj = new StoreCategory { Id = Guid.NewGuid(), Name = categoryName, IsActive = true, CreatedAt = eventTime };
                        state.Categories.Add(catObj);
                    }
                    var stationId = input.DefaultStationId ?? catObj.DefaultStationId;
                    var bu = await _db.BusinessUnits.AsNoTracking().SingleOrDefaultAsync(b => b.Id == unit, ct);
                    var nextSeq = await _db.BarProducts.CountAsync(p => p.BusinessUnitId == unit, ct) + 1;
                    var code = $"P{nextSeq:D4}";
                    while (products.Any(p => p.Code.Equals(code, StringComparison.OrdinalIgnoreCase)))
                        code = $"P{++nextSeq:D4}";
                    var createdProd = new BarProduct
                    {
                        Id = input.RequestId,
                        BusinessUnitId = unit,
                        BusinessUnitName = bu?.Name ?? "",
                        Code = code,
                        Name = name,
                        Category = categoryName,
                        UnitType = unitType,
                        UnitsPerCrate = Math.Max(1, input.UnitsPerCrate ?? 1),
                        AllowWholeBottleSale = !input.IsIngredient,
                        PriceTzs = input.IsIngredient ? 0m : decimal.Round(input.SellingPriceTzs, 2),
                        CostPriceTzs = 0m,
                        DefaultStationId = stationId,
                        MinReorderPoint = Math.Max(0, input.MinReorderPoint ?? 12),
                        MainStoreUnits = 0, // Registration NEVER adds stock
                        FrontBarUnits = 0,
                        IsActive = true,
                        CreatedAt = eventTime,
                        UpdatedAt = eventTime
                    };
                    _db.BarProducts.Add(createdProd);
                    products.Add(createdProd);
                    productMap[createdProd.Id] = createdProd;
                    auditSummary = $"Registered product {createdProd.Code} {createdProd.Name}";
                    result = new
                    {
                        success = true,
                        product = new
                        {
                            createdProd.Id,
                            createdProd.Code,
                            createdProd.Name,
                            createdProd.Category,
                            group = StorekeeperRules.ProductGroup(createdProd.Category),
                            createdProd.UnitType,
                            baseUnit = StorekeeperRules.BaseUnitDisplay(createdProd.UnitType),
                            createdProd.UnitsPerCrate,
                            isIngredient = input.IsIngredient,
                            createdProd.PriceTzs,
                            createdProd.MinReorderPoint,
                            createdProd.MainStoreUnits,
                            createdProd.FrontBarUnits,
                            totalUnits = 0
                        }
                    };
                    break;
                }

                case "UpdateProduct":
                {
                    var pid = input.ProductId ?? input.ResourceId;
                    if (!pid.HasValue || !productMap.TryGetValue(pid.Value, out var prod))
                        return NotFound();
                    var name = StorekeeperRules.CleanLabel(input.Name ?? prod.Name, "product name");
                    if (products.Any(p => p.Id != prod.Id && p.Name.Equals(name, StringComparison.OrdinalIgnoreCase)))
                        return Conflict(new { error = "Another product already uses this name." });
                    var categoryName = StorekeeperRules.CleanLabel(input.CategoryName ?? prod.Category, "category");
                    prod.Name = name;
                    prod.Category = categoryName;
                    if (!string.IsNullOrWhiteSpace(input.UnitType)) prod.UnitType = input.UnitType.Trim();
                    prod.AllowWholeBottleSale = !input.IsIngredient;
                    prod.PriceTzs = input.IsIngredient ? 0m : decimal.Round(Math.Max(0, input.SellingPriceTzs), 2);
                    if (input.UnitsPerCrate.HasValue) prod.UnitsPerCrate = Math.Max(1, input.UnitsPerCrate.Value);
                    if (input.DefaultStationId.HasValue) prod.DefaultStationId = input.DefaultStationId;
                    if (input.MinReorderPoint.HasValue) prod.MinReorderPoint = Math.Max(0, input.MinReorderPoint.Value);
                    prod.UpdatedAt = eventTime;
                    auditSummary = $"Updated product {prod.Code} {prod.Name}";
                    result = new { success = true, product = new { prod.Id, prod.Code, prod.Name, prod.Category, prod.PriceTzs } };
                    break;
                }

                case "RequestDeleteProduct":
                {
                    var pid = input.ProductId ?? input.ResourceId;
                    if (!pid.HasValue || !productMap.TryGetValue(pid.Value, out var prod))
                        return NotFound();
                    if (state.DeletionRequests.Any(d => d.TargetType == "Product" && d.Status == "Pending" && d.TargetProductId == prod.Id))
                        return Conflict(new { error = "A deletion request for this product is already pending manager approval." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length is < 2 or > 500)
                        return BadRequest(new { error = "Weka sababu ya kufuta bidhaa / Enter a reason for deleting this product." });
                    var number = $"DEL-{Math.Abs(input.RequestId.GetHashCode()) % 9000000 + 1000000}";
                    var delReq = new StoreDeletionRequest
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Number = number,
                        TargetType = "Product",
                        TargetProductId = prod.Id,
                        TargetName = prod.Name,
                        TargetCategoryName = prod.Category,
                        AffectedProductCount = 1,
                        Reason = reason,
                        Status = "Pending",
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime
                    };
                    state.DeletionRequests.Add(delReq);
                    var approval = new StoreApproval
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Type = "DeleteProduct",
                        DocumentNumber = number,
                        Summary = $"Futa bidhaa: {prod.Name} ({prod.Code})",
                        LocationName = prod.Category,
                        TotalValueTzs = 0,
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime,
                        ResourceId = delReq.Id,
                        Reason = reason,
                        Status = "Pending"
                    };
                    state.Approvals.Add(approval);
                    auditSummary = $"Requested delete product {prod.Code} {prod.Name}";
                    result = new { success = true, deletionRequest = delReq, approval };
                    break;
                }

                case "SaveDraft":
                {
                    var kind = input.Kind is "Transfer" ? "Transfer" : "Receiving";
                    var draftId = input.DraftId ?? input.RequestId;
                    var existing = state.Drafts.SingleOrDefault(d => d.Id == draftId);
                    if (existing != null && existing.CreatedBy != actor.Id && !StorekeeperManager(actor))
                        return Forbid();
                    var lines = input.Lines != null && input.Lines.Count > 0
                        ? BuildLines(input.Lines, requireCost: kind == "Receiving")
                        : new List<StoreLine>();
                    var fromLoc = ResolveLocation(input.FromLocationId ?? StorekeeperRules.MainStoreId);
                    var toLoc = ResolveLocation(input.ToLocationId ?? input.LocationId ?? StorekeeperRules.MainStoreId);
                    var supplier = kind == "Receiving" ? ResolveSupplier(input.SupplierId, input.SupplierName) : null;
                    var draft = existing ?? new StoreDraft
                    {
                        Id = draftId,
                        Kind = kind,
                        Code = $"DR-{Math.Abs(draftId.GetHashCode()) % 9000000 + 1000000}",
                        CreatedBy = actor.Id,
                        CreatedByName = actor.FullName
                    };
                    draft.Kind = kind;
                    draft.SupplierId = supplier?.Id;
                    draft.SupplierName = supplier?.Name;
                    draft.FromLocationId = fromLoc.Id;
                    draft.FromLocationName = fromLoc.Name;
                    draft.ToLocationId = toLoc.Id;
                    draft.ToLocationName = toLoc.Name;
                    draft.Date = StorekeeperRules.NormalizeDate(input.Date, eventTime);
                    draft.Reference = string.IsNullOrWhiteSpace(input.Reference) ? null : input.Reference.Trim();
                    draft.Notes = string.IsNullOrWhiteSpace(input.Notes) ? null : input.Notes.Trim();
                    draft.ReceivedByName = string.IsNullOrWhiteSpace(input.ReceivedByName) ? null : input.ReceivedByName.Trim();
                    draft.Lines = lines;
                    draft.UpdatedAt = eventTime;
                    if (existing == null) state.Drafts.Add(draft);
                    auditSummary = $"{kind} draft {draft.Code}";
                    result = new { success = true, draft };
                    break;
                }

                case "DeleteDraft":
                {
                    var draft = state.Drafts.SingleOrDefault(d => d.Id == (input.DraftId ?? input.ResourceId));
                    if (draft == null) return NotFound();
                    if (draft.CreatedBy != actor.Id && !StorekeeperManager(actor)) return Forbid();
                    state.Drafts.Remove(draft);
                    auditSummary = $"Deleted draft {draft.Code}";
                    result = new { success = true };
                    break;
                }

                case "SubmitReceiving":
                {
                    var lines = BuildLines(input.Lines, requireCost: true);
                    var loc = ResolveLocation(input.LocationId ?? input.ToLocationId ?? StorekeeperRules.MainStoreId);
                    var supplier = ResolveSupplier(input.SupplierId, input.SupplierName);
                    var date = StorekeeperRules.NormalizeDate(input.Date, eventTime);
                    var number = $"RCV-{date.Replace("-", "")}-{state.Receivings.Count + 1:D3}";
                    var receiving = new StoreReceiving
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Number = number,
                        SupplierId = supplier.Id,
                        SupplierName = supplier.Name,
                        LocationId = loc.Id,
                        LocationName = loc.Name,
                        Date = date,
                        Reference = string.IsNullOrWhiteSpace(input.Reference) ? null : input.Reference.Trim(),
                        Notes = string.IsNullOrWhiteSpace(input.Notes) ? null : input.Notes.Trim(),
                        Lines = lines,
                        TotalBaseUnits = lines.Sum(l => l.BaseUnits),
                        TotalCostTzs = lines.Sum(l => l.TotalCostTzs),
                        Status = "Pending",
                        SubmittedBy = actor.Id,
                        SubmittedByName = actor.FullName,
                        SubmittedAt = eventTime
                    };
                    state.Receivings.Add(receiving);
                    var approval = new StoreApproval
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Type = "Receiving",
                        DocumentNumber = number,
                        Summary = $"{supplier.Name} · {lines.Count} bidhaa ({receiving.TotalBaseUnits} units)",
                        LocationName = loc.Name,
                        TotalValueTzs = receiving.TotalCostTzs,
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime,
                        ResourceId = receiving.Id,
                        Reason = receiving.Reference ?? $"Receiving from {supplier.Name}",
                        Status = "Pending"
                    };
                    state.Approvals.Add(approval);
                    if (input.DraftId.HasValue)
                        state.Drafts.RemoveAll(d => d.Id == input.DraftId.Value && (d.CreatedBy == actor.Id || StorekeeperManager(actor)));
                    auditSummary = $"{number} ({supplier.Name})";
                    result = new { success = true, receiving, approval };
                    break;
                }

                case "PostTransfer":
                {
                    // Storekeeper prepares and posts one-way transfer atomically (no receiver confirmation / no manager approval).
                    var lines = BuildLines(input.Lines, requireCost: false);
                    var fromLoc = ResolveLocation(input.FromLocationId ?? StorekeeperRules.MainStoreId);
                    var toLoc = ResolveLocation(input.ToLocationId ?? input.LocationId, defaultMainStore: false);
                    if (fromLoc.Id != StorekeeperRules.MainStoreId)
                        return BadRequest(new { error = "Standard transfers must originate from Stoo kuu." });
                    if (toLoc.StationId == null || toLoc.Id == fromLoc.Id)
                        return BadRequest(new { error = "Choose a Bar or Kitchen destination." });

                    // Aggregate requested base units per product to validate sufficient Stoo kuu stock.
                    var requiredByProduct = lines.GroupBy(l => l.ProductId).ToDictionary(g => g.Key, g => g.Sum(x => x.BaseUnits));
                    foreach (var req in requiredByProduct)
                    {
                        var prod = productMap[req.Key];
                        if (prod.MainStoreUnits < req.Value)
                            return Conflict(new { error = $"Stock ya {prod.Name} haitoshi Stoo kuu (Ipo: {prod.MainStoreUnits}, Unahitaji: {req.Value})." });
                    }

                    var date = StorekeeperRules.NormalizeDate(input.Date, eventTime);
                    var number = $"TRF-{date.Replace("-", "")}-{state.Transfers.Count + 1:D3}";
                    foreach (var line in lines)
                    {
                        var prod = productMap[line.ProductId];
                        prod.DispatchFromMainStore(line.BaseUnits);
                        prod.ReceiveToFrontBar(line.BaseUnits);
                        var bal = await GetOrCreateBalance(toLoc.StationId.Value, prod.Id);
                        bal.SealedUnits += line.BaseUnits;
                        bal.UpdatedAt = eventTime;

                        _db.BarStockMovements.Add(new BarStockMovement
                        {
                            BusinessUnitId = unit,
                            BarProductId = prod.Id,
                            MovementType = BarStockMovementType.TransferToFrontBar,
                            DeltaMainStoreUnits = -line.BaseUnits,
                            DeltaFrontBarUnits = line.BaseUnits,
                            BalanceMainStoreAfter = prod.MainStoreUnits,
                            BalanceFrontBarAfter = prod.FrontBarUnits,
                            UnitCostTzs = prod.CostPriceTzs,
                            PerformedByUserId = actor.Id,
                            ReferenceCode = number,
                            ReferenceEntityId = input.RequestId,
                            Notes = $"Transfer {fromLoc.Name} → {toLoc.Name}" +
                                (string.IsNullOrWhiteSpace(input.ReceivedByName) ? "" : $" ({input.ReceivedByName.Trim()})"),
                            CreatedAt = eventTime
                        });
                        _db.BarRestockTransfers.Add(new BarRestockTransfer
                        {
                            BusinessUnitId = unit,
                            TransferCode = number,
                            BarStationId = toLoc.StationId.Value,
                            BarProductId = prod.Id,
                            RequestedUnits = line.BaseUnits,
                            IssuedUnits = line.BaseUnits,
                            Status = BarRestockStatus.Received,
                            RequestedByUserId = actor.Id,
                            RequestedByName = actor.FullName,
                            DispatchedByUserId = actor.Id,
                            DispatchedByName = actor.FullName,
                            ReceivedByName = string.IsNullOrWhiteSpace(input.ReceivedByName) ? toLoc.Name : input.ReceivedByName.Trim(),
                            SourceLocationName = fromLoc.Name,
                            DestinationLocationName = toLoc.Name,
                            UnitCostTzs = prod.CostPriceTzs,
                            RequestedValueTzs = line.TotalCostTzs,
                            IssuedValueTzs = line.TotalCostTzs,
                            ReferenceNumber = string.IsNullOrWhiteSpace(input.Reference) ? number : input.Reference.Trim(),
                            ClientRequestId = $"{input.RequestId:N}-{prod.Id:N}",
                            CreatedAt = eventTime,
                            DispatchedAt = eventTime,
                            ReceivedAt = eventTime
                        });
                    }

                    var transfer = new StoreTransfer
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Number = number,
                        FromLocationId = fromLoc.Id,
                        FromLocationName = fromLoc.Name,
                        ToLocationId = toLoc.Id,
                        ToLocationName = toLoc.Name,
                        Date = date,
                        Reference = string.IsNullOrWhiteSpace(input.Reference) ? null : input.Reference.Trim(),
                        ReceivedByName = string.IsNullOrWhiteSpace(input.ReceivedByName) ? null : input.ReceivedByName.Trim(),
                        Lines = lines,
                        TotalBaseUnits = lines.Sum(l => l.BaseUnits),
                        TotalValueTzs = lines.Sum(l => l.TotalCostTzs),
                        Status = "Posted",
                        CreatedBy = actor.Id,
                        CreatedByName = actor.FullName,
                        CreatedAt = eventTime
                    };
                    state.Transfers.Add(transfer);
                    if (input.DraftId.HasValue)
                        state.Drafts.RemoveAll(d => d.Id == input.DraftId.Value && (d.CreatedBy == actor.Id || StorekeeperManager(actor)));
                    auditSummary = $"{number} ({fromLoc.Name} → {toLoc.Name})";
                    result = new { success = true, transfer };
                    break;
                }

                case "SubmitStockCount":
                {
                    if (input.CountLines == null || input.CountLines.Count is < 1 or > 500)
                        return BadRequest(new { error = "Add at least one counted product." });
                    var loc = ResolveLocation(input.LocationId ?? StorekeeperRules.MainStoreId);
                    var countLines = new List<StoreCountLine>();
                    foreach (var cl in input.CountLines)
                    {
                        if (!productMap.TryGetValue(cl.ProductId, out var p))
                            return BadRequest(new { error = "Selected product was not found." });
                        if (cl.CountedQty < 0)
                            return BadRequest(new { error = $"Counted quantity for {p.Name} cannot be negative." });
                        var sysQty = await CurrentLocationQty(p.Id, loc.Id, loc.StationId);
                        var diff = cl.CountedQty - sysQty;
                        countLines.Add(new StoreCountLine
                        {
                            ProductId = p.Id,
                            ProductCode = p.Code,
                            ProductName = p.Name,
                            BaseUnit = StorekeeperRules.BaseUnitDisplay(p.UnitType),
                            SystemQty = sysQty,
                            CountedQty = cl.CountedQty,
                            Difference = diff,
                            UnitCostTzs = p.CostPriceTzs,
                            VarianceValueTzs = decimal.Round(diff * p.CostPriceTzs, 2)
                        });
                    }
                    var hasVariance = countLines.Any(l => l.Difference != 0);
                    var reason = (input.Reason ?? "").Trim();
                    if (hasVariance && reason.Length is < 2 or > 500)
                        return BadRequest(new { error = "Weka maelezo ya tofauti ya stock count / Enter an explanation for the stock count difference." });
                    if (string.IsNullOrWhiteSpace(reason)) reason = "Stock count matches system balance.";
                    var date = StorekeeperRules.NormalizeDate(input.Date, eventTime);
                    var number = $"CNT-{date.Replace("-", "")}-{state.StockCounts.Count + 1:D3}";
                    var count = new StoreStockCount
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Number = number,
                        LocationId = loc.Id,
                        LocationName = loc.Name,
                        Date = date,
                        Lines = countLines,
                        TotalShortageUnits = countLines.Where(l => l.Difference < 0).Sum(l => Math.Abs(l.Difference)),
                        TotalExcessUnits = countLines.Where(l => l.Difference > 0).Sum(l => l.Difference),
                        NetVarianceValueTzs = countLines.Sum(l => l.VarianceValueTzs),
                        Reason = reason,
                        Status = "Pending",
                        SubmittedBy = actor.Id,
                        SubmittedByName = actor.FullName,
                        SubmittedAt = eventTime
                    };
                    state.StockCounts.Add(count);
                    var approval = new StoreApproval
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Type = "StockCount",
                        DocumentNumber = number,
                        Summary = $"{loc.Name} · {countLines.Count} bidhaa (Shortage: {count.TotalShortageUnits}, Excess: {count.TotalExcessUnits})",
                        LocationName = loc.Name,
                        TotalValueTzs = count.NetVarianceValueTzs,
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime,
                        ResourceId = count.Id,
                        Reason = reason,
                        Status = "Pending"
                    };
                    state.Approvals.Add(approval);
                    auditSummary = $"{number} ({loc.Name})";
                    result = new { success = true, stockCount = count, approval };
                    break;
                }

                case "SubmitDamage":
                {
                    if (!input.ProductId.HasValue || !productMap.TryGetValue(input.ProductId.Value, out var prod))
                        return BadRequest(new { error = "Select the damaged product." });
                    if (input.Quantity <= 0)
                        return BadRequest(new { error = "Enter a positive damaged quantity." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length is < 2 or > 500)
                        return BadRequest(new { error = "Weka sababu ya uharibifu / Enter a reason for the damage or wastage." });
                    var loc = ResolveLocation(input.LocationId ?? StorekeeperRules.MainStoreId);
                    var sysQty = await CurrentLocationQty(prod.Id, loc.Id, loc.StationId);
                    if (input.Quantity > sysQty)
                        return Conflict(new { error = $"Quantity iliyoharibika ({input.Quantity}) inazidi stock iliyopo ({sysQty})." });

                    var date = StorekeeperRules.NormalizeDate(input.Date, eventTime);
                    var number = $"DMG-{date.Replace("-", "")}-{state.Damages.Count + 1:D3}";
                    var category = StorekeeperRules.DamageCategory(input.Category);
                    var damage = new StoreDamage
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Number = number,
                        LocationId = loc.Id,
                        LocationName = loc.Name,
                        ProductId = prod.Id,
                        ProductCode = prod.Code,
                        ProductName = prod.Name,
                        BaseUnit = StorekeeperRules.BaseUnitDisplay(prod.UnitType),
                        Quantity = input.Quantity,
                        SystemQtyAtSubmit = sysQty,
                        UnitCostTzs = prod.CostPriceTzs,
                        TotalLossTzs = decimal.Round(input.Quantity * prod.CostPriceTzs, 2),
                        Category = category,
                        Reason = reason,
                        Status = "Pending",
                        SubmittedBy = actor.Id,
                        SubmittedByName = actor.FullName,
                        SubmittedAt = eventTime
                    };
                    state.Damages.Add(damage);
                    var approval = new StoreApproval
                    {
                        Id = input.RequestId,
                        ClientRequestId = input.RequestId,
                        Type = "Damage",
                        DocumentNumber = number,
                        Summary = $"{prod.Name} · -{damage.Quantity} {damage.BaseUnit} ({category})",
                        LocationName = loc.Name,
                        TotalValueTzs = damage.TotalLossTzs,
                        RequestedBy = actor.Id,
                        RequestedByName = actor.FullName,
                        CreatedAt = eventTime,
                        ResourceId = damage.Id,
                        Reason = reason,
                        Status = "Pending"
                    };
                    state.Approvals.Add(approval);
                    auditSummary = $"{number} ({prod.Name} -{damage.Quantity})";
                    result = new { success = true, damage, approval };
                    break;
                }

                case "Decide":
                {
                    if (!StorekeeperManager(actor)) return Forbid();
                    var approval = state.Approvals.SingleOrDefault(a => a.Id == input.ResourceId || a.ResourceId == input.ResourceId);
                    if (approval == null) return NotFound();
                    if (approval.RequestedBy == actor.Id) return Forbid();
                    if (approval.Status != "Pending") return Conflict(new { error = "This submission has already been decided." });
                    if (string.IsNullOrWhiteSpace(input.Decision))
                        return BadRequest(new { error = "Enter the manager decision reason." });
                    if (!verifiedOfflineGrant)
                    {
                        await ConfirmAsync(unit, input.Pin, "STOREKEEPER_APPROVAL", approval.Id,
                            UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations);
                    }
                    var decisionText = input.Decision.Trim();
                    if (input.Approve)
                    {
                        await ApplyStorekeeperApproval(unit, approval, state, productMap, ResolveLocation, GetOrCreateBalance, actor, eventTime, ct);
                    }
                    approval.Status = input.Approve ? "Approved" : "Rejected";
                    approval.DecidedBy = actor.Id;
                    approval.DecidedByName = actor.FullName;
                    approval.DecidedAt = eventTime;
                    approval.Decision = decisionText;

                    // Mirror status onto the source document
                    if (approval.Type == "Receiving")
                    {
                        var rcv = state.Receivings.Single(r => r.Id == approval.ResourceId);
                        rcv.Status = approval.Status; rcv.DecidedBy = actor.Id; rcv.DecidedByName = actor.FullName;
                        rcv.DecidedAt = eventTime; rcv.Decision = decisionText;
                    }
                    else if (approval.Type == "StockCount")
                    {
                        var cnt = state.StockCounts.Single(c => c.Id == approval.ResourceId);
                        cnt.Status = approval.Status; cnt.DecidedBy = actor.Id; cnt.DecidedByName = actor.FullName;
                        cnt.DecidedAt = eventTime; cnt.Decision = decisionText;
                    }
                    else if (approval.Type == "Damage")
                    {
                        var dmg = state.Damages.Single(d => d.Id == approval.ResourceId);
                        dmg.Status = approval.Status; dmg.DecidedBy = actor.Id; dmg.DecidedByName = actor.FullName;
                        dmg.DecidedAt = eventTime; dmg.Decision = decisionText;
                    }
                    else if (approval.Type is "DeleteProduct" or "DeleteCategory")
                    {
                        var del = state.DeletionRequests.Single(d => d.Id == approval.ResourceId);
                        del.Status = approval.Status; del.DecidedBy = actor.Id; del.DecidedByName = actor.FullName;
                        del.DecidedAt = eventTime; del.Decision = decisionText;
                    }
                    auditSummary = $"{approval.Status} {approval.DocumentNumber}";
                    result = new { success = true, approval };
                    break;
                }

                default:
                    return BadRequest(new { error = "Unknown storekeeper operation." });
            }
        }
        catch (InvalidOperationException ex)
        {
            return BadRequest(new { error = ex.Message });
        }

        state.AppliedCommands.Add(input.RequestId);
        await StorekeeperSave(row, state, actor, input.Operation, input.RequestId, ct, eventTime, auditSummary);
        _db.SystemSettings.Add(new SystemSetting
        {
            BusinessUnitId = unit,
            Category = "BarStorekeeperCommand",
            Key = marker,
            Value = JsonSerializer.Serialize(result),
            UpdatedByUserId = actor.Id,
            DataType = "Json"
        });
        await _db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Ok(result);
    }

    private async Task ApplyStorekeeperApproval(
        Guid unit,
        StoreApproval approval,
        StorekeeperWorkflow state,
        Dictionary<Guid, BarProduct> productMap,
        Func<string?, bool, (string Id, string Name, Guid? StationId)> resolveLocation,
        Func<Guid, Guid, Task<StationStockBalance>> getOrCreateBalance,
        EmployeeUser actor,
        DateTime eventTime,
        CancellationToken ct)
    {
        switch (approval.Type)
        {
            case "Receiving":
            {
                var rcv = state.Receivings.Single(r => r.Id == approval.ResourceId);
                var loc = resolveLocation(rcv.LocationId, true);
                foreach (var line in rcv.Lines)
                {
                    if (!productMap.TryGetValue(line.ProductId, out var prod))
                        throw new InvalidOperationException($"Product {line.ProductName} is no longer active.");
                    if (line.CostPerBaseUnitTzs > 0 && prod.CostPriceTzs != line.CostPerBaseUnitTzs)
                    {
                        if (prod.CostPriceTzs > 0)
                        {
                            state.PriceChanges.Add(new StorePriceChange(
                                Guid.NewGuid(), prod.Id, prod.Code, prod.Name,
                                prod.CostPriceTzs, line.CostPerBaseUnitTzs,
                                rcv.SupplierName, rcv.Number, eventTime));
                        }
                        prod.CostPriceTzs = line.CostPerBaseUnitTzs;
                    }
                    int deltaMain = 0, deltaFront = 0;
                    if (loc.StationId == null)
                    {
                        prod.ReceiveStockToMainStore(line.BaseUnits);
                        deltaMain = line.BaseUnits;
                    }
                    else
                    {
                        prod.ReceiveToFrontBar(line.BaseUnits);
                        var bal = await getOrCreateBalance(loc.StationId.Value, prod.Id);
                        bal.SealedUnits += line.BaseUnits;
                        bal.UpdatedAt = eventTime;
                        deltaFront = line.BaseUnits;
                    }
                    _db.BarStockMovements.Add(new BarStockMovement
                    {
                        BusinessUnitId = unit,
                        BarProductId = prod.Id,
                        MovementType = BarStockMovementType.PurchaseReceive,
                        DeltaMainStoreUnits = deltaMain,
                        DeltaFrontBarUnits = deltaFront,
                        BalanceMainStoreAfter = prod.MainStoreUnits,
                        BalanceFrontBarAfter = prod.FrontBarUnits,
                        UnitCostTzs = line.CostPerBaseUnitTzs,
                        PerformedByUserId = actor.Id,
                        ReferenceCode = rcv.Number,
                        ReferenceEntityId = rcv.Id,
                        Notes = $"Received from {rcv.SupplierName} → {loc.Name}",
                        CreatedAt = eventTime
                    });
                    _db.BarGrnReceipts.Add(new BarGrnReceipt
                    {
                        BusinessUnitId = unit,
                        GrnNumber = rcv.Number,
                        BarProductId = prod.Id,
                        SupplierName = rcv.SupplierName,
                        SupplierInvoiceRef = rcv.Reference,
                        CratesReceived = line.PackFactor > 1 ? line.Quantity : 0,
                        LooseUnitsReceived = line.PackFactor > 1 ? 0 : line.BaseUnits,
                        TotalUnits = line.BaseUnits,
                        UnitCostTzs = line.CostPerBaseUnitTzs,
                        TotalCostTzs = line.TotalCostTzs,
                        Status = BarGrnStatus.Approved,
                        SubmittedByUserId = rcv.SubmittedBy,
                        SubmittedByName = rcv.SubmittedByName,
                        ApprovedByUserId = actor.Id,
                        ApprovedByName = actor.FullName,
                        ReceivingLocationName = loc.Name,
                        ReferenceNumber = rcv.Reference,
                        PackSize = line.PackFactor,
                        PiecesCount = line.BaseUnits,
                        PreparedByName = rcv.SubmittedByName,
                        CheckedByName = actor.FullName,
                        ClientRequestId = $"{rcv.Id:N}-{prod.Id:N}",
                        CreatedAt = rcv.SubmittedAt,
                        ApprovedAt = eventTime
                    });
                    if (!string.IsNullOrWhiteSpace(line.ExpiryDate))
                    {
                        state.ExpiryBatches.Add(new StoreExpiryBatch(
                            Guid.NewGuid(), prod.Id, prod.Code, prod.Name, line.BaseUnit,
                            loc.Id, loc.Name, line.BaseUnits, line.ExpiryDate!,
                            rcv.SupplierName, rcv.Number, eventTime));
                    }
                }
                break;
            }

            case "StockCount":
            {
                var cnt = state.StockCounts.Single(c => c.Id == approval.ResourceId);
                var loc = resolveLocation(cnt.LocationId, true);
                foreach (var line in cnt.Lines.Where(l => l.Difference != 0))
                {
                    if (!productMap.TryGetValue(line.ProductId, out var prod))
                        throw new InvalidOperationException($"Product {line.ProductName} is no longer active.");
                    int deltaMain = 0, deltaFront = 0;
                    if (loc.StationId == null)
                    {
                        var next = prod.MainStoreUnits + line.Difference;
                        if (next < 0)
                            throw new InvalidOperationException($"Stock balance changed for {prod.Name}; reject and recount.");
                        prod.MainStoreUnits = next;
                        prod.UpdatedAt = eventTime;
                        deltaMain = line.Difference;
                    }
                    else
                    {
                        var bal = await getOrCreateBalance(loc.StationId.Value, prod.Id);
                        bal.SealedUnits += line.Difference;
                        bal.UpdatedAt = eventTime;
                        prod.FrontBarUnits = Math.Max(0, prod.FrontBarUnits + line.Difference);
                        prod.UpdatedAt = eventTime;
                        deltaFront = line.Difference;
                    }
                    _db.BarStockMovements.Add(new BarStockMovement
                    {
                        BusinessUnitId = unit,
                        BarProductId = prod.Id,
                        MovementType = BarStockMovementType.BlindAuditVariance,
                        DeltaMainStoreUnits = deltaMain,
                        DeltaFrontBarUnits = deltaFront,
                        BalanceMainStoreAfter = prod.MainStoreUnits,
                        BalanceFrontBarAfter = prod.FrontBarUnits,
                        UnitCostTzs = prod.CostPriceTzs,
                        PerformedByUserId = actor.Id,
                        ReferenceCode = cnt.Number,
                        ReferenceEntityId = cnt.Id,
                        Notes = $"Stock count ({loc.Name}): {cnt.Reason}",
                        CreatedAt = eventTime
                    });
                }
                break;
            }

            case "Damage":
            {
                var dmg = state.Damages.Single(d => d.Id == approval.ResourceId);
                var loc = resolveLocation(dmg.LocationId, true);
                if (!productMap.TryGetValue(dmg.ProductId, out var prod))
                    throw new InvalidOperationException($"Product {dmg.ProductName} is no longer active.");
                int deltaMain = 0, deltaFront = 0;
                if (loc.StationId == null)
                {
                    if (prod.MainStoreUnits < dmg.Quantity)
                        throw new InvalidOperationException($"Insufficient Stoo kuu stock for {prod.Name}. Reject and re-check.");
                    prod.MainStoreUnits -= dmg.Quantity;
                    prod.UpdatedAt = eventTime;
                    deltaMain = -dmg.Quantity;
                }
                else
                {
                    var bal = await getOrCreateBalance(loc.StationId.Value, prod.Id);
                    if (bal.SealedUnits < dmg.Quantity)
                        throw new InvalidOperationException($"Insufficient {loc.Name} stock for {prod.Name}. Reject and re-check.");
                    bal.SealedUnits -= dmg.Quantity;
                    bal.UpdatedAt = eventTime;
                    prod.FrontBarUnits = Math.Max(0, prod.FrontBarUnits - dmg.Quantity);
                    prod.UpdatedAt = eventTime;
                    deltaFront = -dmg.Quantity;
                }
                _db.BarStockMovements.Add(new BarStockMovement
                {
                    BusinessUnitId = unit,
                    BarProductId = prod.Id,
                    MovementType = loc.StationId == null ? BarStockMovementType.MainStoreSpoilage : BarStockMovementType.WastageOrBreakage,
                    DeltaMainStoreUnits = deltaMain,
                    DeltaFrontBarUnits = deltaFront,
                    BalanceMainStoreAfter = prod.MainStoreUnits,
                    BalanceFrontBarAfter = prod.FrontBarUnits,
                    UnitCostTzs = prod.CostPriceTzs,
                    PerformedByUserId = actor.Id,
                    ReferenceCode = dmg.Number,
                    ReferenceEntityId = dmg.Id,
                    Notes = $"{dmg.Category} ({loc.Name}): {dmg.Reason}",
                    CreatedAt = eventTime
                });
                _db.BarBreakageRecords.Add(new BarBreakageRecord
                {
                    BusinessUnitId = unit,
                    BreakageCode = dmg.Number,
                    BarStationId = loc.StationId,
                    LocationName = loc.Name,
                    BarProductId = prod.Id,
                    Quantity = dmg.Quantity,
                    CostImpactTzs = dmg.TotalLossTzs,
                    Reason = $"{dmg.Category}: {dmg.Reason}",
                    Status = BarBreakageStatus.Approved,
                    ReportedByUserId = dmg.SubmittedBy,
                    ReportedByName = dmg.SubmittedByName,
                    ApprovedByUserId = actor.Id,
                    ApprovedByName = actor.FullName,
                    CreatedAt = dmg.SubmittedAt,
                    ApprovedAt = eventTime
                });
                break;
            }

            case "DeleteProduct":
            {
                var del = state.DeletionRequests.Single(d => d.Id == approval.ResourceId);
                if (del.TargetProductId.HasValue && productMap.TryGetValue(del.TargetProductId.Value, out var prod))
                {
                    // Soft-deactivate so product leaves new use while ALL stock & sales history stays intact.
                    prod.IsActive = false;
                    prod.UpdatedAt = eventTime;
                }
                break;
            }

            case "DeleteCategory":
            {
                var del = state.DeletionRequests.Single(d => d.Id == approval.ResourceId);
                var oldName = del.TargetCategoryName ?? del.TargetName;
                var newName = del.ReassignToCategoryName;
                var affectedProducts = productMap.Values
                    .Where(p => p.Category.Equals(oldName, StringComparison.OrdinalIgnoreCase))
                    .ToList();
                if (affectedProducts.Count > 0)
                {
                    if (string.IsNullOrWhiteSpace(newName))
                        throw new InvalidOperationException("Category still has products; a destination category is required.");
                    foreach (var p in affectedProducts)
                    {
                        p.Category = newName;
                        p.UpdatedAt = eventTime;
                    }
                }
                var cat = state.Categories.FirstOrDefault(c => c.Name.Equals(oldName, StringComparison.OrdinalIgnoreCase));
                if (cat != null) cat.IsActive = false;
                else state.Categories.Add(new StoreCategory { Name = oldName, IsActive = false, CreatedAt = eventTime });
                break;
            }
        }
        await _db.SaveChangesAsync(ct);
    }
}
