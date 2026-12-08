"""P4-UAT authoritative buy/sell/COGS/concurrent/USD/settle against disposable PB.

Requires --pocketbase binary (0.40.4). Does NOT contact production.
"""
from __future__ import annotations

import argparse
import json
import os
import secrets
import shutil
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from pocketbase_test_users import ensure_superuser, signup_public_member

RESULTS: list[dict] = []


def _record(name: str, expected: str, actual: str, status: str) -> None:
    RESULTS.append(
        {
            "name": name,
            "expected": expected,
            "actual": actual,
            "status": status,
            "testFile": "server/tests/pocketbase_accounting_p4_final_test.py",
        }
    )
    print(f"{status} {name}: expected={expected} actual={actual}")


def _request(base, method, path, token=None, body=None):
    data = None if body is None else json.dumps(body).encode()
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = token
    req = urllib.request.Request(base + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=45) as resp:
            raw = resp.read().decode()
            return resp.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, raw


def _wait(base, proc):
    for _ in range(100):
        if proc.poll() is not None:
            raise RuntimeError("pb died early")
        try:
            st, _ = _request(base, "GET", "/api/health")
            if st == 200:
                return
        except Exception:
            pass
        time.sleep(0.25)
    raise RuntimeError("health timeout")


def _post(base, token, wsid, key, etype, payload, at="2026-06-15T12:00:00.000Z"):
    return _request(
        base,
        "POST",
        "/api/zar/accounting/post",
        token=token,
        body={
            "workspaceId": wsid,
            "idempotencyKey": key,
            "economicType": etype,
            "effectiveAt": at,
            "payload": payload,
        },
    )


def _list(base, token, collection, wsid):
    st, body = _request(
        base,
        "GET",
        f"/api/collections/{collection}/records?filter=(workspace='{wsid}')&perPage=200",
        token=token,
    )
    assert st == 200, body
    return body.get("items") or []


def _plain(data):
    if isinstance(data, str):
        return json.loads(data)
    return data or {}


def _seed(base, token, uid, wsid, suffix):
    for cid in ("main", "tehran", "shahrekord"):
        st, body = _request(
            base,
            "POST",
            "/api/zar/write/upsert",
            token=token,
            body={
                "collection": "zar_cashboxes",
                "id": cid,
                "workspaceId": wsid,
                "expectedRevision": 0,
                "idempotencyKey": f"p4f-cb-{cid}-{suffix}",
                "data": {
                    "id": cid,
                    "name": cid,
                    "archived": False,
                    "createdAt": "2026-06-01T00:00:00.000Z",
                    "updatedAt": "2026-06-01T00:00:00.000Z",
                    "createdBy": uid,
                },
            },
        )
        assert st == 200, body
    st, body = _request(
        base,
        "POST",
        "/api/zar/write/upsert",
        token=token,
        body={
            "collection": "zar_people",
            "id": "person1",
            "workspaceId": wsid,
            "expectedRevision": 0,
            "idempotencyKey": f"p4f-p-person1-{suffix}",
            "data": {
                "id": "person1",
                "displayName": "Supplier",
                "archived": False,
                "createdAt": "2026-06-01T00:00:00.000Z",
                "updatedAt": "2026-06-01T00:00:00.000Z",
                "createdBy": uid,
            },
        },
    )
    assert st == 200, body
    st, body = _request(
        base,
        "POST",
        "/api/zar/period/lock",
        token=token,
        body={
            "workspaceId": wsid,
            "id": "period-p4f-open",
            "label": "P4-Final open H2",
            "startsAt": "2026-06-01T00:00:00.000Z",
            "endsAt": "2026-12-31T23:59:59.000Z",
            "locked": False,
        },
    )
    assert st == 200, body


def _open_obl(obls, *, trade_id, asset_key=None, kind=None, direction=None):
    for o in obls:
        d = _plain(o.get("data"))
        if trade_id and d.get("linkedTradeId") != trade_id:
            continue
        if asset_key and d.get("assetIdentityKey") != asset_key:
            continue
        if kind and d.get("economicKind") != kind:
            continue
        if direction and d.get("direction") != direction:
            continue
        rem = str(d.get("remainingQuantity") or "0")
        if rem in ("0", "0.0") or rem.startswith("0.0") and set(rem.replace(".", "")) <= {"0"}:
            # still return closed rows when caller wants id before delivery? skip closed
            continue
        return o, d
    return None, None


def _rem(obls, **kwargs):
    _, d = _open_obl(obls, **kwargs)
    return str(d.get("remainingQuantity")) if d else "0"


def _layer(layers, key):
    for r in layers:
        d = _plain(r.get("data"))
        if r.get("assetIdentityKey") == key or d.get("assetIdentityKey") == key:
            return d
    return {}


def _journal_amounts(journals, prefix):
    cogs = rev = "0"
    for j in journals:
        jd = _plain(j.get("data"))
        if not str(jd.get("documentNumber", "")).startswith(prefix):
            continue
        for line in jd.get("lines") or []:
            role = line.get("accountRole")
            if role == "cogs":
                cogs = str(line.get("debitToman") or "0")
            if role == "revenue_sales":
                rev = str(line.get("creditToman") or "0")
    return cogs, rev


def run(pocketbase: Path) -> int:
    root = Path(__file__).resolve().parents[2]
    port = 18344
    base = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="titan-p4f-") as tmp:
        tmp_p = Path(tmp)
        data = tmp_p / "pb_data"
        mig = tmp_p / "pb_migrations"
        hooks = tmp_p / "pb_hooks"
        log = tmp_p / "pb.log"
        shutil.copytree(root / "server" / "pb_migrations", mig)
        shutil.copytree(root / "server" / "pb_hooks", hooks)
        subprocess.check_call(
            [str(pocketbase), "migrate", "up", f"--dir={data}", f"--migrationsDir={mig}"],
            cwd=str(root),
        )
        (data / "zar_accounting_foundation.enabled").write_text("1", encoding="utf-8")
        ensure_superuser(pocketbase, data)
        env = os.environ.copy()
        env["ZAR_ACCOUNTING_FOUNDATION"] = "1"

        def start():
            lf = log.open("w", encoding="utf-8")
            proc = subprocess.Popen(
                [
                    str(pocketbase),
                    "serve",
                    f"--http=127.0.0.1:{port}",
                    f"--dir={data}",
                    f"--migrationsDir={mig}",
                    f"--hooksDir={hooks}",
                    "--hooksWatch=false",
                ],
                cwd=str(root),
                stdout=lf,
                stderr=subprocess.STDOUT,
                env=env,
                text=True,
            )
            _wait(base, proc)
            return proc, lf

        proc, lf = start()
        try:
            suffix = secrets.token_hex(4)
            uid, token = signup_public_member(
                base,
                email=f"p4f-{suffix}@example.test",
                password=f"P4f-{suffix}-Aa1!",
            )
            st, ws = _request(
                base,
                "POST",
                "/api/zar/bootstrap/workspace",
                token=token,
                body={"displayName": "P4 Final UAT"},
            )
            assert st == 200, ws
            wsid = ws["workspaceId"]
            _seed(base, token, uid, wsid, suffix)
            st, body = _post(
                base,
                token,
                wsid,
                "seed-open-cash",
                "opening",
                {"amountToman": "10000000000", "cashboxId": "main"},
                at="2026-06-10T12:00:00.000Z",
            )
            assert st == 200, body

            # —— A ——
            st, body = _post(
                base,
                token,
                wsid,
                "a-trade",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "buy",
                    "assetIdentityKey": "gold:750",
                    "quantity": "100",
                    "amountToman": "1000000000",
                    "tradeId": "trade-a",
                },
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            asset_obl, _ = _open_obl(
                obls, trade_id="trade-a", asset_key="gold:750"
            )
            assert asset_obl, "missing asset obligation A"
            st, body = _post(
                base,
                token,
                wsid,
                "a-dlv40",
                "delivery",
                {
                    "obligationId": asset_obl["id"],
                    "quantity": "40",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-06-16T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            layers = _list(base, token, "zar_accounting_cost_basis", wsid)
            layer = _layer(layers, "gold:750")
            ap = _rem(obls, trade_id="trade-a", kind="recognizedPayable")
            exe = _rem(
                obls,
                trade_id="trade-a",
                kind="executoryTrade",
                asset_key="currency:TOMAN",
            )
            gold_rem = _rem(obls, trade_id="trade-a", asset_key="gold:750")
            total_pay = str(int(ap) + int(exe))
            _record(
                "A inventory carrying",
                "400000000",
                str(layer.get("carryingCostToman")),
                "PASS" if str(layer.get("carryingCostToman")) == "400000000" else "FAIL",
            )
            _record(
                "A recognized AP",
                "400000000",
                ap,
                "PASS" if ap == "400000000" else "FAIL",
            )
            _record(
                "A unrecognized commitment",
                "600000000",
                exe,
                "PASS" if exe == "600000000" else "FAIL",
            )
            _record(
                "A total remaining payment",
                "1000000000",
                total_pay,
                "PASS" if total_pay == "1000000000" else "FAIL",
            )
            _record(
                "A remaining gold delivery",
                "60",
                gold_rem,
                "PASS" if gold_rem == "60" else "FAIL",
            )
            moves = _list(base, token, "zar_accounting_movements", wsid)
            phys = "0"
            for m in moves:
                md = _plain(m.get("data"))
                if md.get("assetIdentityKey") != "gold:750":
                    continue
                if md.get("cashboxId") != "main":
                    continue
                if (md.get("ownership") or "owned") != "owned":
                    continue
                dlt = str(md.get("quantityDelta") or "0")
                if dlt.startswith("-"):
                    phys = str(int(float(phys) * 1000) - int(float(dlt[1:]) * 1000))
                    # keep simple integer grams for this scenario
                else:
                    phys = str(int(float(phys)) + int(float(dlt)))
            # recompute simply for integer grams
            phys_i = 0
            for m in moves:
                md = _plain(m.get("data"))
                if (
                    md.get("assetIdentityKey") == "gold:750"
                    and md.get("cashboxId") == "main"
                    and (md.get("ownership") or "owned") == "owned"
                ):
                    phys_i += int(float(str(md.get("quantityDelta"))))
            _record(
                "A physical gold",
                "40",
                str(phys_i),
                "PASS" if phys_i == 40 else "FAIL",
            )

            # —— B ——
            st, body = _post(
                base,
                token,
                wsid,
                "b-trade",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "buy",
                    "assetIdentityKey": "gold:750",
                    "quantity": "100",
                    "amountToman": "1000000000",
                    "tradeId": "trade-b",
                },
                at="2026-07-01T12:00:00.000Z",
            )
            assert st == 200, body
            st, body = _post(
                base,
                token,
                wsid,
                "b-prepay",
                "supplierPrepayment",
                {
                    "personId": "person1",
                    "cashboxId": "main",
                    "amountToman": "300000000",
                    "tradeId": "trade-b",
                },
                at="2026-07-01T13:00:00.000Z",
            )
            assert st == 200, body
            # need cash for prepay — open TOMAN first
            # If fail, seed opening then retry? Opening before prepay.
            if st != 200:
                pass
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            b_asset, _ = _open_obl(obls, trade_id="trade-b", asset_key="gold:750")
            st, body = _post(
                base,
                token,
                wsid,
                "b-dlv40",
                "delivery",
                {
                    "obligationId": b_asset["id"],
                    "quantity": "40",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-07-02T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            layers = _list(base, token, "zar_accounting_cost_basis", wsid)
            # layer is shared MWA pool for gold:750 — carrying includes A+B
            ap_b = _rem(obls, trade_id="trade-b", kind="recognizedPayable")
            exe_b = _rem(
                obls,
                trade_id="trade-b",
                kind="executoryTrade",
                asset_key="currency:TOMAN",
            )
            adv_b = _rem(obls, trade_id="trade-b", kind="supplierPrepayment")
            # Inventory portion for B alone is 400M; pool carrying is cumulative.
            _record(
                "B recognized AP",
                "100000000",
                ap_b,
                "PASS" if ap_b == "100000000" else "FAIL",
            )
            _record(
                "B supplier advance remaining",
                "0",
                adv_b,
                "PASS" if adv_b == "0" else "FAIL",
            )
            _record(
                "B unrecognized commitment",
                "600000000",
                exe_b,
                "PASS" if exe_b == "600000000" else "FAIL",
            )
            total_b = str(int(ap_b or "0") + int(exe_b or "0"))
            _record(
                "B total remaining payment",
                "700000000",
                total_b,
                "PASS" if total_b == "700000000" else "FAIL",
            )

            # Complete remaining delivery + payment for B
            st, body = _post(
                base,
                token,
                wsid,
                "b-dlv60",
                "delivery",
                {
                    "obligationId": b_asset["id"],
                    "quantity": "60",
                    "cashboxId": "main",
                    "transferControl": True,
                    "settleAmountToman": "700000000",
                },
                at="2026-07-03T12:00:00.000Z",
            )
            _record(
                "B complete remaining delivery+pay HTTP",
                "200",
                str(st) if st == 200 else f"{st}:{body}",
                "PASS" if st == 200 else "FAIL",
            )
            if st == 200:
                obls = _list(base, token, "zar_accounting_obligations", wsid)
                open_b = [
                    o
                    for o in obls
                    if _plain(o.get("data")).get("linkedTradeId") == "trade-b"
                    and str(_plain(o.get("data")).get("remainingQuantity") or "0")
                    not in ("0", "0.0")
                    and not str(_plain(o.get("data")).get("remainingQuantity") or "0").startswith(
                        "0.000"
                    )
                ]
                # filter truly open
                open_b = [
                    o
                    for o in obls
                    if _plain(o.get("data")).get("linkedTradeId") == "trade-b"
                    and float(_plain(o.get("data")).get("remainingQuantity") or 0) != 0
                ]
                _record(
                    "B trade obligations reconcile to zero",
                    "0 open",
                    str(len(open_b)),
                    "PASS" if len(open_b) == 0 else "FAIL",
                )

            # —— C WAC on gold:999 ——
            for key, qty, cost, at in (
                ("c-open1", "100", "1000000000", "2026-08-01T12:00:00.000Z"),
                ("c-open2", "50", "600000000", "2026-08-02T12:00:00.000Z"),
            ):
                st, body = _post(
                    base,
                    token,
                    wsid,
                    key,
                    "openingInventory",
                    {
                        "cashboxId": "main",
                        "assetIdentityKey": "gold:999",
                        "quantity": qty,
                        "carryingCostToman": cost,
                    },
                    at=at,
                )
                assert st == 200, body
            st, body = _post(
                base,
                token,
                wsid,
                "c-sell-trade",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "sell",
                    "assetIdentityKey": "gold:999",
                    "quantity": "30",
                    "amountToman": "390000000",
                    "tradeId": "trade-c",
                },
                at="2026-08-03T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            sell_obl, _ = _open_obl(obls, trade_id="trade-c", asset_key="gold:999")
            st, body = _post(
                base,
                token,
                wsid,
                "c-sell-dlv",
                "delivery",
                {
                    "obligationId": sell_obl["id"],
                    "quantity": "30",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-08-03T13:00:00.000Z",
            )
            assert st == 200, body
            layers = _list(base, token, "zar_accounting_cost_basis", wsid)
            layer999 = _layer(layers, "gold:999")
            journals = _list(base, token, "zar_accounting_journals", wsid)
            cogs, rev = _journal_amounts(journals, "DLV-SELL")
            # Filter to trade-c sale journal only if multiple
            cogs_c = cogs
            rev_c = rev
            for j in journals:
                jd = _plain(j.get("data"))
                if not str(jd.get("documentNumber", "")).startswith("DLV-SELL"):
                    continue
                # last gold:999 sale is fine for single C sale
                for line in jd.get("lines") or []:
                    if line.get("accountRole") == "cogs":
                        cogs_c = str(line.get("debitToman") or "0")
                    if line.get("accountRole") == "revenue_sales":
                        rev_c = str(line.get("creditToman") or "0")
            profit = str(int(rev_c) - int(cogs_c)) if rev_c.isdigit() and cogs_c.isdigit() else "?"
            _record(
                "C remaining qty",
                "120",
                str(layer999.get("remainingQuantity")),
                "PASS" if str(layer999.get("remainingQuantity")) == "120" else "FAIL",
            )
            _record(
                "C carrying",
                "1280000000",
                str(layer999.get("carryingCostToman")),
                "PASS" if str(layer999.get("carryingCostToman")) == "1280000000" else "FAIL",
            )
            _record(
                "C COGS",
                "320000000",
                cogs_c,
                "PASS" if cogs_c == "320000000" else "FAIL",
            )
            _record(
                "C revenue",
                "390000000",
                rev_c,
                "PASS" if rev_c == "390000000" else "FAIL",
            )
            _record(
                "C gross profit",
                "70000000",
                profit,
                "PASS" if profit == "70000000" else "FAIL",
            )

            # Restart PB and verify C persisted
            proc.terminate()
            try:
                proc.wait(timeout=8)
            except Exception:
                proc.kill()
            lf.close()
            proc, lf = start()
            layers2 = _list(base, token, "zar_accounting_cost_basis", wsid)
            layer999b = _layer(layers2, "gold:999")
            _record(
                "C after restart carrying",
                "1280000000",
                str(layer999b.get("carryingCostToman")),
                "PASS"
                if str(layer999b.get("carryingCostToman")) == "1280000000"
                else "FAIL",
            )
            _record(
                "C after restart qty",
                "120",
                str(layer999b.get("remainingQuantity")),
                "PASS" if str(layer999b.get("remainingQuantity")) == "120" else "FAIL",
            )

            # —— D concurrent ——
            st, body = _post(
                base,
                token,
                wsid,
                "d-open",
                "openingInventory",
                {
                    "cashboxId": "main",
                    "assetIdentityKey": "gold:900",
                    "quantity": "100",
                    "carryingCostToman": "500000000",
                },
                at="2026-09-01T12:00:00.000Z",
            )
            assert st == 200, body
            for i, key in enumerate(("d-sell-a", "d-sell-b")):
                st, body = _post(
                    base,
                    token,
                    wsid,
                    f"{key}-trade",
                    "tradeAgreement",
                    {
                        "personId": "person1",
                        "side": "sell",
                        "assetIdentityKey": "gold:900",
                        "quantity": "80",
                        "amountToman": "800000000",
                        "tradeId": f"trade-d-{i}",
                    },
                    at="2026-09-02T12:00:00.000Z",
                )
                assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            sell_a, _ = _open_obl(obls, trade_id="trade-d-0", asset_key="gold:900")
            sell_b, _ = _open_obl(obls, trade_id="trade-d-1", asset_key="gold:900")

            def try_sell(obl_id, key):
                return _post(
                    base,
                    token,
                    wsid,
                    key,
                    "delivery",
                    {
                        "obligationId": obl_id,
                        "quantity": "80",
                        "cashboxId": "main",
                        "transferControl": True,
                    },
                    at="2026-09-02T13:00:00.000Z",
                )

            with ThreadPoolExecutor(max_workers=2) as pool:
                f1 = pool.submit(try_sell, sell_a["id"], "d-dlv-a")
                f2 = pool.submit(try_sell, sell_b["id"], "d-dlv-b")
                r1 = f1.result()
                r2 = f2.result()
            oks = sum(1 for st, _ in (r1, r2) if st == 200)
            fails = sum(1 for st, _ in (r1, r2) if st >= 400)
            layers = _list(base, token, "zar_accounting_cost_basis", wsid)
            layer900 = _layer(layers, "gold:900")
            rem900 = str(layer900.get("remainingQuantity") or "?")
            _record(
                "D concurrent exclusivity",
                "1 ok + >=1 reject; rem=20",
                f"ok={oks} reject={fails} rem={rem900} r1={r1[0]} r2={r2[0]}",
                "PASS" if oks == 1 and fails >= 1 and rem900 == "20" else "FAIL",
            )

            # —— E USD ——
            st, body = _post(
                base,
                token,
                wsid,
                "e-buy-trade",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "buy",
                    "assetIdentityKey": "currency:USD",
                    "quantity": "1000",
                    "amountToman": "100000000",
                    "tradeId": "trade-e-buy",
                },
                at="2026-10-01T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            usd_buy, _ = _open_obl(
                obls, trade_id="trade-e-buy", asset_key="currency:USD"
            )
            st, body = _post(
                base,
                token,
                wsid,
                "e-buy-dlv",
                "delivery",
                {
                    "obligationId": usd_buy["id"],
                    "quantity": "1000",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-10-01T13:00:00.000Z",
            )
            assert st == 200, body
            st, body = _post(
                base,
                token,
                wsid,
                "e-sell-trade",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "sell",
                    "assetIdentityKey": "currency:USD",
                    "quantity": "400",
                    "amountToman": "44000000",
                    "tradeId": "trade-e-sell",
                },
                at="2026-10-02T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            usd_sell, _ = _open_obl(
                obls, trade_id="trade-e-sell", asset_key="currency:USD"
            )
            st, body = _post(
                base,
                token,
                wsid,
                "e-sell-dlv",
                "delivery",
                {
                    "obligationId": usd_sell["id"],
                    "quantity": "400",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-10-02T13:00:00.000Z",
            )
            assert st == 200, body
            layers = _list(base, token, "zar_accounting_cost_basis", wsid)
            layer_usd = _layer(layers, "currency:USD")
            journals = _list(base, token, "zar_accounting_journals", wsid)
            # find USD sale COGS/rev
            cogs_e = rev_e = "0"
            for j in journals:
                jd = _plain(j.get("data"))
                if not str(jd.get("documentNumber", "")).startswith("DLV-SELL"):
                    continue
                for line in jd.get("lines") or []:
                    if line.get("accountRole") == "cogs":
                        cogs_e = str(line.get("debitToman") or "0")
                    if line.get("accountRole") == "revenue_sales":
                        rev_e = str(line.get("creditToman") or "0")
            # Last sell may be D or E — filter by checking inventory_fx credit
            for j in journals:
                jd = _plain(j.get("data"))
                roles = [ln.get("accountRole") for ln in (jd.get("lines") or [])]
                if "inventory_fx" in roles and str(jd.get("documentNumber", "")).startswith(
                    "DLV-SELL"
                ):
                    for line in jd.get("lines") or []:
                        if line.get("accountRole") == "cogs":
                            cogs_e = str(line.get("debitToman") or "0")
                        if line.get("accountRole") == "revenue_sales":
                            rev_e = str(line.get("creditToman") or "0")
            margin = (
                str(int(rev_e) - int(cogs_e))
                if rev_e.isdigit() and cogs_e.isdigit()
                else "?"
            )
            _record(
                "E remaining USD",
                "600",
                str(layer_usd.get("remainingQuantity")),
                "PASS" if str(layer_usd.get("remainingQuantity")) == "600" else "FAIL",
            )
            _record(
                "E carrying remaining",
                "60000000",
                str(layer_usd.get("carryingCostToman")),
                "PASS" if str(layer_usd.get("carryingCostToman")) == "60000000" else "FAIL",
            )
            _record(
                "E allocated COGS",
                "40000000",
                cogs_e,
                "PASS" if cogs_e == "40000000" else "FAIL",
            )
            _record(
                "E revenue",
                "44000000",
                rev_e,
                "PASS" if rev_e == "44000000" else "FAIL",
            )
            _record(
                "E trading margin",
                "4000000",
                margin,
                "PASS" if margin == "4000000" else "FAIL",
            )

            # —— F partial delivery + full pay ——
            # ensure cash
            _post(
                base,
                token,
                wsid,
                "f-open-cash",
                "opening",
                {"amountToman": "5000000000", "cashboxId": "main"},
                at="2026-06-11T12:00:00.000Z",
            )
            st, body = _post(
                base,
                token,
                wsid,
                "f-trade",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "buy",
                    "assetIdentityKey": "gold:875",
                    "quantity": "100",
                    "amountToman": "1000000000",
                    "tradeId": "trade-f",
                },
                at="2026-11-01T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            f_asset, _ = _open_obl(obls, trade_id="trade-f", asset_key="gold:875")
            st, body = _post(
                base,
                token,
                wsid,
                "f-dlv40-payall",
                "delivery",
                {
                    "obligationId": f_asset["id"],
                    "quantity": "40",
                    "cashboxId": "main",
                    "transferControl": True,
                    "settleAmountToman": "1000000000",
                },
                at="2026-11-02T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            layers = _list(base, token, "zar_accounting_cost_basis", wsid)
            layer_f = _layer(layers, "gold:875")
            ap_f = _rem(obls, trade_id="trade-f", kind="recognizedPayable")
            adv_f = _rem(obls, trade_id="trade-f", kind="supplierPrepayment")
            gold_f = _rem(obls, trade_id="trade-f", asset_key="gold:875")
            _record(
                "F inventory after partial+full pay",
                "400000000",
                str(layer_f.get("carryingCostToman")),
                "PASS" if str(layer_f.get("carryingCostToman")) == "400000000" else "FAIL",
            )
            _record(
                "F recognized AP",
                "0",
                ap_f,
                "PASS" if ap_f == "0" else "FAIL",
            )
            _record(
                "F supplier advance",
                "600000000",
                adv_f,
                "PASS" if adv_f == "600000000" else "FAIL",
            )
            _record(
                "F remaining delivery",
                "60",
                gold_f,
                "PASS" if gold_f == "60" else "FAIL",
            )
            st, body = _post(
                base,
                token,
                wsid,
                "f-dlv60",
                "delivery",
                {
                    "obligationId": f_asset["id"],
                    "quantity": "60",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-11-03T12:00:00.000Z",
            )
            assert st == 200, body
            obls = _list(base, token, "zar_accounting_obligations", wsid)
            open_f = [
                o
                for o in obls
                if _plain(o.get("data")).get("linkedTradeId") == "trade-f"
                and float(_plain(o.get("data")).get("remainingQuantity") or 0) != 0
            ]
            _record(
                "F final reconcile zero",
                "0 open",
                str(len(open_f)),
                "PASS" if len(open_f) == 0 else "FAIL",
            )

            fails_any = any(r["status"] == "FAIL" for r in RESULTS)
            out = {"results": RESULTS, "failCount": sum(1 for r in RESULTS if r["status"] == "FAIL")}
            print(json.dumps(out, ensure_ascii=False, indent=2))
            out_path = root / "docs" / "stabilization" / "P4-UAT-PB-HTTP-RESULTS.json"
            out_path.parent.mkdir(parents=True, exist_ok=True)
            out_path.write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
            return 1 if fails_any else 0
        finally:
            try:
                proc.terminate()
                proc.wait(timeout=8)
            except Exception:
                try:
                    proc.kill()
                except Exception:
                    pass
            try:
                lf.close()
            except Exception:
                pass


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True)
    args = parser.parse_args()
    pocketbase = Path(args.pocketbase).resolve()
    if not pocketbase.is_file():
        raise SystemExit(f"PocketBase not found: {pocketbase}")
    raise SystemExit(run(pocketbase))


if __name__ == "__main__":
    main()
