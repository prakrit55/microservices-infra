(function () {
  const e = React.createElement;
  const { useState, useEffect, useCallback } = React;

  function OrderApp() {
    const [orders, setOrders] = useState([]);
    const [stats, setStats] = useState({ totalOrders: 0, totalRevenue: 0 });
    const [cart, setCart] = useState([]);
    const [customer, setCustomer] = useState("");
    const [error, setError] = useState("");
    const [submitting, setSubmitting] = useState(false);

    const loadOrders = useCallback(async () => {
      try {
        const res = await fetch("/api/orders");
        if (!res.ok) throw new Error("HTTP " + res.status);
        const data = await res.json();
        setOrders(data.orders || []);
        setStats(data.stats || { totalOrders: 0, totalRevenue: 0 });
        setError("");
      } catch (err) {
        setError("Orders service unavailable (" + err.message + ")");
      }
    }, []);

    useEffect(() => {
      loadOrders();
      const onAddToCart = (ev) => {
        const item = ev.detail;
        if (!item || !item.id) return;
        setCart((prev) => {
          const existing = prev.find((x) => x.itemId === item.id);
          if (existing) {
            return prev.map((x) =>
              x.itemId === item.id ? { ...x, quantity: x.quantity + 1 } : x
            );
          }
          return [
            ...prev,
            { itemId: item.id, name: item.name, price: item.price, quantity: 1 },
          ];
        });
      };
      window.addEventListener("addToOrderCart", onAddToCart);
      return () => window.removeEventListener("addToOrderCart", onAddToCart);
    }, [loadOrders]);

    const updateQty = (itemId, delta) => {
      setCart((prev) =>
        prev
          .map((x) =>
            x.itemId === itemId ? { ...x, quantity: x.quantity + delta } : x
          )
          .filter((x) => x.quantity > 0)
      );
    };

    const cartTotal = cart.reduce((sum, x) => sum + x.price * x.quantity, 0);

    const submitOrder = async (ev) => {
      ev.preventDefault();
      if (!customer.trim() || cart.length === 0) return;
      setSubmitting(true);
      setError("");
      try {
        const res = await fetch("/api/orders", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ customer: customer.trim(), items: cart }),
        });
        if (!res.ok) {
          const body = await res.json().catch(() => ({}));
          throw new Error(body.error || "Failed to place order");
        }
        setCart([]);
        setCustomer("");
        await loadOrders();
      } catch (err) {
        setError(err.message);
      } finally {
        setSubmitting(false);
      }
    };

    const setStatus = async (orderId, status) => {
      try {
        const res = await fetch("/api/orders/" + orderId + "/status", {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ status }),
        });
        if (res.ok) await loadOrders();
      } catch (_) {}
    };

    return e(
      "div",
      null,
      error && e("div", { className: "alert-error" }, error),
      e(
        "div",
        { className: "stats-row" },
        e(
          "div",
          { className: "stat-box" },
          e("div", { className: "stat-label" }, "Total Orders"),
          e("div", { className: "stat-val" }, String(stats.totalOrders || 0))
        ),
        e(
          "div",
          { className: "stat-box" },
          e("div", { className: "stat-label" }, "Active Revenue"),
          e(
            "div",
            { className: "stat-val" },
            "$" + Number(stats.totalRevenue || 0).toFixed(2)
          )
        )
      ),
      e(
        "form",
        { className: "cart-box", onSubmit: submitOrder },
        e(
          "div",
          { className: "panel-header", style: { marginBottom: "10px" } },
          e("strong", null, "New Order Cart (" + cart.length + " items)"),
          e("span", { className: "price" }, "$" + cartTotal.toFixed(2))
        ),
        cart.length === 0
          ? e(
              "div",
              { className: "muted small", style: { marginBottom: "10px" } },
              "Click '+ Order' on any catalog item to add it here."
            )
          : cart.map((item) =>
              e(
                "div",
                { className: "cart-row", key: item.itemId },
                e("span", null, item.name + " ($" + item.price.toFixed(2) + ")"),
                e(
                  "div",
                  { className: "card-actions" },
                  e(
                    "button",
                    {
                      type: "button",
                      className: "btn btn-sm",
                      onClick: () => updateQty(item.itemId, -1),
                    },
                    "-"
                  ),
                  e("span", null, String(item.quantity)),
                  e(
                    "button",
                    {
                      type: "button",
                      className: "btn btn-sm",
                      onClick: () => updateQty(item.itemId, 1),
                    },
                    "+"
                  )
                )
              )
            ),
        e(
          "div",
          { style: { display: "flex", gap: "8px", marginTop: "10px" } },
          e("input", {
            className: "input",
            style: { flex: 1 },
            type: "text",
            placeholder: "Customer / Team name",
            value: customer,
            onChange: (ev) => setCustomer(ev.target.value),
            required: true,
          }),
          e(
            "button",
            {
              className: "btn btn-primary",
              type: "submit",
              disabled: submitting || cart.length === 0,
            },
            submitting ? "Placing..." : "Submit Order"
          )
        )
      ),
      e(
        "div",
        { className: "orders-list" },
        orders.map((o) =>
          e(
            "div",
            { className: "order-card", key: o.id },
            e(
              "div",
              { className: "order-head" },
              e("strong", null, o.id + " · " + o.customer),
              e("span", { className: "status-pill" }, o.status)
            ),
            e(
              "div",
              { className: "muted small", style: { margin: "6px 0" } },
              (o.items || [])
                .map((it) => it.quantity + "x " + it.name)
                .join(", ") +
                " · Total $" +
                Number(o.total || 0).toFixed(2)
            ),
            e(
              "div",
              { className: "card-actions" },
              ["PROCESSING", "COMPLETED", "CANCELLED"].map((st) =>
                e(
                  "button",
                  {
                    key: st,
                    type: "button",
                    className: "btn btn-sm",
                    onClick: () => setStatus(o.id, st),
                  },
                  st
                )
              )
            )
          )
        )
      )
    );
  }

  function mount() {
    const rootEl = document.getElementById("react-order-root");
    if (rootEl && window.React && window.ReactDOM) {
      ReactDOM.createRoot(rootEl).render(e(OrderApp));
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", mount);
  } else {
    mount();
  }
})();
