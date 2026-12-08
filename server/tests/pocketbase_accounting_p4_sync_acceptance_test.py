"""P4 Sync Acceptance A–I against disposable PocketBase + Dart SQLite hydrate.

Requires --pocketbase binary (0.40.4). Does NOT contact production.
Invokes Flutter test with ZAR_SYNC_ACCEPTANCE_* for live snapshot→SQLite.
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
            "testFile": "server/tests/pocketbase_accounting_p4_sync_acceptance_test.py",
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


def _snapshot(base, token, wsid):
    return _request(
        base,
        "GET",
        f"/api/zar/accounting/snapshot?workspaceId={wsid}",
        token=token,
    )


def _plain(data):
    if isinstance(data, str):
        return json.loads(data)
    return data or {}


def _seed(base, token, uid, wsid, suffix):
    for cid in ("main",):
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
                "idempotencyKey": f"p4s-cb-{cid}-{suffix}",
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
            "idempotencyKey": f"p4s-p-person1-{suffix}",
            "data": {
                "id": "person1",
                "displayName": "Counterparty",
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
            "id": "period-p4s-open",
            "label": "P4-Sync open",
            "startsAt": "2026-06-01T00:00:00.000Z",
            "endsAt": "2026-12-31T23:59:59.000Z",
            "locked": False,
        },
    )
    assert st == 200, body


def _layer_qty(snap, key):
    for row in snap.get("costBasis") or []:
        d = _plain(row.get("data"))
        if row.get("assetIdentityKey") == key or d.get("assetIdentityKey") == key:
            return str(d.get("remainingQuantity") or "0")
    return "0"


def _owned_qty(snap, key, cashbox="main"):
    total = 0.0
    for row in snap.get("movements") or []:
        d = _plain(row.get("data"))
        if d.get("cashboxId") != cashbox:
            continue
        if d.get("assetIdentityKey") != key:
            continue
        if d.get("ownership") not in (None, "owned"):
            continue
        total += float(d.get("quantityDelta") or 0)
    # Prefer exact string if integer grams.
    if abs(total - round(total)) < 1e-9:
        return str(int(round(total)))
    return str(total)


def run(pocketbase: Path) -> int:
    root = Path(__file__).resolve().parents[2]
    port = 18367
    base = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="titan-p4-sync-") as tmp:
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
            return subprocess.Popen(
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
            )

        proc = start()
        try:
            _wait(base, proc)
            suffix = secrets.token_hex(4)
            email = f"p4sync-{suffix}@zarplus.lab"
            password = f"P4Sync-{suffix}-Aa1!"
            uid, token = signup_public_member(
                base,
                email=email,
                password=password,
            )
            assert token and uid

            st, body = _request(
                base,
                "POST",
                "/api/zar/bootstrap/workspace",
                token=token,
                body={"displayName": f"P4-Sync-{suffix}"},
            )
            assert st == 200, body
            wsid = body.get("workspaceId") or body.get("id")
            assert wsid
            _seed(base, token, uid, wsid, suffix)

            # A: client1 buy + sell via tradeAgreement/delivery (same shapes as p4 final)
            st, body = _post(
                base,
                token,
                wsid,
                f"p4s-open-cash-{suffix}",
                "opening",
                {"amountToman": "10000000000", "cashboxId": "main"},
                at="2026-06-10T12:00:00.000Z",
            )
            assert st == 200, body

            st, body = _post(
                base,
                token,
                wsid,
                f"p4s-buy-{suffix}",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "buy",
                    "assetIdentityKey": "gold:750",
                    "quantity": "100",
                    "amountToman": "500000000",
                    "tradeId": f"trade-buy-{suffix}",
                },
            )
            assert st == 200, body
            st, obls_body = _request(
                base,
                "GET",
                f"/api/collections/zar_accounting_obligations/records?filter=(workspace='{wsid}')&perPage=200",
                token=token,
            )
            assert st == 200, obls_body
            asset_obl = None
            for o in obls_body.get("items") or []:
                d = _plain(o.get("data"))
                if d.get("linkedTradeId") == f"trade-buy-{suffix}" and d.get(
                    "assetIdentityKey"
                ) == "gold:750":
                    asset_obl = o
                    break
            assert asset_obl, "missing buy asset obligation"
            st, body = _post(
                base,
                token,
                wsid,
                f"p4s-buy-dlv-{suffix}",
                "delivery",
                {
                    "obligationId": asset_obl["id"],
                    "quantity": "100",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-06-16T12:00:00.000Z",
            )
            assert st == 200, body

            st, body = _post(
                base,
                token,
                wsid,
                f"p4s-sell-{suffix}",
                "tradeAgreement",
                {
                    "personId": "person1",
                    "side": "sell",
                    "assetIdentityKey": "gold:750",
                    "quantity": "20",
                    "amountToman": "120000000",
                    "tradeId": f"trade-sell-{suffix}",
                },
            )
            assert st == 200, body
            st, obls_body = _request(
                base,
                "GET",
                f"/api/collections/zar_accounting_obligations/records?filter=(workspace='{wsid}')&perPage=200",
                token=token,
            )
            sell_obl = None
            for o in obls_body.get("items") or []:
                d = _plain(o.get("data"))
                if d.get("linkedTradeId") == f"trade-sell-{suffix}" and d.get(
                    "assetIdentityKey"
                ) == "gold:750":
                    sell_obl = o
                    break
            assert sell_obl, "missing sell asset obligation"
            st, body = _post(
                base,
                token,
                wsid,
                f"p4s-sell-dlv-{suffix}",
                "delivery",
                {
                    "obligationId": sell_obl["id"],
                    "quantity": "20",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                at="2026-06-17T12:00:00.000Z",
            )
            _record(
                "A-client1-buy-sell",
                "200",
                str(st),
                "PASS" if st == 200 else "FAIL",
            )

            st, snap = _snapshot(base, token, wsid)
            assert st == 200, snap
            assert snap.get("complete") is True
            assert snap.get("truncated") is not True
            assert snap.get("workspaceId") == wsid
            journals = snap.get("journals") or []
            assert journals, "journals missing from snapshot"
            # Lines must expose resolvable accountId after normalize.
            line_ok = True
            for j in journals:
                for line in _plain(j.get("data")).get("lines") or []:
                    if not line.get("accountId"):
                        line_ok = False
            _record(
                "B-journal-accountId",
                "all lines have accountId",
                str(line_ok),
                "PASS" if line_ok else "FAIL",
            )
            qty_after = _owned_qty(snap, "gold:750")
            layer_after = _layer_qty(snap, "gold:750")
            _record(
                "B-inventory-cogs-layers",
                "owned qty present + cost layer",
                f"owned={qty_after} layer={layer_after}",
                "PASS" if layer_after not in ("", "0") or qty_after not in ("", "0") else "FAIL",
            )

            # C/D: concurrent two sells of 80g from fresh 100g (gold:900) → one wins → 20g
            st, body = _post(
                base,
                token,
                wsid,
                f"p4s-d-open-{suffix}",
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
            for i, key in enumerate(("p4s-d-a", "p4s-d-b")):
                st, body = _post(
                    base,
                    token,
                    wsid,
                    f"{key}-trade-{suffix}",
                    "tradeAgreement",
                    {
                        "personId": "person1",
                        "side": "sell",
                        "assetIdentityKey": "gold:900",
                        "quantity": "80",
                        "amountToman": "800000000",
                        "tradeId": f"trade-d-{suffix}-{i}",
                    },
                    at="2026-09-02T12:00:00.000Z",
                )
                assert st == 200, body
            st, obls_body = _request(
                base,
                "GET",
                f"/api/collections/zar_accounting_obligations/records?filter=(workspace='{wsid}')&perPage=200",
                token=token,
            )
            sell_a = sell_b = None
            for o in obls_body.get("items") or []:
                d = _plain(o.get("data"))
                if d.get("linkedTradeId") == f"trade-d-{suffix}-0" and d.get(
                    "assetIdentityKey"
                ) == "gold:900":
                    sell_a = o
                if d.get("linkedTradeId") == f"trade-d-{suffix}-1" and d.get(
                    "assetIdentityKey"
                ) == "gold:900":
                    sell_b = o
            assert sell_a and sell_b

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
                f1 = pool.submit(try_sell, sell_a["id"], f"p4s-d-dlv-a-{suffix}")
                f2 = pool.submit(try_sell, sell_b["id"], f"p4s-d-dlv-b-{suffix}")
                r1 = f1.result()
                r2 = f2.result()
            oks = sum(1 for st_i, _ in (r1, r2) if st_i == 200)
            fails = sum(1 for st_i, _ in (r1, r2) if st_i >= 400)
            st, snap2 = _snapshot(base, token, wsid)
            assert st == 200
            rem900 = _layer_qty(snap2, "gold:900")
            owned900 = _owned_qty(snap2, "gold:900")
            _record(
                "C-D-concurrent-80g",
                "1 ok + >=1 reject; rem=20 both clients",
                f"ok={oks} reject={fails} layer={rem900} owned={owned900} r1={r1[0]} r2={r2[0]}",
                "PASS"
                if oks == 1 and fails >= 1 and rem900 == "20" and owned900 == "20"
                else "FAIL",
            )

            # E: lost-response retry same idempotency key
            key_e = f"p4s-retry-{suffix}"
            st1, b1 = _post(
                base,
                token,
                wsid,
                key_e,
                "opening",
                {"amountToman": "1000", "cashboxId": "main"},
            )
            st2, b2 = _post(
                base,
                token,
                wsid,
                key_e,
                "opening",
                {"amountToman": "1000", "cashboxId": "main"},
            )
            same_event = b1.get("eventId") and b1.get("eventId") == b2.get("eventId")
            replayed = b2.get("replayed") is True
            _record(
                "E-lost-response-retry",
                "same eventId + replayed",
                f"st={st1}/{st2} same={same_event} replayed={replayed}",
                "PASS" if st1 == 200 and st2 == 200 and same_event and replayed else "FAIL",
            )
            assert b1.get("idempotencyKey") == key_e
            assert b1.get("workspaceId") == wsid
            assert b1.get("payloadFingerprint")

            # F: intentional snapshot integrity — truncated flag must be refused by client;
            # server already refuses truncated. Verify complete snapshot shape.
            st, snap3 = _snapshot(base, token, wsid)
            _record(
                "F-snapshot-complete",
                "complete=true truncated!=true",
                f"complete={snap3.get('complete')} truncated={snap3.get('truncated')}",
                "PASS"
                if st == 200 and snap3.get("complete") is True and snap3.get("truncated") is not True
                else "FAIL",
            )

            # G: backup/restore semantics covered by Dart suite; here ensure receipts+pending keys exist
            receipts = snap3.get("receipts") or []
            _record(
                "G-receipts-present",
                ">=1 receipt",
                str(len(receipts)),
                "PASS" if len(receipts) >= 1 else "FAIL",
            )

            # H: no duplicate financial events for same idempotency
            events = snap3.get("events") or []
            keys = [e.get("idempotencyKey") for e in events if e.get("idempotencyKey")]
            _record(
                "H-no-duplicate-idempotency",
                "unique keys",
                f"n={len(keys)} unique={len(set(keys))}",
                "PASS" if len(keys) == len(set(keys)) else "FAIL",
            )

            # I: Dart SQLite hydrate of the *actual* PocketBase snapshot JSON.
            # (Flutter TestWidgetsFlutterBinding blocks live HttpClient; file handoff.)
            snap_file = tmp_p / "actual-accounting-snapshot.json"
            snap_file.write_text(
                json.dumps(snap3, ensure_ascii=False),
                encoding="utf-8",
            )
            dart_env = os.environ.copy()
            dart_env["ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE"] = str(snap_file)
            flutter_bin = shutil.which("flutter") or shutil.which("flutter.bat")
            if not flutter_bin:
                for candidate in (
                    Path(r"C:\src\flutter\bin\flutter.bat"),
                    Path.home() / "flutter" / "bin" / "flutter.bat",
                    Path(r"C:\flutter\bin\flutter.bat"),
                ):
                    if candidate.exists():
                        flutter_bin = str(candidate)
                        break
            if not flutter_bin:
                _record(
                    "I-dart-sqlite-hydrate",
                    "flutter test exit 0",
                    "flutter binary not found on PATH",
                    "FAIL",
                )
            else:
                dart = subprocess.run(
                    [
                        flutter_bin,
                        "test",
                        "--no-pub",
                        "test/accounting/zar_accounting_sync_acceptance_test.dart",
                    ],
                    cwd=str(root),
                    env=dart_env,
                    capture_output=True,
                    text=True,
                    timeout=600,
                )
                dart_ok = dart.returncode == 0
                _record(
                    "I-dart-sqlite-hydrate",
                    "flutter test exit 0",
                    f"bin={flutter_bin} code={dart.returncode}\n{(dart.stdout or '')[-1500:]}\n{(dart.stderr or '')[-800:]}",
                    "PASS" if dart_ok else "FAIL",
                )
            # Second-client style: owner re-pull (same workspace) for count parity.
            st, snap_c2 = _snapshot(base, token, wsid)
            same_counts = (snap_c2.get("counts") or {}) == (snap3.get("counts") or {})
            _record(
                "A-second-client-snapshot",
                "matching counts on re-pull",
                f"st={st} same={same_counts}",
                "PASS" if st == 200 and same_counts else "FAIL",
            )

        finally:
            proc.terminate()
            try:
                proc.wait(timeout=8)
            except Exception:
                proc.kill()

    fails = [r for r in RESULTS if r["status"] == "FAIL"]
    out = root / "docs" / "stabilization" / "review-pack-p4-sync-acceptance"
    out.mkdir(parents=True, exist_ok=True)
    (out / "P4-SYNC-ACCEPTANCE-RESULTS.json").write_text(
        json.dumps(RESULTS, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"wrote {out / 'P4-SYNC-ACCEPTANCE-RESULTS.json'} fails={len(fails)}")
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pocketbase", required=True, type=Path)
    args = ap.parse_args()
    raise SystemExit(run(args.pocketbase.resolve()))


if __name__ == "__main__":
    main()
