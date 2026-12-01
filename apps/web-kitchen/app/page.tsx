"use client";

import { useCallback, useEffect, useState } from "react";

type Order = { id: number; customerName: string; status: string; createdAt: string; items: { name: string; quantity: number }[] };

const COLUMNS = ["Placed", "Preparing", "Ready"] as const;
const NEXT: Record<string, string> = { Placed: "Preparing", Preparing: "Ready", Ready: "Collected" };

export default function Kitchen() {
  const [token, setToken] = useState(""); // kept in memory only: refresh = log in again
  const [password, setPassword] = useState("");
  const [orders, setOrders] = useState<Order[]>([]);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    const r = await fetch("/api/kitchen/orders", { headers: { Authorization: `Bearer ${token}` } });
    if (r.status === 401) return setToken("");
    if (r.ok) setOrders(await r.json());
  }, [token]);

  useEffect(() => {
    if (!token) return;
    const first = setTimeout(load, 0);
    const timer = setInterval(load, 5000);
    return () => { clearTimeout(first); clearInterval(timer); };
  }, [token, load]);

  async function login(e: React.FormEvent) {
    e.preventDefault();
    setError("");
    const r = await fetch("/api/auth/login", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ password }),
    });
    if (!r.ok) return setError("Wrong password.");
    setToken((await r.json()).token);
  }

  async function advance(order: Order) {
    await fetch(`/api/kitchen/orders/${order.id}/status`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
      body: JSON.stringify({ status: NEXT[order.status] }),
    });
    load();
  }

  if (!token) {
    return (
      <main style={{ maxWidth: 360 }}>
        <h1>Kitchen</h1>
        <form onSubmit={login} className="card" style={{ display: "grid", gap: 8 }}>
          <input type="password" placeholder="Kitchen password" value={password} onChange={(e) => setPassword(e.target.value)} />
          <button type="submit">Log in</button>
          {error && <p className="error">{error}</p>}
        </form>
      </main>
    );
  }

  return (
    <main>
      <h1>Kitchen board</h1>
      <p className="muted">Refreshes every 5 seconds.</p>
      <div className="grid" style={{ gridTemplateColumns: "repeat(3, 1fr)" }}>
        {COLUMNS.map((column) => (
          <section key={column}>
            <h2>{column}</h2>
            {orders.filter((o) => o.status === column).map((o) => (
              <div className="card" key={o.id} style={{ marginBottom: 8 }}>
                <div className="row">
                  <strong>#{o.id} {o.customerName}</strong>
                  <span className="tag">{new Date(o.createdAt).toLocaleTimeString()}</span>
                </div>
                <ul>{o.items.map((i, n) => <li key={n}>{i.quantity}× {i.name}</li>)}</ul>
                <button onClick={() => advance(o)}>Mark {NEXT[o.status]}</button>
              </div>
            ))}
          </section>
        ))}
      </div>
    </main>
  );
}
