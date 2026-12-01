using System.Security.Claims;
using System.Text;
using System.Text.Json.Serialization;
using DineWithMe.Api;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;
using Prometheus;

var builder = WebApplication.CreateBuilder(args);

// On AKS, Key Vault secrets are mounted as files in /mnt/secrets (one file per secret).
// A file named ConnectionStrings__Db becomes the setting ConnectionStrings:Db.
builder.Configuration.AddKeyPerFile("/mnt/secrets", optional: true);

// Config comes from appsettings.json, environment variables, or (on AKS) files mounted from Key Vault.
var connectionString = builder.Configuration.GetConnectionString("Db")
    ?? throw new InvalidOperationException("ConnectionStrings:Db is not set");
var jwtKey = builder.Configuration["Jwt:Key"]
    ?? throw new InvalidOperationException("Jwt:Key is not set");
var signingKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey));

builder.Services.AddDbContext<DineDb>(o => o.UseNpgsql(connectionString));
builder.Services.ConfigureHttpJsonOptions(o =>
    o.SerializerOptions.Converters.Add(new JsonStringEnumConverter()));
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o => o.TokenValidationParameters = new TokenValidationParameters
    {
        ValidIssuer = "dine",
        ValidAudience = "dine-kitchen",
        IssuerSigningKey = signingKey,
    });
builder.Services.AddAuthorization();

var app = builder.Build();

if (app.Configuration.GetValue("Database:MigrateOnStartup", true))
{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<DineDb>();
    db.Database.Migrate(); // EF Core 9+ takes a lock, so pods starting together is safe
    await Seed.MenuAsync(db);
}

app.UseHttpMetrics(); // request count + duration per endpoint, for Prometheus
app.UseAuthentication();
app.UseAuthorization();

// ---- Probes and metrics (used by Kubernetes and Prometheus) ----
app.MapGet("/health/live", () => Results.Ok(new { status = "alive" }));
app.MapGet("/health/ready", async (DineDb db) =>
    await db.Database.CanConnectAsync() ? Results.Ok(new { status = "ready" }) : Results.StatusCode(503));
app.MapMetrics(); // GET /metrics

var api = app.MapGroup("/api");

api.MapGet("/version", (IConfiguration config) => new { version = config["App:Version"] ?? "dev" });

// ---- Customer endpoints ----
api.MapGet("/menu", async (DineDb db) =>
    await db.MenuItems.Where(m => m.Available)
        .OrderBy(m => m.Category).ThenBy(m => m.Name).ToListAsync());

api.MapPost("/orders", async (PlaceOrder request, DineDb db) =>
{
    if (string.IsNullOrWhiteSpace(request.CustomerName) || request.Items is not { Count: > 0 })
        return Results.BadRequest(new { error = "customerName and at least one item are required" });
    if (request.Items.Any(i => i.Quantity is < 1 or > 20))
        return Results.BadRequest(new { error = "quantity must be between 1 and 20" });

    var ids = request.Items.Select(i => i.MenuItemId).Distinct().ToList();
    var menu = await db.MenuItems.Where(m => ids.Contains(m.Id) && m.Available)
        .ToDictionaryAsync(m => m.Id);
    if (menu.Count != ids.Count)
        return Results.BadRequest(new { error = "unknown or unavailable menu item" });

    var order = new Order
    {
        CustomerName = request.CustomerName.Trim(),
        Items = request.Items.Select(i => new OrderItem
        {
            MenuItemId = i.MenuItemId,
            Name = menu[i.MenuItemId].Name,
            UnitPrice = menu[i.MenuItemId].Price, // price from the database, never from the client
            Quantity = i.Quantity,
        }).ToList(),
    };
    order.Total = order.Items.Sum(i => i.UnitPrice * i.Quantity);

    db.Orders.Add(order);
    await db.SaveChangesAsync();
    DineMetrics.OrdersPlaced.Inc();
    return Results.Created($"/api/orders/{order.Id}", order);
});

api.MapGet("/orders/{id:int}", async (int id, DineDb db) =>
    await db.Orders.Include(o => o.Items).FirstOrDefaultAsync(o => o.Id == id) is { } order
        ? Results.Ok(order)
        : Results.NotFound());

// ---- Kitchen login: one shared password from config, returns an 8-hour JWT ----
api.MapPost("/auth/login", (LoginRequest request, IConfiguration config) =>
{
    var expected = config["Kitchen:Password"];
    if (string.IsNullOrEmpty(expected) || request.Password != expected)
        return Results.Unauthorized();

    var token = new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
    {
        Issuer = "dine",
        Audience = "dine-kitchen",
        Subject = new ClaimsIdentity([new Claim(ClaimTypes.Name, "kitchen")]),
        Expires = DateTime.UtcNow.AddHours(8),
        SigningCredentials = new SigningCredentials(signingKey, SecurityAlgorithms.HmacSha256),
    });
    return Results.Ok(new { token });
});

// ---- Kitchen endpoints (need the JWT) ----
var kitchen = api.MapGroup("/kitchen").RequireAuthorization();

kitchen.MapGet("/orders", async (DineDb db) =>
    await db.Orders.Include(o => o.Items)
        .Where(o => o.Status != OrderStatus.Collected && o.Status != OrderStatus.Cancelled)
        .OrderBy(o => o.CreatedAt).ToListAsync());

kitchen.MapPatch("/orders/{id:int}/status", async (int id, UpdateStatus request, DineDb db) =>
{
    var order = await db.Orders.Include(o => o.Items).FirstOrDefaultAsync(o => o.Id == id);
    if (order is null) return Results.NotFound();
    if (!OrderFlow.CanMove(order.Status, request.Status))
        return Results.Conflict(new { error = $"cannot move an order from {order.Status} to {request.Status}" });

    order.Status = request.Status;
    await db.SaveChangesAsync();
    DineMetrics.StatusChanges.WithLabels(request.Status.ToString()).Inc();
    return Results.Ok(order);
});

kitchen.MapPatch("/menu/{id:int}/availability", async (int id, bool available, DineDb db) =>
{
    var item = await db.MenuItems.FindAsync(id);
    if (item is null) return Results.NotFound();
    item.Available = available;
    await db.SaveChangesAsync();
    return Results.Ok(item);
});

app.Run();

public partial class Program; // lets the test project start the app in memory
