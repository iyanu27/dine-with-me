using System.Net;
using System.Net.Http.Json;
using DineWithMe.Api;
using Microsoft.AspNetCore.Mvc.Testing;

namespace DineWithMe.Api.Tests;

public class OrderFlowTests
{
    [Theory]
    [InlineData(OrderStatus.Placed, OrderStatus.Preparing, true)]
    [InlineData(OrderStatus.Preparing, OrderStatus.Ready, true)]
    [InlineData(OrderStatus.Ready, OrderStatus.Collected, true)]
    [InlineData(OrderStatus.Placed, OrderStatus.Cancelled, true)]
    [InlineData(OrderStatus.Placed, OrderStatus.Ready, false)]     // can't skip a step
    [InlineData(OrderStatus.Ready, OrderStatus.Preparing, false)]  // can't go back
    [InlineData(OrderStatus.Collected, OrderStatus.Placed, false)] // finished is finished
    public void Kitchen_can_only_move_orders_forward(OrderStatus from, OrderStatus to, bool allowed) =>
        Assert.Equal(allowed, OrderFlow.CanMove(from, to));
}

// Starts the real app in memory. No database needed: these endpoints never touch it.
public class ApiTests(WebApplicationFactory<Program> factory) : IClassFixture<WebApplicationFactory<Program>>
{
    private readonly HttpClient _client = factory
        .WithWebHostBuilder(b => b.UseSetting("Database:MigrateOnStartup", "false"))
        .CreateClient();

    [Fact]
    public async Task Liveness_probe_is_ok() =>
        Assert.Equal(HttpStatusCode.OK, (await _client.GetAsync("/health/live")).StatusCode);

    [Fact]
    public async Task Kitchen_endpoints_need_a_token() =>
        Assert.Equal(HttpStatusCode.Unauthorized, (await _client.GetAsync("/api/kitchen/orders")).StatusCode);

    [Fact]
    public async Task Wrong_kitchen_password_is_rejected()
    {
        var response = await _client.PostAsJsonAsync("/api/auth/login", new { password = "wrong" });
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task Empty_order_is_rejected()
    {
        var response = await _client.PostAsJsonAsync("/api/orders", new { customerName = "", items = Array.Empty<object>() });
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }
}
