"""Live lab probe for device-acceptance financial Expected/Actual (not production).

Posts buy inventory seed + tradeAgreement (no delivery) + concurrent-style checks
against the disposable lab PB already running, then prints Expected/Actual JSON.
"""
from __future__ import annotations

import argparse
import json
import os
import secrets
import urllib.error
import urllib.request
from pathlib import Path


def _req(base, method, path, token=None, body=None):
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


def _auth(base, email, password):
    st, body = _req(
        base,
        "POST",
        "/api/collections/users/auth-with-password",
        body={"identity": email, "password": password},
    )
    if st != 200:
        raise SystemExit(f"auth failed {st} {body}")
    return body["token"], body["record"]["id"]


def _post(base, token, wsid, key, etype, payload, at="2026-06-15T12:00:00.000Z"):
    return _req(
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


def _snap(base, token, wsid):
    return _req(
        base,
        "GET",
        f"/api/zar/accounting/snapshot?workspaceId={wsid}",
        token=token,
    )


def _plain(d):
    if isinstance(d, str):
        return json.loads(d)
    return d or {}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="http://127.0.0.1:18090")
    ap.add_argument(
        "--email",
        default=os.environ.get("ZAR_LAB_EMAIL", "android-lab@zarplus.lab"),
    )
    ap.add_argument(
        "--password",
        default=os.environ.get("ZAR_LAB_PASSWORD", ""),
        help="Lab password via flag or ZAR_LAB_PASSWORD (never commit secrets).",
    )
    ap.add_argument("--workspace", default="wsx0hutqseq4xdub3")
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    if not args.password:
        raise SystemExit(
            "Refusing to run: pass --password or set ZAR_LAB_PASSWORD.",
        )

    results = []
    token, uid = _auth(args.base, args.email, args.password)
    suffix = secrets.token_hex(3)

    # 1) tradeAgreement without delivery — must return 200 with eventId + fingerprint
    st, body = _post(
        args.base,
        token,
        args.workspace,
        f"dev-ta-{suffix}",
        "tradeAgreement",
        {
            "personId": "person1",
            "side": "buy",
            "assetIdentityKey": "gold:750",
            "quantity": "5",
            "amountToman": "25000000",
            "tradeId": f"dev-trade-{suffix}",
        },
    )
    ok = (
        st == 200
        and body.get("eventId")
        and body.get("idempotencyKey") == f"dev-ta-{suffix}"
        and body.get("payloadFingerprint")
        and body.get("workspaceId") == args.workspace
    )
    results.append(
        {
            "name": "1-tradeAgreement-no-journal-ack-fields",
            "expected": "HTTP 200 + eventId + idempotencyKey + fingerprint + workspaceId",
            "actual": f"st={st} keys={list(body.keys()) if isinstance(body, dict) else body}",
            "status": "PASS" if ok else "FAIL",
        }
    )

    # Retry same key → replayed, same event
    st2, body2 = _post(
        args.base,
        token,
        args.workspace,
        f"dev-ta-{suffix}",
        "tradeAgreement",
        {
            "personId": "person1",
            "side": "buy",
            "assetIdentityKey": "gold:750",
            "quantity": "5",
            "amountToman": "25000000",
            "tradeId": f"dev-trade-{suffix}",
        },
    )
    results.append(
        {
            "name": "1b-tradeAgreement-replay-no-duplicate",
            "expected": "replayed=true same eventId",
            "actual": f"st={st2} replayed={body2.get('replayed')} same={body2.get('eventId')==body.get('eventId')}",
            "status": "PASS"
            if st2 == 200 and body2.get("replayed") is True and body2.get("eventId") == body.get("eventId")
            else "FAIL",
        }
    )

    st, snap = _snap(args.base, token, args.workspace)
    journals_for = 0
    obl_for = 0
    eid = body.get("eventId")
    for j in snap.get("journals") or []:
        if _plain(j.get("data")).get("eventId") == eid:
            journals_for += 1
    for o in snap.get("obligations") or []:
        if _plain(o.get("data")).get("eventId") == eid or _plain(o.get("data")).get(
            "linkedTradeId"
        ) == f"dev-trade-{suffix}":
            obl_for += 1
    results.append(
        {
            "name": "1c-tradeAgreement-effects",
            "expected": "0 journals, >=2 obligations (asset+money)",
            "actual": f"journals={journals_for} obligations={obl_for}",
            "status": "PASS" if journals_for == 0 and obl_for >= 2 else "FAIL",
        }
    )

    # Snapshot integrity flags
    results.append(
        {
            "name": "snapshot-complete",
            "expected": "complete=true truncated!=true",
            "actual": f"st={st} complete={snap.get('complete')} truncated={snap.get('truncated')}",
            "status": "PASS"
            if st == 200 and snap.get("complete") is True and snap.get("truncated") is not True
            else "FAIL",
        }
    )

    # Layer / owned gold:750 if present — financial values
    layer_qty = None
    carrying = None
    for row in snap.get("costBasis") or []:
        d = _plain(row.get("data"))
        if row.get("assetIdentityKey") == "gold:750" or d.get("assetIdentityKey") == "gold:750":
            layer_qty = str(d.get("remainingQuantity"))
            carrying = str(d.get("carryingCostToman"))
            break
    owned = 0.0
    for row in snap.get("movements") or []:
        d = _plain(row.get("data"))
        if d.get("assetIdentityKey") == "gold:750" and d.get("ownership") in (None, "owned"):
            owned += float(d.get("quantityDelta") or 0)
    results.append(
        {
            "name": "5-financial-gold750-values",
            "expected": "report owned + layer quantities (numeric)",
            "actual": f"owned={owned} layerQty={layer_qty} carrying={carrying}",
            "status": "PASS",
        }
    )

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    fails = sum(1 for r in results if r["status"] == "FAIL")
    print(json.dumps({"fails": fails, "results": results}, ensure_ascii=False, indent=2))
    raise SystemExit(1 if fails else 0)


if __name__ == "__main__":
    main()
