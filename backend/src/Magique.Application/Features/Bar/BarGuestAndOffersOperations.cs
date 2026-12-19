using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Bar;

// ─── DTOs (BAR-ONLY GUEST CRM, OFFERS & PUBLIC QR HUB — ZERO INVOICE COUPLING) ─

public record BarGuestProfileDto(
    Guid Id,
    Guid BusinessUnitId,
    string FullName,
    string PhoneNumber,
    string? Email,
    int? BirthdayMonth,
    int? BirthdayDay,
    bool MarketingOptIn,
    int StampCount,
    int TotalVisits,
    decimal TotalSpentTzs,
    string? FavoriteCategory,
    DateTime? LastVisitAtUtc,
    string? Notes,
    DateTime CreatedAt
);

public record BarOfferVoucherDto(
    Guid Id,
    Guid BusinessUnitId,
    Guid? BarGuestProfileId,
    string? GuestName,
    string VoucherCode,
    string Title,
    string DiscountType,
    decimal DiscountValue,
    bool IsRedeemed,
    DateTime? RedeemedAtUtc,
    Guid? RedeemedOrderId,
    DateTime? ExpiresAtUtc,
    DateTime CreatedAt
);

public record GuestMenuProductDto(
    Guid Id,
    string Name,
    string Category,
    decimal PriceTzs,
    decimal? TotSellingPriceTzs,
    bool AllowTotSale,
    bool IsInStock,
    bool IsPopularQuickPick,
    string? ImageUrl,
    string? AllergenTags
);

public record GuestBillItemDto(
    string ItemName,
    int Quantity,
    decimal UnitPriceTzs,
    decimal LineTotalTzs
);

public record GuestBillDto(
    Guid OrderId,
    string OrderNumber,
    string TableOrTabLabel,
    string PaymentMode,
    string PaymentStatus,
    decimal TotalAmountTzs,
    decimal DiscountTzs,
    decimal PaidAmountTzs,
    decimal BalanceDueTzs,
    DateTime CreatedAt,
    List<GuestBillItemDto> Items,
    string? ReceiptNumber = null
);

public record GuestAvailableTableDto(
    Guid Id,
    string Label,
    string ZoneName
);

public record GuestHubResponseDto(
    Guid BusinessUnitId,
    string VenueDisplayName,
    string? TableLabel,
    string? ZoneName,
    string PaymentMode,
    bool AllowGuestOrdering,
    string? WifiSsid,
    string? WifiPassword,
    string? LipaNambaCode,
    string? LipaNambaName,
    string? GoogleReviewUrl,
    int LoyaltyTargetStamps,
    string LoyaltyRewardTitle,
    List<GuestMenuProductDto> Menu,
    List<GuestBillDto> TableActiveBills,
    List<GuestAvailableTableDto>? AvailableTables = null
);

public record GuestLoyaltyResultDto(
    BarGuestProfileDto Guest,
    int TargetStamps,
    string RewardTitle,
    List<BarOfferVoucherDto> ActiveVouchers
);

internal static class BarGuestPhoneHelper
{
    public static string Normalize(string raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return string.Empty;
        return new string(raw.Trim().Where(c => char.IsDigit(c) || c == '+').ToArray());
    }
}

internal static class GuestQrTokenResolver
{
    public static async Task<(Guid BusinessUnitId, VenueTable? Table, VenueZone? Zone, BarVenueGuestConfig Config)> ResolveAsync(
        IMagiqueDbContext db,
        string qrToken,
        CancellationToken ct)
    {
        var token = (qrToken ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(token))
            throw new KeyNotFoundException("Invalid QR token.");

        var table = await db.VenueTables
            .Include(t => t.VenueZone)
            .FirstOrDefaultAsync(t => t.IsActive && t.QrToken.ToUpper() == token.ToUpper(), ct);

        if (table != null)
        {
            var cfg = await db.BarVenueGuestConfigs.FirstOrDefaultAsync(c => c.BusinessUnitId == table.BusinessUnitId, ct);
            if (cfg == null)
            {
                var bu = await db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == table.BusinessUnitId, ct);
                cfg = new BarVenueGuestConfig
                {
                    BusinessUnitId = table.BusinessUnitId,
                    VenueDisplayName = bu?.Name ?? "Magique Lounge"
                };
                await db.BarVenueGuestConfigs.AddAsync(cfg, ct);
                await db.SaveChangesAsync(ct);
            }
            return (table.BusinessUnitId, table, table.VenueZone, cfg);
        }

        var venueCfg = await db.BarVenueGuestConfigs
            .FirstOrDefaultAsync(c => c.VenueQrToken.ToUpper() == token.ToUpper(), ct)
            ?? throw new KeyNotFoundException("QR code not recognized for any active lounge or table.");

        return (venueCfg.BusinessUnitId, null, null, venueCfg);
    }
}

// ─── 1. MANAGER: VENUE GUEST CONFIG ──────────────────────────────────────────

public record GetBarVenueGuestConfigQuery(Guid BusinessUnitId) : IRequest<BarVenueGuestConfigDto>;

public class GetBarVenueGuestConfigQueryHandler : IRequestHandler<GetBarVenueGuestConfigQuery, BarVenueGuestConfigDto>
{
    private readonly IMagiqueDbContext _db;
    public GetBarVenueGuestConfigQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarVenueGuestConfigDto> Handle(GetBarVenueGuestConfigQuery request, CancellationToken ct)
    {
        var cfg = await _db.BarVenueGuestConfigs.FirstOrDefaultAsync(c => c.BusinessUnitId == request.BusinessUnitId, ct);
        if (cfg == null)
        {
            var bu = await _db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, ct)
                ?? throw new KeyNotFoundException("Business Unit not found.");
            cfg = new BarVenueGuestConfig
            {
                BusinessUnitId = request.BusinessUnitId,
                VenueDisplayName = bu.Name
            };
            await _db.BarVenueGuestConfigs.AddAsync(cfg, ct);
            await _db.SaveChangesAsync(ct);
        }

        return new BarVenueGuestConfigDto(
            cfg.Id, cfg.BusinessUnitId, cfg.VenueDisplayName, cfg.VenueQrToken,
            cfg.WifiSsid, cfg.WifiPassword, cfg.LipaNambaCode, cfg.LipaNambaName,
            cfg.GoogleReviewUrl, cfg.LoyaltyTargetStamps, cfg.LoyaltyRewardTitle, cfg.AllowGuestOrdering);
    }
}

public record UpsertBarVenueGuestConfigCommand(
    Guid BusinessUnitId,
    string VenueDisplayName,
    string? WifiSsid,
    string? WifiPassword,
    string? LipaNambaCode,
    string? LipaNambaName,
    string? GoogleReviewUrl,
    int LoyaltyTargetStamps,
    string LoyaltyRewardTitle,
    bool AllowGuestOrdering
) : IRequest<BarVenueGuestConfigDto>;

public class UpsertBarVenueGuestConfigCommandHandler : IRequestHandler<UpsertBarVenueGuestConfigCommand, BarVenueGuestConfigDto>
{
    private readonly IMagiqueDbContext _db;
    public UpsertBarVenueGuestConfigCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarVenueGuestConfigDto> Handle(UpsertBarVenueGuestConfigCommand request, CancellationToken ct)
    {
        var cfg = await _db.BarVenueGuestConfigs.FirstOrDefaultAsync(c => c.BusinessUnitId == request.BusinessUnitId, ct);
        if (cfg == null)
        {
            cfg = new BarVenueGuestConfig { BusinessUnitId = request.BusinessUnitId };
            await _db.BarVenueGuestConfigs.AddAsync(cfg, ct);
        }

        cfg.VenueDisplayName = string.IsNullOrWhiteSpace(request.VenueDisplayName) ? cfg.VenueDisplayName : request.VenueDisplayName.Trim();
        cfg.WifiSsid = string.IsNullOrWhiteSpace(request.WifiSsid) ? null : request.WifiSsid.Trim();
        cfg.WifiPassword = string.IsNullOrWhiteSpace(request.WifiPassword) ? null : request.WifiPassword.Trim();
        cfg.LipaNambaCode = string.IsNullOrWhiteSpace(request.LipaNambaCode) ? null : request.LipaNambaCode.Trim();
        cfg.LipaNambaName = string.IsNullOrWhiteSpace(request.LipaNambaName) ? null : request.LipaNambaName.Trim();
        cfg.GoogleReviewUrl = string.IsNullOrWhiteSpace(request.GoogleReviewUrl) ? null : request.GoogleReviewUrl.Trim();
        cfg.LoyaltyTargetStamps = Math.Clamp(request.LoyaltyTargetStamps, 3, 30);
        cfg.LoyaltyRewardTitle = string.IsNullOrWhiteSpace(request.LoyaltyRewardTitle) ? "Free House Drink" : request.LoyaltyRewardTitle.Trim();
        cfg.AllowGuestOrdering = request.AllowGuestOrdering;
        cfg.UpdatedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync(ct);

        return new BarVenueGuestConfigDto(
            cfg.Id, cfg.BusinessUnitId, cfg.VenueDisplayName, cfg.VenueQrToken,
            cfg.WifiSsid, cfg.WifiPassword, cfg.LipaNambaCode, cfg.LipaNambaName,
            cfg.GoogleReviewUrl, cfg.LoyaltyTargetStamps, cfg.LoyaltyRewardTitle, cfg.AllowGuestOrdering);
    }
}

// ─── 2. BAR GUEST DATABASE & TARGETING ───────────────────────────────────────

public record GetBarGuestsQuery(
    Guid BusinessUnitId,
    string? Search = null,
    int? BirthdayMonth = null,
    int? InactiveDays = null,
    string? FavoriteCategory = null,
    bool OptInOnly = false
) : IRequest<List<BarGuestProfileDto>>;

public class GetBarGuestsQueryHandler : IRequestHandler<GetBarGuestsQuery, List<BarGuestProfileDto>>
{
    private readonly IMagiqueDbContext _db;
    public GetBarGuestsQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<BarGuestProfileDto>> Handle(GetBarGuestsQuery request, CancellationToken ct)
    {
        var q = _db.BarGuestProfiles.AsNoTracking()
            .Where(g => g.BusinessUnitId == request.BusinessUnitId);

        if (request.OptInOnly) q = q.Where(g => g.MarketingOptIn);
        if (request.BirthdayMonth.HasValue) q = q.Where(g => g.BirthdayMonth == request.BirthdayMonth.Value);
        if (!string.IsNullOrWhiteSpace(request.FavoriteCategory))
        {
            var cat = request.FavoriteCategory.Trim().ToLower();
            q = q.Where(g => g.FavoriteCategory != null && g.FavoriteCategory.ToLower() == cat);
        }
        if (request.InactiveDays.HasValue && request.InactiveDays.Value > 0)
        {
            var cutoff = DateTime.UtcNow.AddDays(-request.InactiveDays.Value);
            q = q.Where(g => g.LastVisitAtUtc == null || g.LastVisitAtUtc <= cutoff);
        }
        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var s = request.Search.Trim().ToLower();
            q = q.Where(g => g.FullName.ToLower().Contains(s) || g.PhoneNumber.ToLower().Contains(s));
        }

        return await q
            .OrderByDescending(g => g.TotalSpentTzs)
            .ThenByDescending(g => g.LastVisitAtUtc)
            .Take(200)
            .Select(g => new BarGuestProfileDto(
                g.Id, g.BusinessUnitId, g.FullName, g.PhoneNumber, g.Email,
                g.BirthdayMonth, g.BirthdayDay, g.MarketingOptIn,
                g.StampCount, g.TotalVisits, g.TotalSpentTzs, g.FavoriteCategory,
                g.LastVisitAtUtc, g.Notes, g.CreatedAt))
            .ToListAsync(ct);
    }
}

public record UpsertBarGuestCommand(
    Guid BusinessUnitId,
    string FullName,
    string PhoneNumber,
    string? Email,
    int? BirthdayMonth,
    int? BirthdayDay,
    bool MarketingOptIn,
    string? Notes = null,
    Guid? AttachToOrderId = null
) : IRequest<BarGuestProfileDto>;

public class UpsertBarGuestCommandHandler : IRequestHandler<UpsertBarGuestCommand, BarGuestProfileDto>
{
    private readonly IMagiqueDbContext _db;
    public UpsertBarGuestCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarGuestProfileDto> Handle(UpsertBarGuestCommand request, CancellationToken ct)
    {
        var phone = BarGuestPhoneHelper.Normalize(request.PhoneNumber);
        if (phone.Length < 6)
            throw new ArgumentException("Valid phone number is required.");

        var guest = await _db.BarGuestProfiles.FirstOrDefaultAsync(
            g => g.BusinessUnitId == request.BusinessUnitId && g.PhoneNumber == phone, ct);

        if (guest == null)
        {
            guest = new BarGuestProfile
            {
                BusinessUnitId = request.BusinessUnitId,
                FullName = string.IsNullOrWhiteSpace(request.FullName) ? phone : request.FullName.Trim(),
                PhoneNumber = phone,
                Email = string.IsNullOrWhiteSpace(request.Email) ? null : request.Email.Trim(),
                BirthdayMonth = request.BirthdayMonth,
                BirthdayDay = request.BirthdayDay,
                MarketingOptIn = request.MarketingOptIn,
                Notes = string.IsNullOrWhiteSpace(request.Notes) ? null : request.Notes.Trim()
            };
            await _db.BarGuestProfiles.AddAsync(guest, ct);
        }
        else
        {
            if (!string.IsNullOrWhiteSpace(request.FullName)) guest.FullName = request.FullName.Trim();
            if (!string.IsNullOrWhiteSpace(request.Email)) guest.Email = request.Email.Trim();
            if (request.BirthdayMonth.HasValue) guest.BirthdayMonth = request.BirthdayMonth;
            if (request.BirthdayDay.HasValue) guest.BirthdayDay = request.BirthdayDay;
            guest.MarketingOptIn = request.MarketingOptIn;
            if (!string.IsNullOrWhiteSpace(request.Notes)) guest.Notes = request.Notes.Trim();
            guest.UpdatedAt = DateTime.UtcNow;
        }

        if (request.AttachToOrderId.HasValue)
        {
            var order = await _db.BarOrders.FirstOrDefaultAsync(
                o => o.Id == request.AttachToOrderId.Value && o.BusinessUnitId == request.BusinessUnitId, ct);
            if (order != null)
            {
                order.BarGuestProfileId = guest.Id;
                order.UpdatedAt = DateTime.UtcNow;
            }
        }

        await _db.SaveChangesAsync(ct);

        return new BarGuestProfileDto(
            guest.Id, guest.BusinessUnitId, guest.FullName, guest.PhoneNumber, guest.Email,
            guest.BirthdayMonth, guest.BirthdayDay, guest.MarketingOptIn,
            guest.StampCount, guest.TotalVisits, guest.TotalSpentTzs, guest.FavoriteCategory,
            guest.LastVisitAtUtc, guest.Notes, guest.CreatedAt);
    }
}

// ─── 3. VOUCHERS & PROMO REDEMPTION ──────────────────────────────────────────

public record GetBarOfferVouchersQuery(Guid BusinessUnitId) : IRequest<List<BarOfferVoucherDto>>;

public class GetBarOfferVouchersQueryHandler : IRequestHandler<GetBarOfferVouchersQuery, List<BarOfferVoucherDto>>
{
    private readonly IMagiqueDbContext _db;
    public GetBarOfferVouchersQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<BarOfferVoucherDto>> Handle(GetBarOfferVouchersQuery request, CancellationToken ct)
    {
        return await _db.BarOfferVouchers.AsNoTracking()
            .Include(v => v.BarGuestProfile)
            .Where(v => v.BusinessUnitId == request.BusinessUnitId)
            .OrderByDescending(v => v.CreatedAt)
            .Take(100)
            .Select(v => new BarOfferVoucherDto(
                v.Id, v.BusinessUnitId, v.BarGuestProfileId, v.BarGuestProfile != null ? v.BarGuestProfile.FullName : null,
                v.VoucherCode, v.Title, v.DiscountType.ToString(), v.DiscountValue,
                v.IsRedeemed, v.RedeemedAtUtc, v.RedeemedOrderId, v.ExpiresAtUtc, v.CreatedAt))
            .ToListAsync(ct);
    }
}

public record CreateBarOfferVoucherCommand(
    Guid BusinessUnitId,
    Guid? BarGuestProfileId,
    string? VoucherCode,
    string Title,
    string DiscountType,
    decimal DiscountValue,
    int ValidDays = 30
) : IRequest<BarOfferVoucherDto>;

public class CreateBarOfferVoucherCommandHandler : IRequestHandler<CreateBarOfferVoucherCommand, BarOfferVoucherDto>
{
    private readonly IMagiqueDbContext _db;
    public CreateBarOfferVoucherCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarOfferVoucherDto> Handle(CreateBarOfferVoucherCommand request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Title))
            throw new ArgumentException("Voucher title is required.");

        if (!Enum.TryParse<BarDiscountType>(request.DiscountType, true, out var dType))
            dType = BarDiscountType.FixedTzs;

        string code = string.IsNullOrWhiteSpace(request.VoucherCode)
            ? $"BAR-{Guid.NewGuid().ToString("N")[..6].ToUpperInvariant()}"
            : request.VoucherCode.Trim().ToUpperInvariant();

        bool dup = await _db.BarOfferVouchers.AnyAsync(
            v => v.BusinessUnitId == request.BusinessUnitId && v.VoucherCode == code, ct);
        if (dup) throw new InvalidOperationException($"Voucher code '{code}' already exists.");

        var voucher = new BarOfferVoucher
        {
            BusinessUnitId = request.BusinessUnitId,
            BarGuestProfileId = request.BarGuestProfileId,
            VoucherCode = code,
            Title = request.Title.Trim(),
            DiscountType = dType,
            DiscountValue = Math.Max(0m, request.DiscountValue),
            ExpiresAtUtc = request.ValidDays > 0 ? DateTime.UtcNow.AddDays(request.ValidDays) : null
        };

        await _db.BarOfferVouchers.AddAsync(voucher, ct);
        await _db.SaveChangesAsync(ct);

        string? guestName = null;
        if (voucher.BarGuestProfileId.HasValue)
        {
            guestName = await _db.BarGuestProfiles.AsNoTracking()
                .Where(g => g.Id == voucher.BarGuestProfileId.Value)
                .Select(g => g.FullName)
                .FirstOrDefaultAsync(ct);
        }

        return new BarOfferVoucherDto(
            voucher.Id, voucher.BusinessUnitId, voucher.BarGuestProfileId, guestName,
            voucher.VoucherCode, voucher.Title, voucher.DiscountType.ToString(), voucher.DiscountValue,
            voucher.IsRedeemed, voucher.RedeemedAtUtc, voucher.RedeemedOrderId, voucher.ExpiresAtUtc, voucher.CreatedAt);
    }
}

public record RedeemBarOfferVoucherCommand(
    Guid BarOrderId,
    string VoucherCode
) : IRequest<BarOrderDto>;

public class RedeemBarOfferVoucherCommandHandler : IRequestHandler<RedeemBarOfferVoucherCommand, BarOrderDto>
{
    private readonly IMagiqueDbContext _db;
    public RedeemBarOfferVoucherCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarOrderDto> Handle(RedeemBarOfferVoucherCommand request, CancellationToken ct)
    {
        var order = await _db.BarOrders
            .Include(o => o.Items)
            .Include(o => o.Tickets).ThenInclude(t => t.BarStation)
            .FirstOrDefaultAsync(o => o.Id == request.BarOrderId, ct)
            ?? throw new KeyNotFoundException("Bar order not found.");

        if (order.Status == BarOrderStatus.Voided || order.PaymentStatus == BarPaymentStatus.Paid)
            throw new InvalidOperationException("Vouchers can only be applied to active unpaid/open orders.");

        if (!string.IsNullOrWhiteSpace(order.AppliedVoucherCode))
            throw new InvalidOperationException($"Order already has voucher '{order.AppliedVoucherCode}' applied.");

        var code = (request.VoucherCode ?? string.Empty).Trim().ToUpperInvariant();
        var voucher = await _db.BarOfferVouchers.FirstOrDefaultAsync(
            v => v.BusinessUnitId == order.BusinessUnitId && v.VoucherCode == code, ct)
            ?? throw new KeyNotFoundException($"Voucher '{code}' not found.");

        if (voucher.IsRedeemed)
            throw new InvalidOperationException($"Voucher '{code}' has already been redeemed.");
        if (voucher.ExpiresAtUtc.HasValue && voucher.ExpiresAtUtc.Value < DateTime.UtcNow)
            throw new InvalidOperationException($"Voucher '{code}' has expired.");

        decimal discount = voucher.DiscountType switch
        {
            BarDiscountType.PercentOff => Math.Round(order.TotalAmountTzs * (Math.Clamp(voucher.DiscountValue, 0m, 100m) / 100m), 0),
            BarDiscountType.FixedTzs => Math.Min(order.TotalAmountTzs, voucher.DiscountValue),
            BarDiscountType.FreeDrink => Math.Min(
                order.TotalAmountTzs,
                voucher.DiscountValue > 0
                    ? voucher.DiscountValue
                    : (order.Items.Where(i => !i.IsVoided).Select(i => (decimal?)i.UnitPriceTzs).Min() ?? 0m)),
            _ => 0m
        };

        if (order.CashInTransitTzs > 0 || order.PaidAmountTzs > 0)
            throw new InvalidOperationException("Apply vouchers before collecting payment.");
        order.DiscountTzs = discount;
        order.AppliedVoucherCode = voucher.VoucherCode;
        if (voucher.BarGuestProfileId.HasValue && !order.BarGuestProfileId.HasValue)
            order.BarGuestProfileId = voucher.BarGuestProfileId;
        order.UpdatedAt = DateTime.UtcNow;

        voucher.IsRedeemed = true;
        voucher.RedeemedAtUtc = DateTime.UtcNow;
        voucher.RedeemedOrderId = order.Id;

        await _db.SaveChangesAsync(ct);

        var itemDtos = order.Items.Select(i => new BarOrderItemDto(
            i.Id, i.BarStationId,
            order.Tickets.FirstOrDefault(t => t.Id == i.BarStationTicketId)?.BarStation?.Name ?? "Counter",
            i.BarStationTicketId, i.SaleMode.ToString(), i.ItemName, i.Quantity,
            i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided)).ToList();

        var ticketDtos = order.Tickets.Select(t => new BarStationTicketDto(
            t.Id, t.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            t.BarStationId, t.BarStation?.Name ?? "Counter", t.Status.ToString(),
            t.IssuedByName, t.CreatedAt, t.IssuedAt,
            itemDtos.Where(i => i.BarStationTicketId == t.Id).ToList())).ToList();

        return new BarOrderDto(
            order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "", order.WaiterName ?? "",
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs,
            Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs),
            order.CreatedAt, itemDtos, ticketDtos,
            order.VenueTableId, order.BarGuestProfileId, order.AppliedVoucherCode, order.DiscountTzs);
    }
}

public record AcknowledgeBarGuestFeedbackCommand(Guid FeedbackId) : IRequest<BarGuestFeedbackDto>;

public class AcknowledgeBarGuestFeedbackCommandHandler : IRequestHandler<AcknowledgeBarGuestFeedbackCommand, BarGuestFeedbackDto>
{
    private readonly IMagiqueDbContext _db;
    public AcknowledgeBarGuestFeedbackCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarGuestFeedbackDto> Handle(AcknowledgeBarGuestFeedbackCommand request, CancellationToken ct)
    {
        var fb = await _db.BarGuestFeedbacks.FirstOrDefaultAsync(f => f.Id == request.FeedbackId, ct)
            ?? throw new KeyNotFoundException("Feedback not found.");
        fb.Acknowledged = true;
        await _db.SaveChangesAsync(ct);
        return new BarGuestFeedbackDto(fb.Id, fb.VenueTableId, fb.TableLabel, fb.OrderNumber, fb.Rating, fb.Comment, fb.Acknowledged, fb.CreatedAt);
    }
}

// ─── 4. PUBLIC GUEST QR / NFC TABLE HUB ─────────────────────────────────────

public record GetGuestHubQuery(string QrToken) : IRequest<GuestHubResponseDto>;

public class GetGuestHubQueryHandler : IRequestHandler<GetGuestHubQuery, GuestHubResponseDto>
{
    private readonly IMagiqueDbContext _db;
    public GetGuestHubQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<GuestHubResponseDto> Handle(GetGuestHubQuery request, CancellationToken ct)
    {
        var (buId, table, zone, cfg) = await GuestQrTokenResolver.ResolveAsync(_db, request.QrToken, ct);

        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.IsActive && !p.IsDeleted && p.BusinessUnitId == buId)
            .OrderByDescending(p => p.IsPopularQuickPick)
            .ThenBy(p => p.Category)
            .ThenBy(p => p.Name)
            .ToListAsync(ct);

        var balances = await _db.StationStockBalances.AsNoTracking()
            .Where(b => b.BusinessUnitId == buId)
            .ToListAsync(ct);
        var balMap = balances
            .GroupBy(b => b.BarProductId)
            .ToDictionary(g => g.Key, g => g.ToList());
        var portions = await _db.KitchenBatches.AsNoTracking().Where(b => b.BusinessUnitId == buId)
            .GroupBy(b => b.BarProductId)
            .Select(g => new { ProductId = g.Key, Remaining = g.Sum(b => b.RemainingPortions) })
            .ToDictionaryAsync(x => x.ProductId, x => x.Remaining, ct);

        var menu = products.Select(p =>
        {
            balMap.TryGetValue(p.Id, out var prodBalances);
            int sealedUnits = prodBalances != null && prodBalances.Count > 0
                ? prodBalances.Sum(b => b.SealedUnits)
                : p.FrontBarUnits;
            decimal openFrac = prodBalances != null && prodBalances.Count > 0
                ? prodBalances.Max(b => b.OpenFraction)
                : 0m;
            bool inStock = p.TrackingMode == BarProductTrackingMode.PortionOrService
                ? !portions.TryGetValue(p.Id, out var remaining) || remaining > 0
                : sealedUnits > 0 || openFrac > 0;
            return new GuestMenuProductDto(
                p.Id, p.Name, p.Category, p.PriceTzs,
                p.AllowTotSale ? p.TotSellingPriceTzs : null,
                p.AllowTotSale, inStock, p.IsPopularQuickPick, p.ImageUrl, p.AllergenTags);
        }).Where(p => p.IsInStock).ToList();

        var tableBills = new List<GuestBillDto>();
        if (table != null)
        {
            var activeOrders = await _db.BarOrders.AsNoTracking()
                .Include(o => o.Items)
                .Where(o => o.BusinessUnitId == buId && o.VenueTableId == table.Id &&
                            o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid)
                .OrderByDescending(o => o.CreatedAt)
                .ToListAsync(ct);

            tableBills = activeOrders.Select(o => new GuestBillDto(
                o.Id, o.OrderNumber, o.TableOrTabLabel ?? table.Label,
                o.PaymentMode.ToString(), o.PaymentStatus.ToString(),
                o.TotalAmountTzs, o.DiscountTzs, o.PaidAmountTzs,
                Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs),
                o.CreatedAt,
                o.Items.Where(i => !i.IsVoided).Select(i => new GuestBillItemDto(i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs)).ToList(), o.ReceiptNumber
            )).ToList();
        }

        var allZones = await _db.VenueZones.AsNoTracking()
            .Where(z => z.BusinessUnitId == buId && z.IsActive)
            .ToListAsync(ct);
        var zoneMap = allZones.ToDictionary(z => z.Id, z => z.Name);

        var venueTables = await _db.VenueTables.AsNoTracking()
            .Where(t => t.BusinessUnitId == buId && t.IsActive)
            .OrderBy(t => t.Label)
            .ToListAsync(ct);

        var availableTables = venueTables.Select(t => new GuestAvailableTableDto(
            t.Id,
            t.Label,
            zoneMap.TryGetValue(t.VenueZoneId, out var zName) ? zName : "Main Floor"
        )).ToList();

        bool canSelfOrder = cfg.AllowGuestOrdering ||
                            (zone?.AllowGuestSelfOrder ?? false) ||
                            allZones.Any(z => z.AllowGuestSelfOrder);

        return new GuestHubResponseDto(
            buId,
            cfg.VenueDisplayName,
            table?.Label,
            zone?.Name,
            (zone?.PaymentMode ?? BarPaymentMode.OpenTab).ToString(),
            canSelfOrder,
            cfg.WifiSsid,
            cfg.WifiPassword,
            cfg.LipaNambaCode,
            cfg.LipaNambaName,
            cfg.GoogleReviewUrl,
            cfg.LoyaltyTargetStamps,
            cfg.LoyaltyRewardTitle,
            menu,
            tableBills,
            availableTables);
    }
}

public record LookupGuestBillQuery(string QrToken, string Query) : IRequest<List<GuestBillDto>>;

public class LookupGuestBillQueryHandler : IRequestHandler<LookupGuestBillQuery, List<GuestBillDto>>
{
    private readonly IMagiqueDbContext _db;
    public LookupGuestBillQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<GuestBillDto>> Handle(LookupGuestBillQuery request, CancellationToken ct)
    {
        var (buId, _, _, _) = await GuestQrTokenResolver.ResolveAsync(_db, request.QrToken, ct);
        var raw = (request.Query ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(raw)) return new List<GuestBillDto>();

        var phone = BarGuestPhoneHelper.Normalize(raw);
        Guid? guestId = null;
        if (phone.Length >= 6)
        {
            guestId = await _db.BarGuestProfiles.AsNoTracking()
                .Where(g => g.BusinessUnitId == buId && g.PhoneNumber == phone)
                .Select(g => (Guid?)g.Id)
                .FirstOrDefaultAsync(ct);
        }

        var lower = raw.ToLowerInvariant();
        var orders = await _db.BarOrders.AsNoTracking()
            .Include(o => o.Items)
            .Where(o => o.BusinessUnitId == buId &&
                        o.Status != BarOrderStatus.Voided &&
                        o.CreatedAt >= DateTime.UtcNow.AddHours(-24) &&
                        (o.OrderNumber.ToLower() == lower ||
                         (o.TableOrTabLabel != null && o.TableOrTabLabel.ToLower() == lower) ||
                         (guestId.HasValue && o.BarGuestProfileId == guestId.Value)))
            .OrderByDescending(o => o.CreatedAt)
            .Take(5)
            .ToListAsync(ct);

        return orders.Select(o => new GuestBillDto(
            o.Id, o.OrderNumber, o.TableOrTabLabel ?? "Counter",
            o.PaymentMode.ToString(), o.PaymentStatus.ToString(),
            o.TotalAmountTzs, o.DiscountTzs, o.PaidAmountTzs,
            Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs),
            o.CreatedAt,
            o.Items.Where(i => !i.IsVoided).Select(i => new GuestBillItemDto(i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs)).ToList(), o.ReceiptNumber
        )).ToList();
    }
}

public record SubmitGuestServicePingCommand(
    string QrToken,
    string PingType, // CallWaiter | RequestBill
    Guid? OrderId = null
) : IRequest<bool>;

public class SubmitGuestServicePingCommandHandler : IRequestHandler<SubmitGuestServicePingCommand, bool>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    public SubmitGuestServicePingCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null)
    {
        _db = db;
        _notifications = notifications;
    }

    public async Task<bool> Handle(SubmitGuestServicePingCommand request, CancellationToken ct)
    {
        var (buId, table, _, _) = await GuestQrTokenResolver.ResolveAsync(_db, request.QrToken, ct);

        VenueTable? targetTable = table;
        if (request.OrderId.HasValue)
        {
            var order = await _db.BarOrders.AsNoTracking()
                .FirstOrDefaultAsync(o => o.Id == request.OrderId.Value && o.BusinessUnitId == buId, ct);
            if (order?.VenueTableId != null)
            {
                targetTable = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == order.VenueTableId.Value, ct) ?? targetTable;
            }
        }

        if (targetTable != null)
        {
            if (request.PingType.Equals("RequestBill", StringComparison.OrdinalIgnoreCase))
                targetTable.BillRequested = true;
            else
                targetTable.WaiterCallRequested = true;
            targetTable.ServiceRequestedAtUtc = DateTime.UtcNow;
            await _db.SaveChangesAsync(ct);

            await BarNotificationEmitter.NotifyGuestPingAsync(
                _notifications, buId, targetTable.Id, targetTable.Label, request.PingType, ct);
        }

        return true;
    }
}

public record SubmitGuestFeedbackCommand(
    string QrToken,
    int Rating,
    string? Comment,
    string? OrderNumber = null
) : IRequest<BarGuestFeedbackDto>;

public class SubmitGuestFeedbackCommandHandler : IRequestHandler<SubmitGuestFeedbackCommand, BarGuestFeedbackDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    public SubmitGuestFeedbackCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null)
    {
        _db = db;
        _notifications = notifications;
    }

    public async Task<BarGuestFeedbackDto> Handle(SubmitGuestFeedbackCommand request, CancellationToken ct)
    {
        var (buId, table, _, _) = await GuestQrTokenResolver.ResolveAsync(_db, request.QrToken, ct);

        var fb = new BarGuestFeedback
        {
            BusinessUnitId = buId,
            VenueTableId = table?.Id,
            TableLabel = table?.Label ?? "Walk-In",
            OrderNumber = string.IsNullOrWhiteSpace(request.OrderNumber) ? null : request.OrderNumber.Trim(),
            Rating = Math.Clamp(request.Rating, 1, 3),
            Comment = string.IsNullOrWhiteSpace(request.Comment) ? null : request.Comment.Trim()
        };

        await _db.BarGuestFeedbacks.AddAsync(fb, ct);
        await _db.SaveChangesAsync(ct);

        await BarNotificationEmitter.NotifyGuestFeedbackAsync(_notifications, buId, fb.Id, fb.Rating, fb.Comment, ct);

        return new BarGuestFeedbackDto(fb.Id, fb.VenueTableId, fb.TableLabel, fb.OrderNumber, fb.Rating, fb.Comment, fb.Acknowledged, fb.CreatedAt);
    }
}

public record JoinOrCheckGuestLoyaltyCommand(
    string QrToken,
    string FullName,
    string PhoneNumber,
    string? Email,
    int? BirthdayMonth,
    int? BirthdayDay,
    bool MarketingOptIn
) : IRequest<GuestLoyaltyResultDto>;

public class JoinOrCheckGuestLoyaltyCommandHandler : IRequestHandler<JoinOrCheckGuestLoyaltyCommand, GuestLoyaltyResultDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly IMediator _mediator;

    public JoinOrCheckGuestLoyaltyCommandHandler(IMagiqueDbContext db, IMediator mediator)
    {
        _db = db;
        _mediator = mediator;
    }

    public async Task<GuestLoyaltyResultDto> Handle(JoinOrCheckGuestLoyaltyCommand request, CancellationToken ct)
    {
        var (buId, _, _, cfg) = await GuestQrTokenResolver.ResolveAsync(_db, request.QrToken, ct);

        var phone = BarGuestPhoneHelper.Normalize(request.PhoneNumber);
        if (phone.Length < 6)
            throw new InvalidOperationException("A valid phone number is required.");

        var existing = await _db.BarGuestProfiles.AsNoTracking()
            .FirstOrDefaultAsync(g => g.BusinessUnitId == buId && g.PhoneNumber == phone, ct);

        var guestDto = existing != null
            ? new BarGuestProfileDto(
                existing.Id, existing.BusinessUnitId, existing.FullName, existing.PhoneNumber,
                existing.Email, existing.BirthdayMonth, existing.BirthdayDay, existing.MarketingOptIn,
                existing.StampCount, existing.TotalVisits, existing.TotalSpentTzs,
                existing.FavoriteCategory, existing.LastVisitAtUtc, existing.Notes, existing.CreatedAt)
            : await _mediator.Send(new UpsertBarGuestCommand(
                buId, request.FullName, request.PhoneNumber, request.Email,
                request.BirthdayMonth, request.BirthdayDay, request.MarketingOptIn), ct);

        var vouchers = await _db.BarOfferVouchers.AsNoTracking()
            .Where(v => v.BusinessUnitId == buId && !v.IsRedeemed &&
                        v.BarGuestProfileId == guestDto.Id &&
                        (v.ExpiresAtUtc == null || v.ExpiresAtUtc >= DateTime.UtcNow))
            .OrderByDescending(v => v.CreatedAt)
            .Select(v => new BarOfferVoucherDto(
                v.Id, v.BusinessUnitId, v.BarGuestProfileId, guestDto.FullName,
                v.VoucherCode, v.Title, v.DiscountType.ToString(), v.DiscountValue,
                v.IsRedeemed, v.RedeemedAtUtc, v.RedeemedOrderId, v.ExpiresAtUtc, v.CreatedAt))
            .ToListAsync(ct);

        return new GuestLoyaltyResultDto(guestDto, cfg.LoyaltyTargetStamps, cfg.LoyaltyRewardTitle, vouchers);
    }
}

public record SubmitGuestOrderCommand(
    string QrToken,
    Guid? ActiveOrderId,
    string? GuestTabLabel,
    List<CreateBarOrderItemInput> Items
) : IRequest<GuestBillDto>;

public class SubmitGuestOrderCommandHandler : IRequestHandler<SubmitGuestOrderCommand, GuestBillDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly IMediator _mediator;

    public SubmitGuestOrderCommandHandler(IMagiqueDbContext db, IMediator mediator)
    {
        _db = db;
        _mediator = mediator;
    }

    public async Task<GuestBillDto> Handle(SubmitGuestOrderCommand request, CancellationToken ct)
    {
        var (buId, table, zone, cfg) = await GuestQrTokenResolver.ResolveAsync(_db, request.QrToken, ct);

        bool anyZoneAllowsQr = await _db.VenueZones.AsNoTracking()
            .AnyAsync(z => z.BusinessUnitId == buId && z.IsActive && z.AllowGuestSelfOrder, ct);

        if (!cfg.AllowGuestOrdering && !(zone?.AllowGuestSelfOrder ?? false) && !anyZoneAllowsQr)
            throw new InvalidOperationException("Guest self-ordering is disabled for this venue. Please tap Call Waiter.");

        Guid? resolvedTableId = table?.Id;
        string resolvedLabel = string.IsNullOrWhiteSpace(request.GuestTabLabel)
            ? (table?.Label ?? "Kaunta / QR")
            : request.GuestTabLabel.Trim();

        if (resolvedTableId == null && !string.IsNullOrWhiteSpace(request.GuestTabLabel))
        {
            var cleanLabel = request.GuestTabLabel.Trim().ToLowerInvariant();
            var matchedTable = await _db.VenueTables.AsNoTracking()
                .FirstOrDefaultAsync(t => t.BusinessUnitId == buId && t.IsActive && t.Label.ToLower() == cleanLabel, ct);
            if (matchedTable != null)
            {
                resolvedTableId = matchedTable.Id;
                resolvedLabel = matchedTable.Label;
            }
        }

        var orderDto = await _mediator.Send(new CreateBarOrderCommand(
            buId,
            resolvedTableId,
            resolvedLabel,
            null,
            request.Items,
            Guid.Empty,
            request.ActiveOrderId), ct);

        return new GuestBillDto(
            orderDto.Id, await _db.BarOrders.Where(o => o.Id == orderDto.Id).Select(o => o.OrderNumber).SingleAsync(ct), orderDto.TableOrTabLabel,
            orderDto.PaymentMode, orderDto.PaymentStatus,
            orderDto.TotalAmountTzs, orderDto.DiscountTzs, orderDto.PaidAmountTzs, orderDto.BalanceDueTzs,
            orderDto.CreatedAt,
            orderDto.Items.Where(i => !i.IsVoided).Select(i => new GuestBillItemDto(i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs)).ToList(), orderDto.OrderNumber);
    }
}
