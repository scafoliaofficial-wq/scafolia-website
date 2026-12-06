// FUL-04: generate a receipt for a fulfilled order (admin only).
// POST { "order_id": "<uuid>" }  with  Authorization: Bearer <admin JWT>
// Returns { receipt_text, receipt_html, whatsapp_url }
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

const escapeHtml = (s: string) =>
  s.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

const inr = (n: number) => `Rs ${n.toLocaleString("en-IN", { minimumFractionDigits: 2 })}`;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return json({ error: "Missing Authorization header" }, 401);

  let orderId: string | undefined;
  try {
    ({ order_id: orderId } = await req.json());
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }
  if (!orderId || !/^[0-9a-f-]{36}$/i.test(orderId)) {
    return json({ error: "order_id must be a UUID" }, 400);
  }

  // Client acts as the caller, so RLS and is_admin() apply.
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: authHeader } } },
  );

  const { data: isAdmin, error: adminErr } = await supabase.rpc("is_admin");
  if (adminErr || isAdmin !== true) return json({ error: "Forbidden" }, 403);

  const { data: order, error: orderErr } = await supabase
    .from("orders")
    .select("id, customer_name, phone, status, total, notes, fulfilled_at, created_at")
    .eq("id", orderId)
    .single();
  if (orderErr || !order) return json({ error: "Order not found" }, 404);
  if (order.status !== "fulfilled") {
    return json({ error: "Receipt is only available for fulfilled orders" }, 409);
  }

  const { data: items, error: itemsErr } = await supabase
    .from("order_items")
    .select("qty, unit_price, catalog_items(name), catalog_variants(label)")
    .eq("order_id", orderId);
  if (itemsErr) return json({ error: "Could not load order items" }, 500);

  const shopName = Deno.env.get("SHOP_NAME") ?? "ScaFolia";
  const date = new Date(order.fulfilled_at ?? order.created_at)
    .toLocaleDateString("en-IN", { day: "2-digit", month: "short", year: "numeric" });
  const receiptNo = order.id.slice(0, 8).toUpperCase();

  // deno-lint-ignore no-explicit-any
  const lines = (items ?? []).map((row: any) => {
    const name = row.catalog_items?.name ?? "Item";
    const label = row.catalog_variants?.label ? ` (${row.catalog_variants.label})` : "";
    return { desc: `${name}${label}`, qty: row.qty, unit: Number(row.unit_price) };
  });
  const computedTotal = lines.reduce((sum, l) => sum + l.qty * l.unit, 0);

  const text = [
    `*${shopName}* - Receipt #${receiptNo}`,
    `Date: ${date}`,
    `Customer: ${order.customer_name}`,
    "",
    ...lines.map((l) => `${l.qty} x ${l.desc} @ ${inr(l.unit)} = ${inr(l.qty * l.unit)}`),
    "",
    `*Total: ${inr(computedTotal)}*`,
    order.notes ? `Notes: ${order.notes}` : "",
    "",
    "Thank you for your purchase!",
  ].filter((l, i, a) => !(l === "" && a[i - 1] === "")).join("\n");

  const html = `<!doctype html><html><head><meta charset="utf-8"><title>Receipt ${receiptNo}</title></head>
<body style="font-family:sans-serif;max-width:480px;margin:24px auto">
<h2>${escapeHtml(shopName)}</h2>
<p>Receipt #${receiptNo}<br>${escapeHtml(date)}<br>Customer: ${escapeHtml(order.customer_name)}</p>
<table width="100%" cellspacing="0" cellpadding="6" border="1">
<tr><th align="left">Item</th><th>Qty</th><th align="right">Amount</th></tr>
${lines.map((l) =>
    `<tr><td>${escapeHtml(l.desc)}</td><td align="center">${l.qty}</td><td align="right">${inr(l.qty * l.unit)}</td></tr>`
  ).join("\n")}
<tr><td colspan="2"><b>Total</b></td><td align="right"><b>${inr(computedTotal)}</b></td></tr>
</table>
${order.notes ? `<p>Notes: ${escapeHtml(order.notes)}</p>` : ""}
<p>Thank you for your purchase!</p></body></html>`;

  // Normalise phone: digits only; prefix default country code if 10 digits.
  let digits = String(order.phone).replace(/\D/g, "");
  if (digits.length === 10) digits = (Deno.env.get("DEFAULT_COUNTRY_CODE") ?? "91") + digits;
  const whatsappUrl = `https://wa.me/${digits}?text=${encodeURIComponent(text)}`;

  return json({ receipt_text: text, receipt_html: html, whatsapp_url: whatsappUrl });
});
