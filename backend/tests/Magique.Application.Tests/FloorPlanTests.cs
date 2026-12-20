using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
namespace Magique.Application.Tests;
public class FloorPlanTests
{
    [Fact]
    public void BalancedAndExclusive()
    {
        foreach(var n in new[]{1,50,61,1000})
        {
            var ids=Enumerable.Range(0,n).Select(_=>Guid.NewGuid()).ToArray();
            var groups=FloorPlan.Divide(DateTime.UtcNow,["A","B","C"],ids).Assignments.Values;
            Assert.Equal(ids,groups.SelectMany(x=>x));
            Assert.True(groups.Max(x=>x.Count)-groups.Min(x=>x.Count)<=1);
        }
    }
}
