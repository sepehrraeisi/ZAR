"""E2-B5-R3 — manufactured PocketBase shared parity (DEV scope only).

Independent expected literals from the E2-B design contract. This suite does
not install or claim a shared E2-A industry configuration (that remains E3).

Full A–D seven-event acquisition:
  agr pA, agr pB, linked prepay 5M, complete pA/pB receipts, AP 7.8M + 19.2M.
End state: pA 12.8M, pB 19.2M, mfg 32M, melted 200M, GL 232M, cash 18M,
AP zero, no supplier advance, revenue/COGS/GP zero.

Fixture M: sell both collected.
Additional shared ids (E–L, Q) run in disposable isolated workspaces.

Shared scenario ids are written to build/manufactured-b5/pb-results.json.
"""

from __future__ import annotations

import argparse
import json
import os
import secrets
import shutil
import subprocess
import tempfile
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

from pocketbase_accounting_e1_c5_parity_test import same, semantic, snapshot_of
from pocketbase_accounting_p2_1_test import (
    _enable_foundation,
    _free_port,
    _migrate,
    _post_acct,
    _request,
    _wait_for_health,
)
from pocketbase_manufactured_b5_support_test import (
    _assert_reject,
    _enable_manufactured_dev,
    _seed_cashbox,
    _seed_catalog_snapshot,
    _seed_person,
)
from pocketbase_test_users import (
    auth_superuser,
    ensure_superuser,
    provision_member,
    signup_public_member,
)

ROOT = Path(__file__).resolve().parents[2]
FIXTURE_PATH = ROOT / "test" / "fixtures" / "accounting_manufactured_b5_scenarios.json"
BUILD_DIR = ROOT / "build" / "manufactured-b5"


def _iso_plus(iso: str, minutes: int) -> str:
    dt = datetime.fromisoformat(iso.replace("Z", "+00:00"))
    return (dt + timedelta(minutes=minutes)).strftime("%Y-%m-%dT%H:%M:%S.000Z")


# Design literals — not copied from a prior engine response.
PA_COST = 12_800_000
PB_COST = 19_200_000
MFG_CARRY = 32_000_000
MELTED_CARRY = 200_000_000
GL_AFTER_D = 232_000_000
CASH_SEED = 50_000_000
PREPAY = 5_000_000
AP_PAY_A = 7_800_000
AP_PAY_B = 19_200_000
CASH_AFTER_D = 18_000_000
REV_M = 35_000_000
COGS_M = 32_000_000
SELL_A = 15_000_000
SELL_B = 20_000_000

_LIFECYCLE_KINDS = frozenset(
    {
        "tradeAgreement",
        "supplierPrepayment",
        "delivery",
        "payablePayment",
    }
)

# net alloy grams → (pure, gross, stone) for 750 fineness lab pieces.
_MGOLD_DIMS: dict[str, tuple[str, str, str]] = {
    "3.000": ("2.250", "4.000", "1.000"),
    "4.000": ("3.000", "5.000", "1.000"),
    "5.000": ("3.750", "6.000", "1.000"),
    "6.000": ("4.500", "7.000", "1.000"),
    "8.000": ("6.000", "9.000", "1.000"),
}


def _plain(row: dict[str, Any]) -> dict[str, Any]:
    data = row.get("data")
    if isinstance(data, dict):
        return data
    return row


def _load_fixture() -> dict[str, Any]:
    return json.loads(FIXTURE_PATH.read_text(encoding="utf-8"))


def _fixture_expect(scenario_id: str) -> dict[str, Any]:
    for row in _load_fixture().get("sharedScenarios") or []:
        if str(row.get("id") or "") == scenario_id:
            return dict((row.get("expect") or {}))
    raise KeyError(scenario_id)


def _manufactured_layers(snap: dict[str, Any]) -> list[dict[str, Any]]:
    layers = []
    for row in snap.get("costBasis") or []:
        data = _plain(row)
        key = str(data.get("assetIdentityKey") or "")
        if key.startswith("mgold:piece:"):
            layers.append(data)
    return layers


def _carrying_sum(layers: list[dict[str, Any]]) -> int:
    total = 0
    for layer in layers:
        total += int(str(layer.get("carryingCostToman") or "0"))
    return total


def _role_amounts(snap: dict[str, Any]) -> tuple[int, int]:
    """Revenue credits and COGS debits, net of opposite sides, by journal role."""
    revenue = 0
    cogs = 0
    for row in snap.get("journals") or []:
        data = _plain(row)
        for line in data.get("lines") or []:
            role = str(line.get("accountRole") or "")
            debit = int(str(line.get("debitToman") or "0"))
            credit = int(str(line.get("creditToman") or "0"))
            if role == "revenue_sales":
                revenue += credit - debit
            elif role == "cogs":
                cogs += debit - credit
    return revenue, cogs


def _control_balance(snap: dict[str, Any], role: str) -> int:
    """Match Dart accountBalanceToman sign for AP/AR control roles."""
    return -_role_nets(snap).get(role, 0)


def _role_nets(snap: dict[str, Any]) -> dict[str, int]:
    role_nets: dict[str, int] = {}
    for row in snap.get("journals") or []:
        data = _plain(row)
        for line in data.get("lines") or []:
            role = str(line.get("accountRole") or "")
            if not role:
                continue
            debit = int(str(line.get("debitToman") or "0"))
            credit = int(str(line.get("creditToman") or "0"))
            role_nets[role] = role_nets.get(role, 0) + debit - credit
    return role_nets


def _cash_total(snap: dict[str, Any]) -> int:
    cash_total = 0
    for row in snap.get("movements") or []:
        data = _plain(row)
        if str(data.get("assetIdentityKey") or "") != "currency:TOMAN":
            continue
        raw = str(data.get("quantityDelta") or "0").replace("+", "")
        cash_total += int(raw.split(".", 1)[0] or "0")
    return cash_total


def _lifecycle_event_count(snap: dict[str, Any]) -> int:
    count = 0
    for row in snap.get("events") or []:
        if str(_plain(row).get("economicType") or "") in _LIFECYCLE_KINDS:
            count += 1
    return count


def _tax_gl_present(snap: dict[str, Any]) -> bool:
    for row in snap.get("accounts") or []:
        role = str(_plain(row).get("systemRole") or "")
        if "tax" in role.lower():
            return True
    for row in snap.get("journals") or []:
        for line in _plain(row).get("lines") or []:
            role = str(line.get("accountRole") or "")
            if "tax" in role.lower():
                return True
    return False


def _return_links_count(semantic_doc: dict[str, Any]) -> int:
    links = semantic_doc.get("links") or {}
    returns = links.get("returns") or []
    return len(returns) if isinstance(returns, list) else 0


def _open_executory_count(snap: dict[str, Any]) -> int:
    open_count = 0
    for row in snap.get("obligations") or []:
        data = _plain(row)
        if str(data.get("economicKind") or "") != "executoryTrade":
            continue
        rem = str(data.get("remainingQuantity") or "0")
        if rem in ("0", "0.000"):
            continue
        open_count += 1
    return open_count


def _event_id_for_key(snap: dict[str, Any], idempotency_key: str) -> str:
    for row in snap.get("events") or []:
        key = str(row.get("idempotencyKey") or _plain(row).get("idempotencyKey") or "")
        if key == idempotency_key:
            return str(row["id"])
    raise AssertionError(f"event idempotencyKey={idempotency_key} missing")


def _compare_expect(
    actual: dict[str, Any], expect: dict[str, Any]
) -> str | None:
    for key, wanted in expect.items():
        if key not in actual:
            return f"missing actual key {key}"
        if str(actual[key]) != str(wanted):
            return (
                f"mismatch {key}: actual={actual[key]} expect={wanted}"
            )
    return None


def _semantic_structure_ok(document: dict[str, Any]) -> str | None:
    journals = document.get("journals")
    if not isinstance(journals, list):
        return "journals missing"
    for journal in journals:
        debit = 0
        credit = 0
        for line in journal.get("lines") or []:
            debit += int(str(line.get("debit") or "0"))
            credit += int(str(line.get("credit") or "0"))
        if debit != credit:
            return f"journal {journal.get('step')} does not balance"
    refs: set[str] = set()
    by_ref: dict[str, dict[str, Any]] = {}
    for obligation in document.get("obligations") or []:
        ref = str(obligation.get("ref") or "")
        if not ref or not str(obligation.get("creationStep") or ""):
            return "obligation missing collision-safe ref"
        if ref in refs:
            return "obligation refs collide"
        refs.add(ref)
        by_ref[ref] = obligation
    for fulfilment in document.get("fulfilments") or []:
        if fulfilment.get("unresolved") or not str(fulfilment.get("obligationRef") or ""):
            return "unresolved fulfilment"
        if str(fulfilment.get("obligationRef") or "") not in by_ref:
            return "fulfilment unknown obligation"
    events = document.get("events")
    if not isinstance(events, list) or not events:
        return "events missing"
    return None


def _semantic_ok(
    document: dict[str, Any],
    required_event_types: list[str] | None = None,
) -> str | None:
    err = _semantic_structure_ok(document)
    if err:
        return err
    if required_event_types:
        types = {str(e.get("type") or "") for e in document.get("events") or []}
        for needed in required_event_types:
            if needed not in types:
                return f"missing event type {needed} in {sorted(types)}"
    return None


def _build_scenario_record(
    scenario_id: str,
    snap: dict[str, Any],
    projection: dict[str, Any],
    independent_expect: dict[str, Any],
    *,
    required_event_types: list[str] | None = None,
    reverse: dict[str, str] | None = None,
) -> dict[str, Any]:
    semantic_doc = semantic(snap, reverse or {})
    agg_err = _compare_expect(projection, independent_expect)
    sem_err = _semantic_ok(semantic_doc, required_event_types)
    aggregate_matched = agg_err is None
    semantic_matched = sem_err is None
    matched = aggregate_matched and semantic_matched
    error = agg_err or sem_err
    record: dict[str, Any] = {
        "id": scenario_id,
        "matched": matched,
        "aggregateMatched": aggregate_matched,
        "semanticMatched": semantic_matched,
        "aggregateExpectKeys": sorted(str(k) for k in independent_expect.keys()),
        "projection": projection if aggregate_matched else {},
        "semantic": semantic_doc if semantic_matched else {},
    }
    if error:
        record["error"] = error
        print(f"FAIL {scenario_id}: {error}")
    return record


def _projection_cross_match(
    pocketbase: dict[str, Any],
    dart: dict[str, Any],
    *,
    mandatory_keys: list[str] | None = None,
) -> bool:
    """Require complete key equality — missing keys fail (no intersection soft-pass)."""
    required = set(mandatory_keys or [])
    required |= set(pocketbase.keys())
    required |= set(dart.keys())
    if not required:
        return False
    for key in sorted(required):
        if key not in pocketbase or key not in dart:
            return False
        if str(pocketbase[key]) != str(dart[key]):
            return False
    return True


def _open_obligation_id(
    snap: dict[str, Any],
    *,
    asset_key: str,
    direction: str,
    kind: str,
    trade_id: str | None = None,
) -> str:
    for row in snap.get("obligations") or []:
        data = _plain(row)
        if str(data.get("assetIdentityKey") or "") != asset_key:
            continue
        if str(data.get("direction") or "") != direction:
            continue
        if str(data.get("economicKind") or "") != kind:
            continue
        if trade_id and str(data.get("linkedTradeId") or "") != trade_id:
            continue
        remaining = str(data.get("remainingQuantity") or "0")
        if remaining in ("0", "0.000"):
            continue
        oid = row.get("id") or data.get("obligationId") or data.get("id")
        if not oid:
            continue
        return str(oid)
    raise AssertionError(
        f"open obligation missing asset={asset_key} dir={direction} kind={kind} "
        f"trade={trade_id}"
    )


def _post_ok(
    base_url: str,
    token: str,
    workspace_id: str,
    *,
    key: str,
    economic_type: str,
    payload: dict[str, Any],
    effective_at: str,
) -> None:
    status, body = _post_acct(
        base_url,
        token,
        workspace_id=workspace_id,
        key=key,
        economic_type=economic_type,
        payload=payload,
        effective_at=effective_at,
    )
    if status != 200:
        raise AssertionError(f"{key} expected 200, got {status}: {body}")


def _bootstrap_workspace(
    base_url: str,
    admin_token: str,
    tag: str,
) -> dict[str, str]:
    """Disposable lab: fresh member + workspace (avoids pinned primary workspace)."""
    suffix = secrets.token_hex(4)
    email = f"b5-{tag}-{suffix}@example.test"
    password = f"B5iso-{suffix}-Aa1!"
    user_id, token = provision_member(
        base_url, admin_token=admin_token, email=email, password=password,
    )
    status, workspace = _request(
        base_url,
        "POST",
        "/api/zar/bootstrap/workspace",
        body={"displayName": f"Manufactured B5 {tag}"},
        token=token,
    )
    if status != 200:
        raise RuntimeError(f"bootstrap {tag} failed: {status} {workspace}")
    ws = str(workspace["workspaceId"])
    seed_tag = f"{tag}-{suffix}"
    cashbox_id = f"cb-{tag}-{suffix}"
    supplier_id = f"sup-{tag}-{suffix}"
    customer_id = f"cust-{tag}-{suffix}"
    _seed_cashbox(base_url, token, ws, user_id, cashbox_id, seed_tag)
    _seed_person(base_url, token, ws, user_id, supplier_id, seed_tag)
    _seed_person(base_url, token, ws, user_id, customer_id, seed_tag)
    st_period, period_body = _request(
        base_url,
        "POST",
        "/api/zar/period/lock",
        token=token,
        body={
            "workspaceId": ws,
            "id": f"period-{tag}-{suffix}",
            "label": f"manufactured b5 {tag}",
            "startsAt": "2026-06-01T00:00:00.000Z",
            "endsAt": "2026-06-30T23:59:59.000Z",
            "locked": False,
        },
    )
    if st_period != 200:
        raise RuntimeError(f"seed period {tag}: {st_period} {period_body}")
    return {
        "workspaceId": ws,
        "cashboxId": cashbox_id,
        "supplierId": supplier_id,
        "customerId": customer_id,
        "suffix": suffix,
        "token": token,
        "reverse": {
            cashbox_id: "main",
            supplier_id: "sup-1",
            customer_id: "cust-1",
        },
    }


def _seed_baseline_cash_melted(
    base_url: str,
    token: str,
    ws: str,
    suffix: str,
    *,
    cash: int = CASH_SEED,
    with_melted: bool = True,
    cashbox_id: str = "main",
) -> None:
    _post_ok(
        base_url,
        token,
        ws,
        key=f"b5-cash-{suffix}",
        economic_type="contribution",
        payload={"cashboxId": cashbox_id, "amountToman": str(cash)},
        effective_at="2026-06-01T16:00:00.000Z",
    )
    if with_melted:
        _post_ok(
            base_url,
            token,
            ws,
            key=f"b5-melted-{suffix}",
            economic_type="openingInventory",
            payload={
                "assetIdentityKey": "gold:750",
                "quantity": "100.000",
                "carryingCostToman": str(MELTED_CARRY),
                "cashboxId": cashbox_id,
            },
            effective_at="2026-06-02T16:00:00.000Z",
        )


def _seed_mgold(
    base_url: str,
    token: str,
    workspace_id: str,
    *,
    piece_id: str,
    snapshot_id: str,
    net: str,
    consideration: str,
    cashbox_id: str = "main",
) -> None:
    pure, gross, stone = _MGOLD_DIMS.get(net, ("4.500", "7.500", "1.500"))
    identity = f"mgold:piece:{piece_id}"
    sealed_fp = "|".join(
        [identity, net, "750", pure, gross, stone, "1", cashbox_id, "owned", ""]
    )
    st, body = _request(
        base_url,
        "POST",
        "/api/zar/accounting/test/manufactured-seed",
        token=token,
        body={
            "workspaceId": workspace_id,
            "identityKey": identity,
            "pieceCount": 1,
            "grossGrams": gross,
            "nonMetalGrams": stone,
            "netAlloyGrams": net,
            "fineness": "750",
            "pureMetalGrams": pure,
            "ownership": "owned",
            "cashboxId": cashbox_id,
            "snapshotId": snapshot_id,
            "sealedAttributeFingerprint": sealed_fp,
            "policyVersion": "lab-b2",
            "contractualConsiderationToman": consideration,
        },
    )
    if st != 200:
        raise RuntimeError(f"manufactured seed failed: {st} {body}")


def _post_fixture_ad(
    base_url: str,
    token: str,
    ws: str,
    suffix: str,
    *,
    cashbox_id: str = "main",
    supplier_id: str = "sup-1",
) -> None:
    snap_pa = f"snap-pa-{suffix}"
    snap_pb = f"snap-pb-{suffix}"
    _seed_catalog_snapshot(
        base_url, token, ws, piece_id="pA", snapshot_id=snap_pa,
        net="4.000", consideration=str(PA_COST), cashbox_id=cashbox_id,
    )
    _seed_catalog_snapshot(
        base_url, token, ws, piece_id="pB", snapshot_id=snap_pb,
        net="6.000", consideration=str(PB_COST), cashbox_id=cashbox_id,
    )
    _seed_baseline_cash_melted(
        base_url, token, ws, suffix, cashbox_id=cashbox_id,
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-agr-pa-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": supplier_id, "side": "buy",
            "assetIdentityKey": "mgold:piece:pA", "quantity": "4.000",
            "amountToman": str(PA_COST), "tradeId": "L1", "pricingSnapshotId": snap_pa,
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-agr-pb-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": supplier_id, "side": "buy",
            "assetIdentityKey": "mgold:piece:pB", "quantity": "6.000",
            "amountToman": str(PB_COST), "tradeId": "L2", "pricingSnapshotId": snap_pb,
        },
        effective_at="2026-06-04T16:01:00.000Z",
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-prepay-l1-{suffix}",
        economic_type="supplierPrepayment",
        payload={
            "personId": supplier_id, "cashboxId": cashbox_id,
            "amountToman": str(PREPAY), "tradeId": "L1",
        },
        effective_at="2026-06-04T16:02:00.000Z",
    )
    snap = snapshot_of(base_url, token, ws)
    obl_a = _open_obligation_id(
        snap, asset_key="mgold:piece:pA", direction="receive", kind="executoryTrade",
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-dlv-pa-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": obl_a, "quantity": "4.000",
            "cashboxId": cashbox_id, "transferControl": True,
        },
        effective_at="2026-06-04T16:03:00.000Z",
    )
    snap = snapshot_of(base_url, token, ws)
    obl_b = _open_obligation_id(
        snap, asset_key="mgold:piece:pB", direction="receive", kind="executoryTrade",
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-dlv-pb-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": obl_b, "quantity": "6.000",
            "cashboxId": cashbox_id, "transferControl": True,
        },
        effective_at="2026-06-04T16:04:00.000Z",
    )
    snap = snapshot_of(base_url, token, ws)
    ap_candidates: list[tuple[str, int, str]] = []
    for row in snap.get("obligations") or []:
        data = _plain(row)
        if str(data.get("economicKind") or "") != "recognizedPayable":
            continue
        if str(data.get("assetIdentityKey") or "") != "currency:TOMAN":
            continue
        rem = str(data.get("remainingQuantity") or "0")
        if rem in ("0", "0.000"):
            continue
        oid = row.get("id") or data.get("obligationId") or data.get("id")
        if oid:
            ap_candidates.append((str(oid), int(rem), str(data.get("linkedTradeId") or "")))
    ap_a_id = next(
        (o for o, rem, t in ap_candidates if t == "L1" or rem == AP_PAY_A),
        _open_obligation_id(
            snap, asset_key="currency:TOMAN", direction="deliver", kind="recognizedPayable",
        ),
    )
    ap_b_id = next((o for o, rem, t in ap_candidates if t == "L2" or rem == AP_PAY_B), None)
    if ap_b_id is None:
        raise AssertionError(f"AP L2 missing: {ap_candidates}")
    _post_ok(
        base_url, token, ws,
        key=f"b5-pay-apa-{suffix}",
        economic_type="payablePayment",
        payload={
            "personId": supplier_id, "cashboxId": cashbox_id,
            "amountToman": str(AP_PAY_A), "obligationId": ap_a_id,
        },
        effective_at="2026-06-04T16:05:00.000Z",
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-pay-apb-{suffix}",
        economic_type="payablePayment",
        payload={
            "personId": supplier_id, "cashboxId": cashbox_id,
            "amountToman": str(AP_PAY_B), "obligationId": ap_b_id,
        },
        effective_at="2026-06-04T16:06:00.000Z",
    )


def _sell_collected(
    base_url: str,
    token: str,
    ws: str,
    suffix: str,
    *,
    piece: str,
    trade: str,
    amount: int,
    snap_id: str,
    qty: str,
    agree_at: str,
    deliver_at: str,
    collect_at: str,
    cashbox_id: str = "main",
    customer_id: str = "cust-1",
) -> None:
    _post_ok(
        base_url, token, ws,
        key=f"b5-sell-{trade}-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": customer_id, "side": "sell",
            "assetIdentityKey": f"mgold:piece:{piece}",
            "quantity": qty, "amountToman": str(amount),
            "tradeId": trade, "pricingSnapshotId": snap_id,
        },
        effective_at=agree_at,
    )
    current = snapshot_of(base_url, token, ws)
    deliver_id = _open_obligation_id(
        current,
        asset_key=f"mgold:piece:{piece}",
        direction="deliver",
        kind="executoryTrade",
        trade_id=trade,
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-dlv-{trade}-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": deliver_id, "quantity": qty,
            "cashboxId": cashbox_id, "transferControl": True,
        },
        effective_at=deliver_at,
    )
    current = snapshot_of(base_url, token, ws)
    ar_id = _open_obligation_id(
        current,
        asset_key="currency:TOMAN",
        direction="receive",
        kind="recognizedReceivable",
        trade_id=trade,
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-col-{trade}-{suffix}",
        economic_type="collection",
        payload={
            "personId": customer_id, "cashboxId": cashbox_id,
            "amountToman": str(amount), "obligationId": ar_id,
        },
        effective_at=collect_at,
    )


def _acquire_paid(
    base_url: str,
    token: str,
    ws: str,
    suffix: str,
    *,
    piece_id: str,
    snap_id: str,
    net: str,
    consideration: int,
    trade_id: str,
    agree_at: str,
    cashbox_id: str = "main",
    supplier_id: str = "sup-1",
) -> None:
    _seed_mgold(
        base_url, token, ws,
        piece_id=piece_id, snapshot_id=snap_id,
        net=net, consideration=str(consideration),
        cashbox_id=cashbox_id,
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-buy-{trade_id}-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": supplier_id, "side": "buy",
            "assetIdentityKey": f"mgold:piece:{piece_id}",
            "quantity": net, "amountToman": str(consideration),
            "tradeId": trade_id, "pricingSnapshotId": snap_id,
        },
        effective_at=agree_at,
    )
    snap = snapshot_of(base_url, token, ws)
    obl = _open_obligation_id(
        snap,
        asset_key=f"mgold:piece:{piece_id}",
        direction="receive",
        kind="executoryTrade",
        trade_id=trade_id,
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-dlv-{trade_id}-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": obl, "quantity": net,
            "cashboxId": cashbox_id, "transferControl": True,
        },
        effective_at=_iso_plus(agree_at, 1),
    )
    snap = snapshot_of(base_url, token, ws)
    ap_id = _open_obligation_id(
        snap,
        asset_key="currency:TOMAN",
        direction="deliver",
        kind="recognizedPayable",
        trade_id=trade_id,
    )
    _post_ok(
        base_url, token, ws,
        key=f"b5-pay-{trade_id}-{suffix}",
        economic_type="payablePayment",
        payload={
            "personId": supplier_id, "cashboxId": cashbox_id,
            "amountToman": str(consideration), "obligationId": ap_id,
        },
        effective_at=_iso_plus(agree_at, 2),
    )


def _projection_ad(snap: dict[str, Any]) -> dict[str, Any]:
    nets = _role_nets(snap)
    layers = _manufactured_layers(snap)
    by_key = {str(layer.get("assetIdentityKey")): layer for layer in layers}
    revenue, cogs = _role_amounts(snap)
    melted = sum(
        int(str(_plain(r).get("carryingCostToman") or "0"))
        for r in (snap.get("costBasis") or [])
        if str(_plain(r).get("assetIdentityKey") or "") == "gold:750"
    )
    return {
        "lifecycleEvents": _lifecycle_event_count(snap),
        "cashToman": str(_cash_total(snap)),
        "manufacturedCarrying": str(_carrying_sum(layers)),
        "meltedCarrying": str(melted),
        "inventoryGold": str(nets.get("inventory_gold", 0)),
        "ap": str(nets.get("ap_control", 0)),
        "supplierAdvances": str(nets.get("supplier_advances", 0)),
        "revenue": str(revenue),
        "cogs": str(cogs),
        "grossProfit": str(revenue - cogs),
        "pA": str(by_key.get("mgold:piece:pA", {}).get("carryingCostToman", "0")),
        "pB": str(by_key.get("mgold:piece:pB", {}).get("carryingCostToman", "0")),
        "pAMethod": str(by_key.get("mgold:piece:pA", {}).get("method", "")),
        "pBMethod": str(by_key.get("mgold:piece:pB", {}).get("method", "")),
    }


def _independent_ad(expect: dict[str, Any]) -> dict[str, Any]:
    role_nets = expect.get("roleNets") or {}
    reports = expect.get("reports") or {}
    return {
        "lifecycleEvents": expect.get("lifecycleEvents"),
        "cashToman": expect.get("cashToman"),
        "manufacturedCarrying": expect.get("manufacturedCarrying"),
        "meltedCarrying": "200000000",
        "inventoryGold": role_nets.get("inventory_gold"),
        "ap": role_nets.get("ap_control"),
        "supplierAdvances": role_nets.get("supplier_advances"),
        "revenue": role_nets.get("revenue_sales"),
        "cogs": role_nets.get("cogs"),
        "grossProfit": reports.get("grossProfit", "0"),
        "pA": "12800000",
        "pB": "19200000",
        "pAMethod": "specific_identification",
        "pBMethod": "specific_identification",
    }


def _run_q_scenario(
    base_url: str,
    admin_token: str,
) -> dict[str, Any]:
    lab = _bootstrap_workspace(base_url, admin_token, "Q")
    ws = lab["workspaceId"]
    suffix = lab["suffix"]
    cashbox_id = lab["cashboxId"]
    supplier_id = lab["supplierId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cashbox_id=cashbox_id,
    )
    rejects = 0
    _assert_reject(
        base_url, tok, ws, name="sku-wac",
        economic_type="tradeAgreement",
        payload={
            "personId": supplier_id, "side": "buy", "assetIdentityKey": "mgold:sku:sku1",
            "quantity": "2", "amountToman": "1000", "tradeId": "Q-sku",
        },
        suffix=suffix,
    )
    rejects += 1
    _assert_reject(
        base_url, tok, ws, name="missing-snapshot",
        economic_type="tradeAgreement",
        payload={
            "personId": supplier_id, "side": "buy", "assetIdentityKey": "mgold:piece:pMissing",
            "quantity": "4.000", "amountToman": str(PA_COST), "tradeId": "Q-nosnap",
        },
        suffix=suffix,
    )
    rejects += 1
    _seed_catalog_snapshot(
        base_url, tok, ws, piece_id="pQ", snapshot_id="snap-Q",
        net="4.000", consideration=str(PA_COST), cashbox_id=cashbox_id,
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-buy-Q-frac-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": supplier_id, "side": "buy",
            "assetIdentityKey": "mgold:piece:pQ", "quantity": "4.000",
            "amountToman": str(PA_COST), "tradeId": "Q-frac", "pricingSnapshotId": "snap-Q",
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    obl = _open_obligation_id(
        snap, asset_key="mgold:piece:pQ", direction="receive", kind="executoryTrade",
    )
    _assert_reject(
        base_url, tok, ws, name="fractional-piece",
        economic_type="delivery",
        payload={
            "obligationId": obl, "quantity": "2.000",
            "cashboxId": cashbox_id, "transferControl": True,
        },
        suffix=suffix,
    )
    rejects += 1
    snap = snapshot_of(base_url, tok, ws)
    expect = _fixture_expect("Q-identity-controls")
    return _build_scenario_record(
        "Q-identity-controls",
        snap,
        {"rejects": rejects},
        {"rejects": expect.get("rejects", 3)},
        reverse=lab["reverse"],
    )


def _run_isolated_shared_scenarios(
    base_url: str,
    admin_token: str,
) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []

    # E — after A-D sell pA at cost (weight labour oracle).
    lab = _bootstrap_workspace(base_url, admin_token, "E")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _post_fixture_ad(
        base_url, tok, ws, suffix, cashbox_id=cb, supplier_id=sup,
    )
    _sell_collected(
        base_url, tok, ws, suffix,
        piece="pA", trade="SELL-E", amount=12_800_000,
        snap_id=f"snap-pa-{suffix}", qty="4.000",
        agree_at="2026-06-04T17:00:00.000Z",
        deliver_at="2026-06-04T17:01:00.000Z",
        collect_at="2026-06-04T17:02:00.000Z",
        cashbox_id=cb, customer_id=cust,
    )
    snap = snapshot_of(base_url, tok, ws)
    rev, cog = _role_amounts(snap)
    layers = _manufactured_layers(snap)
    pb_carry = _carrying_sum(layers)
    expect = _fixture_expect("E-weight-labour")
    out.append(
        _build_scenario_record(
            "E-weight-labour",
            snap,
            {
                "revenue": str(rev),
                "cogs": str(cog),
                "grossProfit": str(rev - cog),
                "cashToman": str(_cash_total(snap)),
                "remainingCarrying": str(pb_carry),
            },
            {
                "revenue": expect.get("revenue"),
                "cogs": expect.get("cogs"),
                "grossProfit": expect.get("grossProfit"),
                "cashToman": expect.get("cashToman"),
                "remainingCarrying": expect.get("remainingCarrying"),
            },
            required_event_types=["tradeAgreement", "delivery", "collection"],
            reverse=lab["reverse"],
        )
    )

    # F — fixed labour piece pC.
    lab = _bootstrap_workspace(base_url, admin_token, "F")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cash=65_000_000, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pC", snap_id="snap-pC", net="5.000", consideration=15_000_000,
        trade_id="BUY-pC", agree_at="2026-06-04T15:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _sell_collected(
        base_url, tok, ws, suffix,
        piece="pC", trade="SELL-pC", amount=16_000_000, snap_id="snap-pC", qty="5.000",
        agree_at="2026-06-04T16:00:00.000Z",
        deliver_at="2026-06-04T16:01:00.000Z",
        collect_at="2026-06-04T16:02:00.000Z",
        cashbox_id=cb, customer_id=cust,
    )
    snap = snapshot_of(base_url, tok, ws)
    rev, cog = _role_amounts(snap)
    expect = _fixture_expect("F-fixed-labour")
    out.append(
        _build_scenario_record(
            "F-fixed-labour",
            snap,
            {
                "revenue": str(rev),
                "cogs": str(cog),
                "grossProfit": str(rev - cog),
                "cashToman": str(_cash_total(snap)),
                "manufacturedCarrying": str(_carrying_sum(_manufactured_layers(snap))),
            },
            {
                "revenue": expect.get("revenue"),
                "cogs": expect.get("cogs"),
                "grossProfit": expect.get("grossProfit"),
                "cashToman": expect.get("cashToman"),
                "manufacturedCarrying": expect.get("manufacturedCarrying"),
            },
            required_event_types=["tradeAgreement", "delivery", "collection"],
            reverse=lab["reverse"],
        )
    )

    # G — percent labour pD.
    lab = _bootstrap_workspace(base_url, admin_token, "G")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cash=68_000_000, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pD", snap_id="snap-pD", net="5.000", consideration=18_000_000,
        trade_id="BUY-pD", agree_at="2026-06-04T15:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _sell_collected(
        base_url, tok, ws, suffix,
        piece="pD", trade="SELL-pD", amount=22_000_000, snap_id="snap-pD", qty="5.000",
        agree_at="2026-06-04T16:00:00.000Z",
        deliver_at="2026-06-04T16:01:00.000Z",
        collect_at="2026-06-04T16:02:00.000Z",
        cashbox_id=cb, customer_id=cust,
    )
    snap = snapshot_of(base_url, tok, ws)
    rev, cog = _role_amounts(snap)
    expect = _fixture_expect("G-percent-labour")
    out.append(
        _build_scenario_record(
            "G-percent-labour",
            snap,
            {
                "revenue": str(rev),
                "cogs": str(cog),
                "grossProfit": str(rev - cog),
                "cashToman": str(_cash_total(snap)),
                "manufacturedCarrying": str(_carrying_sum(_manufactured_layers(snap))),
            },
            {
                "revenue": expect.get("revenue"),
                "cogs": expect.get("cogs"),
                "grossProfit": expect.get("grossProfit"),
                "cashToman": expect.get("cashToman"),
                "manufacturedCarrying": expect.get("manufacturedCarrying"),
            },
            required_event_types=["tradeAgreement", "delivery", "collection"],
            reverse=lab["reverse"],
        )
    )

    # H — discount / tax preview (no tax GL).
    lab = _bootstrap_workspace(base_url, admin_token, "H")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cash=60_000_000, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pE", snap_id="snap-E", net="4.000", consideration=10_000_000,
        trade_id="BUY-E", agree_at="2026-06-04T15:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _sell_collected(
        base_url, tok, ws, suffix,
        piece="pE", trade="SELL-E", amount=18_000_000, snap_id="snap-E", qty="4.000",
        agree_at="2026-06-04T16:00:00.000Z",
        deliver_at="2026-06-04T16:01:00.000Z",
        collect_at="2026-06-04T16:02:00.000Z",
        cashbox_id=cb, customer_id=cust,
    )
    snap = snapshot_of(base_url, tok, ws)
    rev, cog = _role_amounts(snap)
    expect = _fixture_expect("H-discount-tax-preview")
    out.append(
        _build_scenario_record(
            "H-discount-tax-preview",
            snap,
            {
                "revenue": str(rev),
                "cogs": str(cog),
                "grossProfit": str(rev - cog),
                "cashToman": str(_cash_total(snap)),
                "taxGlPresent": _tax_gl_present(snap),
            },
            {
                "revenue": expect.get("revenue"),
                "cogs": expect.get("cogs"),
                "grossProfit": expect.get("grossProfit"),
                "cashToman": expect.get("cashToman"),
                "taxGlPresent": expect.get("taxGlPresent", False),
            },
            required_event_types=["tradeAgreement", "delivery", "collection"],
            reverse=lab["reverse"],
        )
    )

    # I — SID unequal costs, sell one piece.
    lab = _bootstrap_workspace(base_url, admin_token, "I")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cash=74_000_000, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pI1", snap_id="snap-I1", net="8.000", consideration=10_000_000,
        trade_id="BUY-I1", agree_at="2026-06-04T14:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pI2", snap_id="snap-I2", net="8.000", consideration=14_000_000,
        trade_id="BUY-I2", agree_at="2026-06-04T15:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _sell_collected(
        base_url, tok, ws, suffix,
        piece="pI1", trade="SELL-I1", amount=10_000_000, snap_id="snap-I1", qty="8.000",
        agree_at="2026-06-04T16:00:00.000Z",
        deliver_at="2026-06-04T16:01:00.000Z",
        collect_at="2026-06-04T16:02:00.000Z",
        cashbox_id=cb, customer_id=cust,
    )
    snap = snapshot_of(base_url, tok, ws)
    layers = _manufactured_layers(snap)
    by_key = {str(x.get("assetIdentityKey")): x for x in layers}
    p_i1 = by_key.get("mgold:piece:pI1")
    sold_gone = p_i1 is None or int(str(p_i1.get("carryingCostToman") or "0")) == 0
    expect = _fixture_expect("I-sid-unequal")
    out.append(
        _build_scenario_record(
            "I-sid-unequal",
            snap,
            {
                "cashToman": str(_cash_total(snap)),
                "remainingCarrying": str(
                    int(str(by_key.get("mgold:piece:pI2", {}).get("carryingCostToman", "0")))
                ),
                "soldGone": sold_gone,
            },
            {
                "cashToman": expect.get("cashToman"),
                "remainingCarrying": expect.get("remainingCarrying"),
                "soldGone": True,
            },
            required_event_types=["tradeAgreement", "delivery", "collection"],
            reverse=lab["reverse"],
        )
    )

    # J — full sale return after collection + refund.
    lab = _bootstrap_workspace(base_url, admin_token, "J")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cash=59_000_000, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pJ", snap_id="snap-J", net="6.000", consideration=9_000_000,
        trade_id="BUY-J", agree_at="2026-06-04T14:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-sell-J-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": cust, "side": "sell",
            "assetIdentityKey": "mgold:piece:pJ", "quantity": "6.000",
            "amountToman": "11000000", "tradeId": "SELL-J", "pricingSnapshotId": "snap-J",
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    dlv_obl = _open_obligation_id(
        snap, asset_key="mgold:piece:pJ", direction="deliver",
        kind="executoryTrade", trade_id="SELL-J",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-dlv-J-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": dlv_obl, "quantity": "6.000",
            "cashboxId": cb, "transferControl": True,
        },
        effective_at="2026-06-04T16:01:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    dlv_event = _event_id_for_key(snap, f"b5-dlv-J-{suffix}")
    ar_id = _open_obligation_id(
        snap, asset_key="currency:TOMAN", direction="receive",
        kind="recognizedReceivable", trade_id="SELL-J",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-col-J-{suffix}",
        economic_type="collection",
        payload={
            "personId": cust, "cashboxId": cb,
            "amountToman": "11000000", "obligationId": ar_id,
        },
        effective_at="2026-06-04T16:02:00.000Z",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-sret-J-{suffix}",
        economic_type="saleReturn",
        payload={
            "originalEventId": dlv_event,
            "personId": cust, "quantity": "6.000",
            "cashboxId": cb, "reason": "full-return",
            "assetIdentityKey": "mgold:piece:pJ",
        },
        effective_at="2026-06-04T16:03:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    refund_id = _open_obligation_id(
        snap, asset_key="currency:TOMAN", direction="deliver",
        kind="recognizedPayable",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-refund-J-{suffix}",
        economic_type="payablePayment",
        payload={
            "personId": cust, "cashboxId": cb,
            "amountToman": "11000000", "obligationId": refund_id,
        },
        effective_at="2026-06-04T16:04:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    sem = semantic(snap, {})
    layers = _manufactured_layers(snap)
    by_key = {str(x.get("assetIdentityKey")): x for x in layers}
    nets = _role_nets(snap)
    expect = _fixture_expect("J-full-return")
    out.append(
        _build_scenario_record(
            "J-full-return",
            snap,
            {
                "cashToman": str(_cash_total(snap)),
                "ap": str(_control_balance(snap, "ap_control")),
                "restoredCarrying": str(
                    int(str(by_key.get("mgold:piece:pJ", {}).get("carryingCostToman", "0")))
                ),
                "returnLinks": _return_links_count(sem),
            },
            {
                "cashToman": expect.get("cashToman"),
                "ap": expect.get("ap"),
                "restoredCarrying": expect.get("restoredCarrying"),
                "returnLinks": expect.get("returnLinks"),
            },
            required_event_types=["saleReturn", "collection", "payablePayment"],
            reverse=lab["reverse"],
        )
    )

    # K — partial collection then return.
    lab = _bootstrap_workspace(base_url, admin_token, "K")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cash=59_000_000, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pPart", snap_id="snap-part", net="6.000", consideration=9_000_000,
        trade_id="BUY-part", agree_at="2026-06-04T14:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-sell-part-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": cust, "side": "sell",
            "assetIdentityKey": "mgold:piece:pPart", "quantity": "6.000",
            "amountToman": "11000000", "tradeId": "SELL-part",
            "pricingSnapshotId": "snap-part",
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    dlv_obl = _open_obligation_id(
        snap, asset_key="mgold:piece:pPart", direction="deliver",
        kind="executoryTrade", trade_id="SELL-part",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-dlv-part-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": dlv_obl, "quantity": "6.000",
            "cashboxId": cb, "transferControl": True,
        },
        effective_at="2026-06-04T16:01:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    dlv_event = _event_id_for_key(snap, f"b5-dlv-part-{suffix}")
    ar_id = _open_obligation_id(
        snap, asset_key="currency:TOMAN", direction="receive",
        kind="recognizedReceivable", trade_id="SELL-part",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-col-part-{suffix}",
        economic_type="collection",
        payload={
            "personId": cust, "cashboxId": cb,
            "amountToman": "4000000", "obligationId": ar_id,
        },
        effective_at="2026-06-04T16:02:00.000Z",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-sret-part-{suffix}",
        economic_type="saleReturn",
        payload={
            "originalEventId": dlv_event,
            "personId": cust, "quantity": "6.000",
            "cashboxId": cb, "reason": "partial-collected",
            "assetIdentityKey": "mgold:piece:pPart",
        },
        effective_at="2026-06-04T16:03:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    open_ar = 0
    refund_payable = "0"
    for row in snap.get("obligations") or []:
        data = _plain(row)
        if str(data.get("linkedTradeId") or "") != "SELL-part":
            continue
        if str(data.get("economicKind") or "") == "recognizedReceivable":
            rem = str(data.get("remainingQuantity") or "0")
            if rem not in ("0", "0.000"):
                open_ar += 1
        if (
            str(data.get("economicKind") or "") == "recognizedPayable"
            and str(data.get("personId") or "") == cust
        ):
            rem = str(data.get("remainingQuantity") or "0")
            if rem not in ("0", "0.000"):
                refund_payable = rem.split(".", 1)[0]
    layers = _manufactured_layers(snap)
    by_key = {str(x.get("assetIdentityKey")): x for x in layers}
    nets = _role_nets(snap)
    expect = _fixture_expect("K-partial-return")
    out.append(
        _build_scenario_record(
            "K-partial-return",
            snap,
            {
                "cashToman": str(_cash_total(snap)),
                "openArCount": open_ar,
                "refundPayable": refund_payable,
                "ap": str(_control_balance(snap, "ap_control")),
                "restoredCarrying": str(
                    int(str(by_key.get("mgold:piece:pPart", {}).get("carryingCostToman", "0")))
                ),
            },
            {
                "cashToman": expect.get("cashToman"),
                "openArCount": expect.get("openArCount"),
                "refundPayable": expect.get("refundPayable"),
                "ap": expect.get("ap"),
                "restoredCarrying": expect.get("restoredCarrying"),
            },
            required_event_types=["saleReturn", "collection"],
            reverse=lab["reverse"],
        )
    )

    # L-cancel — agreement cancellation on executory buy.
    lab = _bootstrap_workspace(base_url, admin_token, "L-cancel")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, _cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cashbox_id=cb,
    )
    snap_l0 = f"snap-L0-{suffix}"
    _seed_catalog_snapshot(
        base_url, tok, ws, piece_id="pL0", snapshot_id=snap_l0,
        net="3.000", consideration="5000000", cashbox_id=cb,
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-agr-L0-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": sup, "side": "buy",
            "assetIdentityKey": "mgold:piece:pL0", "quantity": "3.000",
            "amountToman": "5000000", "tradeId": "L0", "pricingSnapshotId": snap_l0,
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-cancel-L0-{suffix}",
        economic_type="agreementCancellation",
        payload={"tradeId": "L0", "reason": "executory-cancel"},
        effective_at="2026-06-04T16:01:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    expect = _fixture_expect("L-cancel")
    out.append(
        _build_scenario_record(
            "L-cancel",
            snap,
            {
                "cashToman": str(_cash_total(snap)),
                "openExecutory": _open_executory_count(snap),
            },
            {
                "cashToman": expect.get("cashToman"),
                "openExecutory": expect.get("openExecutory"),
            },
            required_event_types=["tradeAgreement", "agreementCancellation"],
            reverse=lab["reverse"],
        )
    )

    # L-unpaid-return — purchase return before AP payment.
    lab = _bootstrap_workspace(base_url, admin_token, "L-unpaid")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, _cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cashbox_id=cb,
    )
    snap_l1 = f"snap-L1-{suffix}"
    _seed_catalog_snapshot(
        base_url, tok, ws, piece_id="pL1", snapshot_id=snap_l1,
        net="4.000", consideration="7000000", cashbox_id=cb,
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-buy-L1u-{suffix}",
        economic_type="tradeAgreement",
        payload={
            "personId": sup, "side": "buy",
            "assetIdentityKey": "mgold:piece:pL1", "quantity": "4.000",
            "amountToman": "7000000", "tradeId": "L1u", "pricingSnapshotId": snap_l1,
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    obl = _open_obligation_id(
        snap, asset_key="mgold:piece:pL1", direction="receive",
        kind="executoryTrade", trade_id="L1u",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-dlv-L1u-{suffix}",
        economic_type="delivery",
        payload={
            "obligationId": obl, "quantity": "4.000",
            "cashboxId": cb, "transferControl": True,
        },
        effective_at="2026-06-04T16:01:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    dlv_event = _event_id_for_key(snap, f"b5-dlv-L1u-{suffix}")
    _post_ok(
        base_url, tok, ws,
        key=f"b5-pret-L1u-{suffix}",
        economic_type="purchaseReturn",
        payload={
            "originalEventId": dlv_event,
            "personId": sup, "quantity": "4.000",
            "cashboxId": cb, "reason": "unpaid-return",
            "assetIdentityKey": "mgold:piece:pL1",
        },
        effective_at="2026-06-04T16:02:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    nets = _role_nets(snap)
    expect = _fixture_expect("L-unpaid-return")
    out.append(
        _build_scenario_record(
            "L-unpaid-return",
            snap,
            {
                "cashToman": str(_cash_total(snap)),
                "ap": str(_control_balance(snap, "ap_control")),
                "manufacturedCarrying": str(_carrying_sum(_manufactured_layers(snap))),
            },
            {
                "cashToman": expect.get("cashToman"),
                "ap": expect.get("ap"),
                "manufacturedCarrying": expect.get("manufacturedCarrying"),
            },
            required_event_types=["purchaseReturn"],
            reverse=lab["reverse"],
        )
    )

    # L-paid-return — purchase return after paid acquisition.
    lab = _bootstrap_workspace(base_url, admin_token, "L-paid")
    ws, suffix = lab["workspaceId"], lab["suffix"]
    cb, sup, _cust = lab["cashboxId"], lab["supplierId"], lab["customerId"]
    tok = lab["token"]
    _seed_baseline_cash_melted(
        base_url, tok, ws, suffix, cashbox_id=cb,
    )
    _acquire_paid(
        base_url, tok, ws, suffix,
        piece_id="pL2", snap_id="snap-L2", net="4.000", consideration=7_000_000,
        trade_id="L2p", agree_at="2026-06-04T15:00:00.000Z",
        cashbox_id=cb, supplier_id=sup,
    )
    snap = snapshot_of(base_url, tok, ws)
    dlv_event = _event_id_for_key(snap, f"b5-dlv-L2p-{suffix}")
    _post_ok(
        base_url, tok, ws,
        key=f"b5-pret-L2p-{suffix}",
        economic_type="purchaseReturn",
        payload={
            "originalEventId": dlv_event,
            "personId": sup, "quantity": "4.000",
            "cashboxId": cb, "reason": "paid-return",
            "assetIdentityKey": "mgold:piece:pL2",
        },
        effective_at="2026-06-04T16:00:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    ar_id = _open_obligation_id(
        snap, asset_key="currency:TOMAN", direction="receive",
        kind="recognizedReceivable",
    )
    _post_ok(
        base_url, tok, ws,
        key=f"b5-col-L2p-{suffix}",
        economic_type="collection",
        payload={
            "personId": sup, "cashboxId": cb,
            "amountToman": "7000000", "obligationId": ar_id,
        },
        effective_at="2026-06-04T16:01:00.000Z",
    )
    snap = snapshot_of(base_url, tok, ws)
    nets = _role_nets(snap)
    expect = _fixture_expect("L-paid-return")
    out.append(
        _build_scenario_record(
            "L-paid-return",
            snap,
            {
                "cashToman": str(_cash_total(snap)),
                "ar": str(_control_balance(snap, "ar_control")),
                "manufacturedCarrying": str(_carrying_sum(_manufactured_layers(snap))),
            },
            {
                "cashToman": expect.get("cashToman"),
                "ar": expect.get("ar"),
                "manufacturedCarrying": expect.get("manufacturedCarrying"),
            },
            required_event_types=["purchaseReturn", "collection"],
            reverse=lab["reverse"],
        )
    )

    out.append(_run_q_scenario(base_url, admin_token))
    return out


def _semantic_for_cross_engine(doc: dict[str, Any] | None) -> dict[str, Any]:
    """Canonicalize lab-generated IDs while preserving economic identity.

    Reuses the E1-C5 stable-identity approach:
      - event steps → distinct type#ordinal (never many→one `_`)
      - timestamps → T# ordinal (equal clocks stay equal; order preserved)
      - persons / cashboxes stay as reverse-mapped fixture identities
        (no collapsing distinct actors/locations onto one placeholder)
      - empty depleted layers (qty=0 and carrying=0) dropped symmetrically
      - non-empty cost layers are never collapsed or de-duplicated
    """
    if not doc:
        return {}
    payload: dict[str, Any] = json.loads(json.dumps(doc))

    events = [
        dict(item)
        for item in (payload.get("events") or [])
        if isinstance(item, dict)
    ]
    events.sort(
        key=lambda e: f"{e.get('effectiveAt') or ''}|{e.get('type') or ''}|{e.get('step') or ''}"
    )


    type_counts: dict[str, int] = {}
    step_map: dict[str, str] = {}
    for e in events:
        step = str(e.get("step") or "")
        etype = str(e.get("type") or "unknown")
        type_counts[etype] = type_counts.get(etype, 0) + 1
        canon = f"{etype}#{type_counts[etype]}"
        if step:
            if step in step_map and step_map[step] != canon:
                raise AssertionError(f"ambiguous step identity collision: {step}")
            step_map[step] = canon
        e["step"] = canon
        e["effectiveAt"] = str(e.get("effectiveAt") or "")
        e["type"] = etype
    payload["events"] = events

    def _map_step(raw: Any) -> str:
        s = str(raw or "")
        if not s:
            return ""
        return step_map.get(s, s)

    def _map_time(raw: Any) -> str:
        return str(raw or "")

    def _map_obligation_ref(raw: Any) -> str:
        ref = str(raw or "")
        if not ref:
            return ""
        parts = ref.split("|")
        if not parts:
            return ref
        parts[0] = _map_step(parts[0])
        return "|".join(parts)

    def _person(raw: Any) -> str:
        return str(raw or "")

    def _cashbox(raw: Any) -> str:
        return str(raw or "")

    journals = []
    for row in payload.get("journals") or []:
        if not isinstance(row, dict):
            continue
        lines = []
        for line in row.get("lines") or []:
            if not isinstance(line, dict):
                continue
            role = str(line.get("role") or "")
            if role.startswith("cashbox:"):
                role = f"cashbox:{_cashbox(role.split(':', 1)[1])}"
            lines.append(
                {
                    "role": role,
                    "debit": str(line.get("debit") or "0"),
                    "credit": str(line.get("credit") or "0"),
                    "person": _person(line.get("person")),
                    "cashbox": _cashbox(line.get("cashbox")),
                }
            )
        lines.sort(
            key=lambda ln: f"{ln['role']}|{ln['debit']}|{ln['credit']}|{ln['person']}|{ln['cashbox']}"
        )
        journals.append(
            {
                "step": _map_step(row.get("step")),
                "effectiveAt": _map_time(row.get("effectiveAt")),
                "status": str(row.get("status") or "posted"),
                "lines": lines,
            }
        )
    journals.sort(key=lambda j: f"{j['effectiveAt']}|{j['step']}")
    payload["journals"] = journals

    movements = []
    for row in payload.get("movements") or []:
        if not isinstance(row, dict):
            continue
        movements.append(
            {
                "step": _map_step(row.get("step")),
                "cashbox": _cashbox(row.get("cashbox")),
                "asset": str(row.get("asset") or ""),
                "quantity": str(row.get("quantity") or ""),
                "ownership": str(row.get("ownership") or ""),
                "effectiveAt": _map_time(row.get("effectiveAt")),
            }
        )
    movements.sort(
        key=lambda m: f"{m['effectiveAt']}|{m['step']}|{m['cashbox']}|{m['asset']}|{m['quantity']}"
    )
    payload["movements"] = movements

    obligations = []
    for row in payload.get("obligations") or []:
        if not isinstance(row, dict):
            continue
        mapped = {
            "creationStep": _map_step(row.get("creationStep")),
            "kind": str(row.get("kind") or ""),
            "direction": str(row.get("direction") or ""),
            "asset": str(row.get("asset") or ""),
            "original": str(row.get("original") or ""),
            "remaining": str(row.get("remaining") or ""),
            "person": _person(row.get("person")),
            "tradeId": str(row.get("tradeId") or ""),
            "openedAt": _map_time(row.get("openedAt")),
            "open": bool(row.get("open")),
        }
        mapped["ref"] = (
            _map_obligation_ref(row.get("ref"))
            if row.get("ref")
            else (
                f"{mapped['creationStep']}|{mapped['kind']}|{mapped['direction']}|"
                f"{mapped['asset']}|{mapped['person']}|{mapped['tradeId']}|{mapped['original']}"
            )
        )
        obligations.append(mapped)
    obligations.sort(
        key=lambda o: f"{o['creationStep']}|{o['openedAt']}|{o['kind']}|{o['direction']}|"
        f"{o['asset']}|{o['person']}|{o['tradeId']}|{o['original']}|{o['remaining']}"
    )
    payload["obligations"] = obligations

    fulfilments = []
    for row in payload.get("fulfilments") or []:
        if not isinstance(row, dict):
            continue
        fulfilments.append(
            {
                "eventStep": _map_step(row.get("eventStep")),
                "obligationRef": _map_obligation_ref(row.get("obligationRef")),
                "kind": str(row.get("kind") or ""),
                "direction": str(row.get("direction") or ""),
                "asset": str(row.get("asset") or ""),
                "person": _person(row.get("person")),
                "tradeId": str(row.get("tradeId") or ""),
                "openedAt": _map_time(row.get("openedAt")),
                "original": str(row.get("original") or ""),
                "quantity": str(row.get("quantity") or ""),
                "effectiveAt": _map_time(row.get("effectiveAt")),
                **({"unresolved": True} if row.get("unresolved") is True else {}),
            }
        )
    fulfilments.sort(
        key=lambda f: f"{f['effectiveAt']}|{f['eventStep']}|{f['obligationRef']}|{f['quantity']}"
    )
    payload["fulfilments"] = fulfilments

    layers = []
    for row in payload.get("layers") or []:
        if not isinstance(row, dict):
            continue
        qty = str(row.get("quantity") or "")
        carrying = str(row.get("carrying") or "0")
        # Symmetric empty-slot filter only — never collapse distinct non-empty layers.
        if qty in ("0", "0.000", "0.00", "0.0") and carrying in ("0", "0.000", "0.00", "0.0"):
            continue
        layers.append(
            {
                "asset": str(row.get("asset") or ""),
                "quantity": qty,
                "carrying": carrying,
                "acquisitionStep": _map_step(row.get("acquisitionStep")),
            }
        )
    layers.sort(
        key=lambda layer: f"{layer['asset']}|{layer['acquisitionStep']}|"
        f"{layer['quantity']}|{layer['carrying']}"
    )
    payload["layers"] = layers

    receipts = []
    for row in payload.get("receipts") or []:
        if not isinstance(row, dict):
            continue
        receipts.append(
            {
                "step": _map_step(row.get("step")),
                "replayed": bool(row.get("replayed")),
            }
        )
    receipts.sort(key=lambda r: str(r.get("step") or ""))
    payload["receipts"] = receipts

    links = payload.get("links") if isinstance(payload.get("links"), dict) else {}
    returns = []
    for row in links.get("returns") or []:
        if not isinstance(row, dict):
            continue
        returns.append(
            {
                "step": _map_step(row.get("step")),
                "originalStep": _map_step(row.get("originalStep")),
            }
        )
    returns.sort(key=lambda r: str(r.get("step") or ""))
    reversals = []
    for row in links.get("reversals") or []:
        if not isinstance(row, dict):
            continue
        reversals.append(
            {
                "step": _map_step(row.get("step")),
                "originalStep": _map_step(row.get("originalStep")),
            }
        )
    reversals.sort(key=lambda r: str(r.get("step") or ""))
    payload["links"] = {"returns": returns, "reversals": reversals}
    return payload



def _apply_dart_cross_compare(results: list[dict[str, Any]]) -> tuple[int | None, int | None]:
    dart_path = BUILD_DIR / "dart-results.json"
    require_dart = os.environ.get("ZAR_B5_REQUIRE_DART_RESULTS") == "1"
    cross_aggregate: int | None = None
    cross_semantic: int | None = None
    if not dart_path.is_file():
        if require_dart:
            raise AssertionError(
                "dart-results.json missing; set ZAR_B5_REQUIRE_DART_RESULTS only after Dart run"
            )
        return cross_aggregate, cross_semantic
    dart = json.loads(dart_path.read_text(encoding="utf-8"))
    dart_by_id = {str(item.get("id")): item for item in dart.get("scenarios") or []}
    fixture = _load_fixture()
    expect_by_id = {
        str(s.get("id")): dict(s.get("expect") or {})
        for s in fixture.get("sharedScenarios") or []
        if isinstance(s, dict)
    }
    cross_aggregate = 0
    cross_semantic = 0
    for item in results:
        scenario_id = str(item.get("id"))
        dart_item = dart_by_id.get(scenario_id)
        if dart_item is None:
            if require_dart:
                item["matched"] = False
                item["error"] = "dart scenario missing while ZAR_B5_REQUIRE_DART_RESULTS=1"
            continue
        if not dart_item.get("matched"):
            if item.get("matched"):
                item["matched"] = False
                item["error"] = f"dart scenario {scenario_id} not matched"
            continue
        if not item.get("matched"):
            continue
        pb_proj = item.get("projection") or {}
        dart_proj = dart_item.get("projection") or {}
        # Mandatory fields come from each engine's independent aggregate expect —
        # never the soft intersection of whichever keys happened to be emitted.
        mandatory = sorted(
            set(item.get("aggregateExpectKeys") or [])
            | set(dart_item.get("aggregateExpectKeys") or [])
        )
        if not mandatory:
            mandatory = sorted(set(pb_proj.keys()) | set(dart_proj.keys()))
        if _projection_cross_match(pb_proj, dart_proj, mandatory_keys=mandatory):
            cross_aggregate += 1
            item["crossAggregateMatched"] = True
        else:
            item["matched"] = False
            item["crossAggregateMatched"] = False
            item["error"] = f"dart and pocketbase projections differ for {scenario_id}"
        pb_sem = _semantic_for_cross_engine(item.get("semantic") or {})
        dart_sem = _semantic_for_cross_engine(dart_item.get("semantic") or {})
        if same(pb_sem, dart_sem):
            cross_semantic += 1
            item["crossSemanticMatched"] = True
        elif item.get("matched"):
            item["matched"] = False
            item["semanticMatched"] = False
            item["crossSemanticMatched"] = False
            item["error"] = f"dart and pocketbase semantic differ for {scenario_id}"
        else:
            item["crossSemanticMatched"] = False
    return cross_aggregate, cross_semantic


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True, type=Path)
    args = parser.parse_args()
    pocketbase = args.pocketbase.resolve()

    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="titan-mgold-b5-parity-") as temp:
        temp_root = Path(temp)
        data_dir = temp_root / "pb_data"
        migrations_dir = temp_root / "pb_migrations"
        hooks_dir = temp_root / "pb_hooks"
        log_path = temp_root / "pocketbase.log"
        shutil.copytree(ROOT / "server" / "pb_migrations", migrations_dir)
        shutil.copytree(ROOT / "server" / "pb_hooks", hooks_dir)
        _migrate(pocketbase, data_dir, migrations_dir)
        (data_dir / "zar_accounting_foundation.enabled").write_text(
            "1", encoding="utf-8"
        )
        (data_dir / "zar_accounting_test_inject.enabled").write_text(
            "1", encoding="utf-8"
        )
        (data_dir / "zar_manufactured_financial_dev.enabled").write_text(
            "1", encoding="utf-8"
        )
        super_password = ensure_superuser(pocketbase, data_dir)

        def _serve() -> subprocess.Popen:
            child_env = os.environ.copy()
            child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
            child_env["ZAR_ACCOUNTING_TEST_INJECT"] = "1"
            child_env["ZAR_MANUFACTURED_FINANCIAL_DEV"] = "1"
            return subprocess.Popen(
                [
                    str(pocketbase),
                    "serve",
                    f"--http=127.0.0.1:{port}",
                    f"--dir={data_dir}",
                    f"--migrationsDir={migrations_dir}",
                    f"--hooksDir={hooks_dir}",
                    "--hooksWatch=false",
                ],
                cwd=str(ROOT),
                stdout=log_path.open("a", encoding="utf-8"),
                stderr=subprocess.STDOUT,
                text=True,
                env=child_env,
            )

        def _stop(proc: subprocess.Popen) -> None:
            proc.terminate()
            try:
                proc.wait(timeout=15)
            except Exception:
                proc.kill()

        proc = _serve()
        rejects = 0
        exit_code = 0
        try:
            _wait_for_health(base_url, proc)
            admin_token = auth_superuser(base_url, super_password)
            _enable_foundation(base_url, admin_token)
            _enable_manufactured_dev(base_url, admin_token)
            st_set, settings = _request(
                base_url, "GET", "/api/settings", token=admin_token,
            )
            if st_set != 200 or not isinstance(settings, dict):
                raise RuntimeError(f"settings read failed: {st_set} {settings}")
            settings["rateLimits"] = {"enabled": False, "rules": []}
            st_rl, rl_body = _request(
                base_url,
                "PATCH",
                "/api/settings",
                token=admin_token,
                body=settings,
            )
            if st_rl != 200:
                raise RuntimeError(f"disable rate limits failed: {st_rl} {rl_body}")

            suffix = secrets.token_hex(6)
            email = f"b5p-{suffix}@example.test"
            password = f"B5parity-{suffix}-Aa1!"
            user_id, token = signup_public_member(
                base_url, email=email, password=password
            )
            status, workspace = _request(
                base_url,
                "POST",
                "/api/zar/bootstrap/workspace",
                body={"displayName": "Manufactured B5 Parity Lab"},
                token=token,
            )
            if status != 200:
                raise RuntimeError(f"bootstrap failed: {status} {workspace}")
            ws = str(workspace["workspaceId"])
            _seed_cashbox(base_url, token, ws, user_id, "main", suffix)
            _seed_person(base_url, token, ws, user_id, "sup-1", suffix)
            _seed_person(base_url, token, ws, user_id, "cust-1", suffix)
            st_period, period_body = _request(
                base_url,
                "POST",
                "/api/zar/period/lock",
                token=token,
                body={
                    "workspaceId": ws,
                    "id": f"period-b5p-{suffix}",
                    "label": "manufactured b5 parity June",
                    "startsAt": "2026-06-01T00:00:00.000Z",
                    "endsAt": "2026-06-30T23:59:59.000Z",
                    "locked": False,
                },
            )
            if st_period != 200:
                raise RuntimeError(f"seed open period failed: {st_period} {period_body}")

            st_probe, probe = _request(
                base_url,
                "POST",
                "/api/zar/accounting/test/manufactured-seed",
                token=token,
                body={"workspaceId": ws, "_probeHookRevision": True},
            )
            if st_probe != 200 or (probe or {}).get("hookRevision") != "b5-seed-v3":
                raise RuntimeError(
                    f"manufactured seed hook not loaded: {st_probe} {probe}"
                )

            _assert_reject(
                base_url,
                token,
                ws,
                name="sku-wac",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:sku:sku1",
                    "quantity": "2",
                    "amountToman": "1000",
                    "tradeId": "L-sku",
                },
                suffix=suffix,
            )
            rejects += 1
            _assert_reject(
                base_url,
                token,
                ws,
                name="missing-snapshot",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:piece:pA",
                    "quantity": "4.000",
                    "amountToman": str(PA_COST),
                    "tradeId": "L1-nosnap",
                },
                suffix=suffix,
            )
            rejects += 1

            _seed_catalog_snapshot(
                base_url,
                token,
                ws,
                piece_id="pA",
                snapshot_id="snap-pa",
                net="4.000",
                consideration=str(PA_COST),
            )
            _seed_catalog_snapshot(
                base_url,
                token,
                ws,
                piece_id="pB",
                snapshot_id="snap-pb",
                net="6.000",
                consideration=str(PB_COST),
            )
            _seed_baseline_cash_melted(base_url, token, ws, suffix)
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-agr-pa-{suffix}",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:piece:pA",
                    "quantity": "4.000",
                    "amountToman": str(PA_COST),
                    "tradeId": "L1",
                    "pricingSnapshotId": "snap-pa",
                },
                effective_at="2026-06-04T16:00:00.000Z",
            )
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-agr-pb-{suffix}",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:piece:pB",
                    "quantity": "6.000",
                    "amountToman": str(PB_COST),
                    "tradeId": "L2",
                    "pricingSnapshotId": "snap-pb",
                },
                effective_at="2026-06-04T16:01:00.000Z",
            )
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-prepay-l1-{suffix}",
                economic_type="supplierPrepayment",
                payload={
                    "personId": "sup-1",
                    "cashboxId": "main",
                    "amountToman": str(PREPAY),
                    "tradeId": "L1",
                },
                effective_at="2026-06-04T16:02:00.000Z",
            )
            snap = snapshot_of(base_url, token, ws)
            obl_a = _open_obligation_id(
                snap,
                asset_key="mgold:piece:pA",
                direction="receive",
                kind="executoryTrade",
            )
            _assert_reject(
                base_url,
                token,
                ws,
                name="fractional-piece",
                economic_type="delivery",
                payload={
                    "obligationId": obl_a,
                    "quantity": "2.000",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                suffix=suffix,
            )
            rejects += 1
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-dlv-pa-{suffix}",
                economic_type="delivery",
                payload={
                    "obligationId": obl_a,
                    "quantity": "4.000",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                effective_at="2026-06-04T16:03:00.000Z",
            )
            snap = snapshot_of(base_url, token, ws)
            obl_b = _open_obligation_id(
                snap,
                asset_key="mgold:piece:pB",
                direction="receive",
                kind="executoryTrade",
            )
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-dlv-pb-{suffix}",
                economic_type="delivery",
                payload={
                    "obligationId": obl_b,
                    "quantity": "6.000",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                effective_at="2026-06-04T16:04:00.000Z",
            )
            snap = snapshot_of(base_url, token, ws)
            ap_candidates: list[tuple[str, int, str]] = []
            for row in snap.get("obligations") or []:
                data = _plain(row)
                if str(data.get("economicKind") or "") != "recognizedPayable":
                    continue
                if str(data.get("assetIdentityKey") or "") != "currency:TOMAN":
                    continue
                rem = str(data.get("remainingQuantity") or "0")
                if rem in ("0", "0.000"):
                    continue
                oid = row.get("id") or data.get("obligationId") or data.get("id")
                if oid:
                    ap_candidates.append(
                        (str(oid), int(rem), str(data.get("linkedTradeId") or ""))
                    )
            ap_a_id = next(
                (o for o, rem, t in ap_candidates if t == "L1" or rem == AP_PAY_A),
                _open_obligation_id(
                    snap,
                    asset_key="currency:TOMAN",
                    direction="deliver",
                    kind="recognizedPayable",
                ),
            )
            ap_b_id = next(
                (o for o, rem, t in ap_candidates if t == "L2" or rem == AP_PAY_B),
                None,
            )
            if ap_b_id is None:
                raise AssertionError(f"AP L2 missing: {ap_candidates}")
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-pay-apa-{suffix}",
                economic_type="payablePayment",
                payload={
                    "personId": "sup-1",
                    "cashboxId": "main",
                    "amountToman": str(AP_PAY_A),
                    "obligationId": ap_a_id,
                },
                effective_at="2026-06-04T16:05:00.000Z",
            )
            _post_ok(
                base_url,
                token,
                ws,
                key=f"b5p-pay-apb-{suffix}",
                economic_type="payablePayment",
                payload={
                    "personId": "sup-1",
                    "cashboxId": "main",
                    "amountToman": str(AP_PAY_B),
                    "obligationId": ap_b_id,
                },
                effective_at="2026-06-04T16:06:00.000Z",
            )
            snap = snapshot_of(base_url, token, ws)
            layers = _manufactured_layers(snap)
            if len(layers) != 2:
                raise AssertionError(f"expected 2 manufactured layers, got {layers}")
            for layer in layers:
                if str(layer.get("method") or "") != "specific_identification":
                    raise AssertionError(f"expected SID method, got {layer}")
            carrying = _carrying_sum(layers)
            if carrying != MFG_CARRY:
                raise AssertionError(
                    f"expected manufactured carrying {MFG_CARRY}, got {carrying}"
                )
            by_key = {str(layer.get("assetIdentityKey")): layer for layer in layers}
            if int(str(by_key["mgold:piece:pA"].get("carryingCostToman"))) != PA_COST:
                raise AssertionError(f"pA carrying mismatch: {by_key['mgold:piece:pA']}")
            if int(str(by_key["mgold:piece:pB"].get("carryingCostToman"))) != PB_COST:
                raise AssertionError(f"pB carrying mismatch: {by_key['mgold:piece:pB']}")

            role_nets = _role_nets(snap)
            inv_gl = role_nets.get("inventory_gold", 0)
            ap_net = role_nets.get("ap_control", 0)
            adv_net = role_nets.get("supplier_advances", 0)
            rev_net = role_nets.get("revenue_sales", 0)
            cogs_net = role_nets.get("cogs", 0)
            if inv_gl != GL_AFTER_D:
                raise AssertionError(f"GL inventory_gold expected {GL_AFTER_D}, got {inv_gl}")
            if ap_net != 0:
                raise AssertionError(f"AP expected 0, got {ap_net}")
            if adv_net != 0:
                raise AssertionError(f"supplier advances expected 0, got {adv_net}")
            if rev_net != 0 or cogs_net != 0:
                raise AssertionError(f"revenue/cogs expected 0, got {rev_net}/{cogs_net}")
            cash_total = _cash_total(snap)
            if cash_total != CASH_AFTER_D:
                raise AssertionError(
                    f"cash after A–D expected {CASH_AFTER_D}, got {cash_total}"
                )
            melted_layers = [
                _plain(r)
                for r in (snap.get("costBasis") or [])
                if str(_plain(r).get("assetIdentityKey") or "") == "gold:750"
            ]
            melted = sum(int(str(x.get("carryingCostToman") or "0")) for x in melted_layers)
            if melted != MELTED_CARRY:
                raise AssertionError(f"melted carrying expected {MELTED_CARRY}, got {melted}")

            snap_ad = snap
            BUILD_DIR.mkdir(parents=True, exist_ok=True)
            (BUILD_DIR / "snapshots").mkdir(exist_ok=True)
            (BUILD_DIR / "semantics").mkdir(exist_ok=True)
            (BUILD_DIR / "snapshots" / "A-D-full.json").write_text(
                json.dumps(snap_ad, indent=2),
                encoding="utf-8",
            )
            sem_ad = semantic(snap_ad, {"main": "main", "sup-1": "sup-1", "cust-1": "cust-1"})
            (BUILD_DIR / "semantics" / "pb-A-D-full.json").write_text(
                json.dumps(sem_ad, ensure_ascii=False, indent=2),
                encoding="utf-8",
            )
            print(
                f"AGGREGATE A-D-full carrying={carrying} gl={inv_gl} "
                f"cash={cash_total} method=specific_identification"
            )

            expect_ad = _fixture_expect("A-D-full")
            scenario_ad = _build_scenario_record(
                "A-D-full",
                snap_ad,
                _projection_ad(snap_ad),
                _independent_ad(expect_ad),
                required_event_types=[
                    "tradeAgreement",
                    "supplierPrepayment",
                    "delivery",
                    "payablePayment",
                ],
            reverse={"main": "main", "sup-1": "sup-1", "cust-1": "cust-1"},
        )

            _sell_collected(
                base_url, token, ws, suffix,
                piece="pA", trade="SELL-A", amount=SELL_A, snap_id="snap-pa", qty="4.000",
                agree_at="2026-06-04T17:00:00.000Z",
                deliver_at="2026-06-04T17:01:00.000Z",
                collect_at="2026-06-04T17:02:00.000Z",
            )
            _sell_collected(
                base_url, token, ws, suffix,
                piece="pB", trade="SELL-B", amount=SELL_B, snap_id="snap-pb", qty="6.000",
                agree_at="2026-06-04T18:00:00.000Z",
                deliver_at="2026-06-04T18:01:00.000Z",
                collect_at="2026-06-04T18:02:00.000Z",
            )

            snap_m = snapshot_of(base_url, token, ws)
            revenue, cogs = _role_amounts(snap_m)
            if revenue != REV_M:
                raise AssertionError(f"expected revenue {REV_M}, got {revenue}")
            if cogs != COGS_M:
                raise AssertionError(f"expected COGS {COGS_M}, got {cogs}")
            remaining = _carrying_sum(_manufactured_layers(snap_m))
            if remaining != 0:
                raise AssertionError(
                    f"expected manufactured carrying 0 after M, got {remaining} "
                    f"layers={_manufactured_layers(snap_m)}"
                )
            print(
                f"AGGREGATE sale revenue={revenue} cogs={cogs} manufactured_carrying={remaining}"
            )

            sem_m = semantic(snap_m, {"main": "main", "sup-1": "sup-1", "cust-1": "cust-1"})
            (BUILD_DIR / "snapshots" / "M-dual-sales.json").write_text(
                json.dumps(snap_m, indent=2),
                encoding="utf-8",
            )
            (BUILD_DIR / "semantics" / "pb-M-dual-sales.json").write_text(
                json.dumps(sem_m, ensure_ascii=False, indent=2),
                encoding="utf-8",
            )
            expect_m = _fixture_expect("M-dual-sales")
            scenario_m = _build_scenario_record(
                "M-dual-sales",
                snap_m,
                {
                    "revenue": str(revenue),
                    "cogs": str(cogs),
                    "grossProfit": str(revenue - cogs),
                    "manufacturedCarrying": "0",
                    "meltedCarrying": str(MELTED_CARRY),
                    "inventoryGold": str(_role_nets(snap_m).get("inventory_gold", 0)),
                    "cashToman": str(_cash_total(snap_m)),
                },
                {
                    "revenue": expect_m.get("revenue"),
                    "cogs": expect_m.get("cogs"),
                    "grossProfit": expect_m.get("grossProfit"),
                    "manufacturedCarrying": expect_m.get("manufacturedCarrying"),
                    "meltedCarrying": "200000000",
                    "inventoryGold": "200000000",
                    "cashToman": "53000000",
                },
                required_event_types=["tradeAgreement", "delivery", "collection"],
            reverse={"main": "main", "sup-1": "sup-1", "cust-1": "cust-1"},
        )

            if rejects < 3:
                raise AssertionError(f"expected at least 3 fail-closed rejects, got {rejects}")

            isolated = _run_isolated_shared_scenarios(base_url, admin_token)
            results = [scenario_ad, scenario_m, *isolated]
            cross_aggregate, cross_semantic = _apply_dart_cross_compare(results)

            aggregate_comparisons = sum(1 for r in results if r.get("aggregateMatched"))
            semantic_comparisons = sum(1 for r in results if r.get("semanticMatched"))
            matched_count = sum(1 for r in results if r.get("matched"))

            pb_body = {
                "engine": "pocketbase",
                "sharedScenarios": len(results),
                "aggregateComparisons": aggregate_comparisons,
                "semanticComparisons": semantic_comparisons,
                "durableRejection": rejects,
                "crossAggregate": cross_aggregate,
                "crossSemantic": cross_semantic,
                "scenarios": results,
            }
            BUILD_DIR.mkdir(parents=True, exist_ok=True)
            (BUILD_DIR / "pb-results.json").write_text(
                json.dumps(pb_body, ensure_ascii=False, indent=2),
                encoding="utf-8",
            )

            if matched_count != len(results):
                exit_code = 1
            status_word = "PASS" if exit_code == 0 else "FAIL"
            print(
                f"{status_word} manufactured PocketBase B5-R3 parity "
                f"rejects={rejects} shared={len(results)} matched={matched_count} "
                f"aggregate={aggregate_comparisons} semantic={semantic_comparisons} "
                f"crossAggregate={cross_aggregate} crossSemantic={cross_semantic} "
                f"sid_carrying={MFG_CARRY} cash_after_d={CASH_AFTER_D} "
                f"gl_after_d={GL_AFTER_D} revenue={REV_M} cogs={COGS_M} "
                "manufactured_carrying_after_sales=0"
            )
        finally:
            _stop(proc)
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())