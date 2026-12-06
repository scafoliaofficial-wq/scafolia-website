"""FUL-07: concurrency test for confirm_order.

Two different orders each want the last unit of the same item. Exactly one must
succeed and final stock must be 0 (never negative, never double-sold).

Run against a DEV Supabase project only:
  set SUPABASE_URL=https://xxxx.supabase.co
  set SUPABASE_ANON_KEY=...
  set ADMIN_EMAIL=...
  set ADMIN_PASSWORD=...
  python -I scripts/concurrency_test.py
"""
import json
import os
import sys
import threading
import urllib.error
import urllib.request
import uuid

URL = os.environ.get("SUPABASE_URL", "").rstrip("/")
KEY = os.environ.get("SUPABASE_ANON_KEY", "")
EMAIL = os.environ.get("ADMIN_EMAIL", "")
PASSWORD = os.environ.get("ADMIN_PASSWORD", "")

if not all([URL, KEY, EMAIL, PASSWORD]):
    sys.exit("Set SUPABASE_URL, SUPABASE_ANON_KEY, ADMIN_EMAIL, ADMIN_PASSWORD first.")


def call(method, path, body=None, token=None, prefer=None):
    headers = {"apikey": KEY, "Content-Type": "application/json"}
    headers["Authorization"] = f"Bearer {token or KEY}"
    if prefer:
        headers["Prefer"] = prefer
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(URL + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode()
            return resp.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, raw


def must(status_body, what):
    status, body = status_body
    if status >= 300:
        sys.exit(f"FAILED during {what}: {status} {body}")
    return body


status, auth = call("POST", "/auth/v1/token?grant_type=password",
                    {"email": EMAIL, "password": PASSWORD})
if status != 200:
    sys.exit(f"Admin login failed: {status} {auth}")
token = auth["access_token"]

suffix = uuid.uuid4().hex[:8]
item = must(call("POST", "/rest/v1/catalog_items", {
    "name": f"CONC TEST {suffix}", "slug": f"conc-test-{suffix}",
    "kind": "dry_goods", "stock_quantity": 1, "is_published": False,
}, token, "return=representation"), "create item")[0]

order_ids = []
try:
    for n in (1, 2):
        order = must(call("POST", "/rest/v1/orders", {
            "customer_name": f"Conc {n}", "phone": "+919999999999", "total": 100,
        }, token, "return=representation"), "create order")[0]
        order_ids.append(order["id"])
        must(call("POST", "/rest/v1/order_items", {
            "order_id": order["id"], "item_id": item["id"], "qty": 1, "unit_price": 100,
        }, token), "create order item")

    results = {}
    barrier = threading.Barrier(2)

    def fire(oid):
        barrier.wait()
        results[oid] = call("POST", "/rest/v1/rpc/confirm_order", {"p_order_id": oid}, token)

    threads = [threading.Thread(target=fire, args=(o,)) for o in order_ids]
    [t.start() for t in threads]
    [t.join() for t in threads]

    successes = [o for o, (s, _) in results.items() if s < 300]
    failures = [(o, b) for o, (s, b) in results.items() if s >= 300]
    stock = must(call("GET", f"/rest/v1/catalog_items?id=eq.{item['id']}&select=stock_quantity",
                      token=token), "read stock")[0]["stock_quantity"]

    print(f"successes={len(successes)} failures={len(failures)} final_stock={stock}")
    for _, b in failures:
        print("  failure message:", b)

    ok = len(successes) == 1 and len(failures) == 1 and stock == 0
    print("PASS" if ok else "FAIL")
    exit_code = 0 if ok else 1
finally:
    # cleanup (ledger rows reference the item, so remove them first)
    call("DELETE", f"/rest/v1/stock_movements?item_id=eq.{item['id']}", token=token)
    for oid in order_ids:
        call("DELETE", f"/rest/v1/orders?id=eq.{oid}", token=token)
    call("DELETE", f"/rest/v1/catalog_items?id=eq.{item['id']}", token=token)

sys.exit(exit_code)
