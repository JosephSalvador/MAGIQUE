using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
namespace Magique.Application.Tests;
public class FloorPlanTests
{
    [Fact]
    public void NewTerminalGetsHandoverWhileEarlierTransfersArePending()
    {
        var tables = Enumerable.Range(0, 12).Select(_ => Guid.NewGuid()).ToArray();
        var state = FloorPlan.Divide(DateTime.MaxValue, ["A", "B"], tables) with
        {
            Pending = new() { [tables[0]] = "C" }
        };
        var result = FloorPlan.Rebalance(state, ["A", "B", "C", "D"], tables, [tables[1]]);
        Assert.Contains("D", result.Pending!.Values);
        Assert.Equal("C", result.Pending[tables[0]]);
        Assert.DoesNotContain(tables[1], result.Pending.Keys);
    }

    [Fact]
    public void NewTerminalReceivesOnlyFreeTablesAndWaitsForRelease()
    {
        var tables = Enumerable.Range(0, 10).Select(_ => Guid.NewGuid()).ToArray();
        var state = FloorPlan.Divide(DateTime.MaxValue, ["A"], tables) with { Revision = 1 };
        var busy = tables.Take(3).ToHashSet();
        var plan = FloorPlan.Rebalance(state, ["A", "B"], tables, busy);
        Assert.Empty(plan.Assignments["B"]);
        Assert.Equal(5, plan.Pending!.Count);
        Assert.DoesNotContain(plan.Pending.Keys, busy.Contains);
        Assert.Equal(10, plan.Assignments["A"].Count);
        Assert.Equal(plan.Pending, FloorPlan.Rebalance(plan, ["A", "B"], tables, busy).Pending);
    }

    [Fact]
    public void ExchangesFreeTablesToReduceActivityImbalance()
    {
        var tables = Enumerable.Range(0, 4).Select(_ => Guid.NewGuid()).ToArray();
        var state = FloorPlan.Divide(DateTime.MaxValue, ["A", "B"], tables);
        var activity = new Dictionary<Guid, int> { [tables[0]] = 100, [tables[1]] = 100 };
        var plan = FloorPlan.Rebalance(state, ["A", "B"], tables, new HashSet<Guid> { tables[1] }, activity);
        Assert.NotEmpty(plan.Pending!);
        Assert.DoesNotContain(tables[1], plan.Pending!.Keys);
        Assert.Equal(2, plan.Pending.Count);
    }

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
