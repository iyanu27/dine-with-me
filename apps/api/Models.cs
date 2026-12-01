using Microsoft.EntityFrameworkCore;
using Prometheus;

namespace DineWithMe.Api;

public enum OrderStatus { Placed, Preparing, Ready, Collected, Cancelled }

public class MenuItem
{
    public int Id { get; set; }
    public required string Name { get; set; }
    public string? Description { get; set; }
    public required string Category { get; set; }
    public decimal Price { get; set; }
    public bool Available { get; set; } = true;
}

public class Order
{
    public int Id { get; set; }
    public required string CustomerName { get; set; }
    public OrderStatus Status { get; set; } = OrderStatus.Placed;
    public decimal Total { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public List<OrderItem> Items { get; set; } = [];
}

public class OrderItem
{
    public int Id { get; set; }
    public int OrderId { get; set; }
    public int MenuItemId { get; set; }
    public required string Name { get; set; }
    public int Quantity { get; set; }
    public decimal UnitPrice { get; set; }
}

// Request bodies
public record OrderLine(int MenuItemId, int Quantity);
public record PlaceOrder(string CustomerName, List<OrderLine> Items);
public record UpdateStatus(OrderStatus Status);
public record LoginRequest(string Password);

public class DineDb(DbContextOptions<DineDb> options) : DbContext(options)
{
    public DbSet<MenuItem> MenuItems => Set<MenuItem>();
    public DbSet<Order> Orders => Set<Order>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<MenuItem>().Property(m => m.Price).HasPrecision(10, 2);
        b.Entity<Order>().Property(o => o.Total).HasPrecision(10, 2);
        b.Entity<Order>().Property(o => o.Status).HasConversion<string>();
        b.Entity<OrderItem>().Property(i => i.UnitPrice).HasPrecision(10, 2);
    }
}

// The kitchen can only move an order forward, never skip or go back.
public static class OrderFlow
{
    private static readonly Dictionary<OrderStatus, OrderStatus[]> Next = new()
    {
        [OrderStatus.Placed] = [OrderStatus.Preparing, OrderStatus.Cancelled],
        [OrderStatus.Preparing] = [OrderStatus.Ready, OrderStatus.Cancelled],
        [OrderStatus.Ready] = [OrderStatus.Collected],
    };

    public static bool CanMove(OrderStatus from, OrderStatus to) =>
        Next.TryGetValue(from, out var allowed) && allowed.Contains(to);
}

// Business metrics, scraped by Prometheus from /metrics
public static class DineMetrics
{
    public static readonly Counter OrdersPlaced =
        Metrics.CreateCounter("dine_orders_placed_total", "Orders placed by customers");

    public static readonly Counter StatusChanges =
        Metrics.CreateCounter("dine_order_status_changes_total", "Kitchen status changes", "status");
}

public static class Seed
{
    public static async Task MenuAsync(DineDb db)
    {
        if (await db.MenuItems.AnyAsync()) return;
        db.MenuItems.AddRange(
            new MenuItem { Name = "Jollof Rice & Chicken", Category = "Mains", Price = 12.50m, Description = "Smoky party jollof, grilled chicken thigh" },
            new MenuItem { Name = "Beef Suya Wrap", Category = "Mains", Price = 10.00m, Description = "Spiced beef, onions, tomato, yaji mayo" },
            new MenuItem { Name = "Veggie Fried Rice", Category = "Mains", Price = 9.50m, Description = "Mixed vegetables, scrambled egg" },
            new MenuItem { Name = "Plantain (Dodo)", Category = "Sides", Price = 4.00m, Description = "Sweet fried plantain" },
            new MenuItem { Name = "Moi Moi", Category = "Sides", Price = 4.50m, Description = "Steamed bean pudding" },
            new MenuItem { Name = "Chapman", Category = "Drinks", Price = 3.50m, Description = "Fruity, fizzy, cucumber slice" },
            new MenuItem { Name = "Zobo", Category = "Drinks", Price = 3.00m, Description = "Hibiscus, ginger, pineapple" },
            new MenuItem { Name = "Puff-Puff (6)", Category = "Dessert", Price = 3.50m, Description = "Sugared dough balls" });
        await db.SaveChangesAsync();
    }
}
