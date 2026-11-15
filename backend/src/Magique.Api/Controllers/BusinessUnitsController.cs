using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Assets.DTOs;
using Magique.Application.Features.Assets.Queries;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/business-units")]
[Authorize]
public class BusinessUnitsController : ControllerBase
{
    private readonly IMediator _mediator;

    public BusinessUnitsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    /// <summary>
    /// Lists all registered companies / branches / business units across Magique Group Holding,
    /// including total asset counts and capitalized value.
    /// </summary>
    [HttpGet]
    [ProducesResponseType(typeof(List<BusinessUnitDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetBusinessUnits()
    {
        var businesses = await _mediator.Send(new GetBusinessUnitsQuery());
        return Ok(businesses);
    }

    /// <summary>
    /// Registers a new subsidiary business unit or regional branch office under the holding group.
    /// Restricted to Group Managing Director (Owner) or System Administrator.
    /// </summary>
    [HttpPost]
    [Authorize(Roles = "ManagingDirector,SystemAdministrator")]
    [ProducesResponseType(typeof(BusinessUnitDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CreateBusinessUnit([FromBody] CreateBusinessUnitRequest request)
    {
        try
        {
            var business = await _mediator.Send(new CreateBusinessUnitCommand(
                request.Code,
                request.Name,
                request.BusinessType,
                request.OfficeLocation,
                request.TaxIdentificationNumber,
                request.Currency
            ));

            return CreatedAtAction(nameof(GetBusinessUnits), null, business);
        }
        catch (InvalidOperationException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }
}
