using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Magique.Domain.Enums;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;
public partial class BarController
{
    public record StorePrice(decimal PriceTzs);
    [HttpPost("products/{id:guid}/store-price")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> StorePriceUpdate(Guid id, StorePrice request, CancellationToken ct)
    {
        if (!User.IsInRole(nameof(UserRole.MainStoreManager))) return Forbid();
        var product = await _db.BarProducts.SingleOrDefaultAsync(p=>p.Id==id,ct);
        if(product==null) return NotFound();
        await ScopeAsync(product.BusinessUnitId);
        if(request.PriceTzs<=0 || request.PriceTzs>999999999) return BadRequest();
        product.PriceTzs=request.PriceTzs;
        product.UpdatedAt=DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return Ok(new { priceTzs=product.PriceTzs });
    }
}
