"use client";

import { useEffect, useState } from "react";

type MenuItem = { id: number; name: string; description?: string; category: string; price: number };
type Order = { id: number; status: string; total: number; items: { name: string; quantity: number }[] };

const money = (n: number) => `$${n.toFixed(2)}`;
const done = (status?: string) => status === "Collected" || status === "Cancelled";

export default function Home() {
  const [menu, setMenu] = useState<MenuItem[]>([]);
  const [cart, setCart] = useState<Record<number, number>>({});
  const [name, setName] = useState("");
  const [order, setOrder] = useState<Order | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    fetch("/api/menu")
      .then((r) => r.json())
      .then(setMenu)
      .catch(() => setError("The menu is unavailable right now."));
  }, []);

  // Track the order: ask for its status every 5 seconds until it is collected.
  const orderId = order?.id;
  const orderStatus = order?.status;
  useEffect(() => {
    if (!orderId || done(orderStatus)) return;
    const timer = setInterval(async () => {
      const r = await fetch(`/api/orders/${orderId}`);
      if (r.ok) setOrder(await r.json());
    }, 5000);
    return () => clearInterval(timer);
  }, [orderId, orderStatus]);

  const lines = Object.entries(cart).filter(([, qty]) => qty > 0);
  const total = lines.reduce((sum, [id, qty]) => sum + (menu.find((m) => m.id === +id)?.price ?? 0) * qty, 0);
  const add = (id: number, delta: number) => setCart((c) => ({ ...c, [id]: Math.max(0, (c[id] ?? 0) + delta) }));

  async function placeOrder() {
    setError("");
    const r = await fetch("/api/orders", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ customerName: name, items: lines.map(([id, qty]) => ({ menuItemId: +id, quantity: qty })) }),
    });
    const body = await r.json();
    if (!r.ok) return setError(body.error ?? "Could not place the order.");
    setOrder(body);
    setCart({});
  }

  return (
    <main>
      <h1>Dine With Me</h1>
      <p className="muted">Order at the counter, we&apos;ll call your name.</p>

      {order && (
        <div className="card" style={{ margin: "16px 0", borderColor: "var(--brand)" }}>
          <div className="row">
            <strong>Order #{order.id} · {money(order.total)}</strong>
            <span className="tag">{order.status}</span>
          </div>
          <p className="muted">{order.items.map((i) => `${i.quantity}× ${i.name}`).join(", ")}</p>
        </div>
      )}

      <div className="grid">
        {menu.map((item) => (
          <div className="card" key={item.id}>
            <span className="tag">{item.category}</span>
            <h3 style={{ margin: "4px 0" }}>{item.name}</h3>
            <p className="muted" style={{ minHeight: 40 }}>{item.description}</p>
            <div className="row">
              <strong>{money(item.price)}</strong>
              <span>
                <button onClick={() => add(item.id, -1)} disabled={!cart[item.id]}>−</button>{" "}
                {cart[item.id] ?? 0}{" "}
                <button onClick={() => add(item.id, 1)}>+</button>
              </span>
            </div>
          </div>
        ))}
      </div>

      <div className="card" style={{ marginTop: 16 }}>
        <div className="row">
          <input placeholder="Your name" value={name} onChange={(e) => setName(e.target.value)} />
          <button onClick={placeOrder} disabled={!lines.length || !name.trim()}>
            Place order · {money(total)}
          </button>
        </div>
        {error && <p className="error">{error}</p>}
      </div>
    </main>
  );
}
