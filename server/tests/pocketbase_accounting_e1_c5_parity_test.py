"""E1-C5 PocketBase side of the shared accounting fixture.

Boots disposable PocketBase 0.40.4 with real migrations, hooks, and HTTP.
Compares persisted economic state to the independent fixture. Does not
treat a skipped scenario as a pass and does not call production.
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
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path
from typing import Any

from pocketbase_accounting_p2_1_test import (
    _enable_foundation,
    _free_port,
    _migrate,
    _request,
    _wait_for_health,
)
from pocketbase_test_users import auth_superuser, ensure_superuser, signup_public_member

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = ROOT / "test" / "fixtures" / "accounting_e1_c5_scenarios.json"
BUILD = ROOT / "build" / "e1-c5"

ROLE_BY_ID = {
    "acct-1100": "cash_control",
    "acct-1300": "inventory_fx",
    "acct-1400": "inventory_gold",
    "acct-1500": "ar_control",
    "acct-1600": "supplier_advances",
    "acct-2100": "ap_control",
    "acct-2200": "customer_advances",
    "acct-2300": "customer_deposits",
    "acct-3100": "capital",
    "acct-3200": "drawings",
    "acct-3300": "retained_earnings",
    "acct-3400": "opening_equity",
    "acct-4100": "revenue_sales",
    "acct-4190": "sales_returns",
    "acct-5000": "cogs",
    "acct-6100": "expense_operating",
}

PERIOD_START = "2020-01-01T00:00:00.000Z"
PERIOD_END = "2099-12-31T23:59:59.000Z"


def norm_qty(raw: Any) -> str:
    text = str(raw).strip()
    negative = text.startswith("-")
    if text.startswith("+") or text.startswith("-"):
        text = text[1:]
    if "." in text:
        whole, frac = text.split(".", 1)
        whole = whole.lstrip("0") or "0"
        frac = frac.rstrip("0")
        text = whole if not frac else f"{whole}.{frac}"
    else:
        text = text.lstrip("0") or "0"
    if text in ("", "0"):
        return "0"
    return f"-{text}" if negative else text


def plain(row: dict[str, Any]) -> dict[str, Any]:
    data = row.get("data")
    if isinstance(data, str):
        data = json.loads(data)
    return data if isinstance(data, dict) else {}


def row_sort_key(row: dict[str, Any]) -> str:
    return "|".join(
        str(row.get(key) or "")
        for key in ("kind", "direction", "asset", "person", "tradeId", "remaining")
    )


def line_role(line: dict[str, Any], reverse: dict[str, str]) -> str:
    role = str(line.get("accountRole") or "").strip()
    if role.startswith("cashbox:"):
        cashbox = role.split(":", 1)[1]
        return "cashbox:" + reverse.get(cashbox, cashbox)
    if role:
        return role
    account = str(line.get("accountId") or "").strip()
    if account.startswith("acct-cashbox-"):
        cashbox = account[len("acct-cashbox-") :]
        return "cashbox:" + reverse.get(cashbox, cashbox)
    if account in ROLE_BY_ID:
        return ROLE_BY_ID[account]
    return f"id:{account}" if account else "id:missing"


def project(snapshot: dict[str, Any], expect: dict[str, Any], reverse: dict[str, str]) -> dict[str, Any]:
    layers = []
    for row in snapshot.get("costBasis") or []:
        data = plain(row)
        asset = str(row.get("assetIdentityKey") or data.get("assetIdentityKey") or "")
        qty = norm_qty(data.get("remainingQuantity") or "0")
        carrying = str(data.get("carryingCostToman") or "0")
        if qty == "0" and carrying in ("0", ""):
            continue
        layers.append({"asset": asset, "quantity": qty, "carrying": carrying})
    layers.sort(key=lambda item: item["asset"])

    sums: dict[tuple[str, str, str], Decimal] = {}
    for row in snapshot.get("movements") or []:
        data = plain(row)
        cashbox = reverse.get(str(data.get("cashboxId") or ""), str(data.get("cashboxId") or ""))
        asset = str(data.get("assetIdentityKey") or "")
        ownership = str(data.get("ownership") or "owned")
        delta = Decimal(str(data.get("quantityDelta") or "0"))
        key = (cashbox, asset, ownership)
        sums[key] = sums.get(key, Decimal("0")) + delta
    positions = []
    for (cashbox, asset, ownership), total in sums.items():
        qty = norm_qty(format(total, "f"))
        if qty == "0":
            continue
        positions.append(
            {
                "cashbox": cashbox,
                "asset": asset,
                "ownership": ownership,
                "quantity": qty,
            }
        )
    positions.sort(key=lambda item: f"{item['cashbox']}|{item['asset']}|{item['ownership']}")

    obligations = []
    for row in snapshot.get("obligations") or []:
        data = plain(row)
        remaining = norm_qty(data.get("remainingQuantity") or "0")
        if remaining == "0":
            continue
        person = str(data.get("personId") or "")
        obligations.append(
            {
                "kind": data.get("economicKind") or "executoryTrade",
                "direction": data.get("direction"),
                "asset": data.get("assetIdentityKey"),
                "remaining": remaining,
                "person": reverse.get(person, person),
                "tradeId": data.get("linkedTradeId") or "",
            }
        )
    obligations.sort(key=row_sort_key)

    nets: dict[str, int] = {}
    journals = list(snapshot.get("journals") or [])
    for row in journals:
        data = plain(row)
        if data.get("status") not in (None, "posted"):
            raise AssertionError(f"non-posted journal {row.get('id')}")
        for line in data.get("lines") or []:
            role = line_role(line, reverse)
            debit = int(str(line.get("debitToman") or "0"))
            credit = int(str(line.get("creditToman") or "0"))
            nets[role] = nets.get(role, 0) + debit - credit
    if sum(nets.values()) != 0:
        raise AssertionError(f"role nets do not balance: {nets}")
    role_nets = {key: str(value) for key, value in sorted(nets.items()) if value != 0}

    body: dict[str, Any] = {
        "eventCount": len(snapshot.get("events") or []),
        "journalCount": len(journals),
        "layers": layers,
        "obligations": obligations,
        "positions": positions,
        "roleNets": role_nets,
    }
    if "orderedInventoryDebits" in expect:
        ordered = sorted(
            journals,
            key=lambda row: (
                str(plain(row).get("effectiveAt") or ""),
                str(plain(row).get("documentNumber") or row.get("id") or ""),
            ),
        )
        debits = []
        for row in ordered:
            for line in plain(row).get("lines") or []:
                if line_role(line, reverse) == "inventory_gold":
                    debit = int(str(line.get("debitToman") or "0"))
                    if debit > 0:
                        debits.append(str(debit))
        body["orderedInventoryDebits"] = debits
    if "openDeliverToman" in expect:
        total = 0
        for row in snapshot.get("obligations") or []:
            data = plain(row)
            remaining = norm_qty(data.get("remainingQuantity") or "0")
            if remaining == "0":
                continue
            if data.get("direction") != "deliver":
                continue
            if data.get("assetIdentityKey") != "currency:TOMAN":
                continue
            total += int(str(data.get("remainingQuantity")))
        body["openDeliverToman"] = str(total)
    return body


def expected_projection(expect: dict[str, Any]) -> dict[str, Any]:
    layers = [dict(item) for item in expect.get("layers") or []]
    layers.sort(key=lambda item: item["asset"])
    positions = [dict(item) for item in expect.get("positions") or []]
    positions.sort(key=lambda item: f"{item['cashbox']}|{item['asset']}|{item['ownership']}")
    obligations = [dict(item) for item in expect.get("obligations") or []]
    obligations.sort(key=row_sort_key)
    nets = {str(key): str(value) for key, value in (expect.get("roleNets") or {}).items()}
    body: dict[str, Any] = {
        "eventCount": expect["eventCount"],
        "journalCount": expect["journalCount"],
        "layers": layers,
        "obligations": obligations,
        "positions": positions,
        "roleNets": dict(sorted(nets.items())),
    }
    if "orderedInventoryDebits" in expect:
        body["orderedInventoryDebits"] = expect["orderedInventoryDebits"]
    if "openDeliverToman" in expect:
        body["openDeliverToman"] = str(expect["openDeliverToman"])
    return body


def same(left: Any, right: Any) -> bool:
    return json.dumps(left, sort_keys=True) == json.dumps(right, sort_keys=True)


def iso(value: Any) -> str:
    text = str(value).strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    moment = datetime.fromisoformat(text).astimezone(timezone.utc)
    return moment.strftime("%Y-%m-%dT%H:%M:%S.") + f"{moment.microsecond // 1000:03d}Z"


def intended_category(step: dict[str, Any]) -> str:
    explicit = step.get("rejectCategory")
    if explicit:
        return str(explicit)
    auth = step.get("auth") or "member"
    if auth in ("crossWorkspace", "nonMember"):
        return "forbidden"
    return "business"


def observed_category(status: int, body: Any) -> str:
    if status in (401, 403):
        return "forbidden"
    message = ""
    if isinstance(body, dict):
        message = str(body.get("message") or body.get("data") or "")
    if status == 400 or (status == 409 and "idempotency" in message.lower()):
        return "business"
    return "infrastructure"


FINANCIAL_COLLECTIONS = (
    "events",
    "journals",
    "movements",
    "obligations",
    "fulfilments",
    "costBasis",
    "receipts",
    "audits",
)


def durable_canonical(snapshot: dict[str, Any]) -> str:
    body: dict[str, Any] = {}
    for key in FINANCIAL_COLLECTIONS:
        rows = snapshot.get(key) or []
        if not isinstance(rows, list):
            rows = []
        cloned = json.loads(json.dumps(rows))
        cloned.sort(key=lambda row: str(row.get("id") or ""))
        body[key] = cloned
    return json.dumps(body, sort_keys=True)


def semantic(snapshot: dict[str, Any], reverse: dict[str, str]) -> dict[str, Any]:
    step_of: dict[str, str] = {}
    events = []
    for row in snapshot.get("events") or []:
        data = plain(row)
        step = str(row.get("idempotencyKey") or data.get("idempotencyKey") or "")
        step_of[str(row.get("id"))] = step
        events.append(
            {
                "step": step,
                "type": str(data.get("economicType") or ""),
                "effectiveAt": iso(data.get("effectiveAt")),
            }
        )
    events.sort(key=lambda item: f"{item['effectiveAt']}|{item['step']}")

    journal_step: dict[str, str] = {}
    ordered = sorted(
        snapshot.get("journals") or [],
        key=lambda row: (
            str(plain(row).get("effectiveAt") or ""),
            step_of.get(str(plain(row).get("eventId") or ""), ""),
        ),
    )
    journals = []
    returns = []
    for row in ordered:
        data = plain(row)
        step = step_of.get(str(data.get("eventId") or ""), "")
        journal_step[str(row.get("id"))] = step
        lines = []
        for line in data.get("lines") or []:
            person = str(line.get("personId") or "")
            cashbox = str(line.get("cashboxId") or "")
            lines.append(
                {
                    "role": line_role(line, reverse),
                    "debit": str(int(str(line.get("debitToman") or "0"))),
                    "credit": str(int(str(line.get("creditToman") or "0"))),
                    "person": reverse.get(person, person),
                    "cashbox": reverse.get(cashbox, cashbox),
                }
            )
        lines.sort(key=lambda item: f"{item['role']}|{item['debit']}|{item['credit']}|{item['person']}|{item['cashbox']}")
        journals.append(
            {
                "step": step,
                "effectiveAt": iso(data.get("effectiveAt")),
                "status": str(data.get("status") or "posted"),
                "lines": lines,
            }
        )
        payload = {}
        event_payload = next(
            (plain(event).get("payload") or {} for event in snapshot.get("events") or [] if event.get("id") == data.get("eventId")),
            {},
        )
        if isinstance(event_payload, dict):
            payload = event_payload
        original = payload.get("originalEventId")
        event_type = ""
        for event in snapshot.get("events") or []:
            if event.get("id") == data.get("eventId"):
                event_type = str(plain(event).get("economicType") or "")
        if original and event_type in ("saleReturn", "purchaseReturn"):
            returns.append({"step": step, "originalStep": step_of.get(str(original), "")})
    reversals = []
    for row in ordered:
        data = plain(row)
        target = data.get("reversesJournalId")
        if not target:
            continue
        reversals.append(
            {
                "step": step_of.get(str(data.get("eventId") or ""), ""),
                "originalStep": journal_step.get(str(target), ""),
            }
        )
    returns.sort(key=lambda item: str(item["step"]))
    reversals.sort(key=lambda item: str(item["step"]))

    movements = []
    for row in snapshot.get("movements") or []:
        data = plain(row)
        cashbox = str(data.get("cashboxId") or "")
        movements.append(
            {
                "step": step_of.get(str(data.get("eventId") or ""), ""),
                "cashbox": reverse.get(cashbox, cashbox),
                "asset": str(data.get("assetIdentityKey") or ""),
                "quantity": norm_qty(data.get("quantityDelta") or "0"),
                "ownership": str(data.get("ownership") or "owned"),
                "effectiveAt": iso(data.get("effectiveAt")),
            }
        )
    movements.sort(
        key=lambda item: f"{item['effectiveAt']}|{item['step']}|{item['cashbox']}|{item['asset']}|{item['quantity']}"
    )

    obligations = []
    obligation_by_id: dict[str, dict[str, Any]] = {}
    for row in snapshot.get("obligations") or []:
        data = plain(row)
        person = str(data.get("personId") or "")
        record = {
            "creationStep": step_of.get(str(data.get("eventId") or ""), ""),
            "kind": data.get("economicKind") or "executoryTrade",
            "direction": data.get("direction"),
            "asset": data.get("assetIdentityKey"),
            "original": norm_qty(data.get("openedQuantity") or "0"),
            "remaining": norm_qty(data.get("remainingQuantity") or "0"),
            "person": reverse.get(person, person),
            "tradeId": data.get("linkedTradeId") or "",
            "openedAt": iso(data.get("openedAt")),
            "open": norm_qty(data.get("remainingQuantity") or "0") != "0",
            "_id": str(row.get("id")),
        }
        obligation_by_id[str(row.get("id"))] = record
        obligations.append(record)
    obligations.sort(
        key=lambda item: "|".join(
            str(item.get(key) or "")
            for key in (
                "creationStep",
                "openedAt",
                "kind",
                "direction",
                "asset",
                "person",
                "tradeId",
                "original",
                "remaining",
            )
        )
    )
    obligation_ref_by_id = assign_semantic_obligation_refs(obligations)

    fulfilments = []
    for row in snapshot.get("fulfilments") or []:
        data = plain(row)
        event_step = step_of.get(str(data.get("eventId") or ""), "")
        obligation = obligation_by_id.get(str(data.get("obligationId") or ""))
        if obligation is None:
            fulfilments.append(
                {
                    "eventStep": event_step,
                    "obligationRef": "",
                    "unresolved": True,
                    "quantity": norm_qty(data.get("quantity") or "0"),
                    "effectiveAt": iso(data.get("at")),
                }
            )
            continue
        fulfilments.append(
            {
                "eventStep": event_step,
                "obligationRef": obligation_ref_by_id.get(str(data.get("obligationId") or ""), ""),
                "kind": obligation["kind"],
                "direction": obligation["direction"],
                "asset": obligation["asset"],
                "person": obligation["person"],
                "tradeId": obligation["tradeId"],
                "openedAt": obligation["openedAt"],
                "original": obligation["original"],
                "quantity": norm_qty(data.get("quantity") or "0"),
                "effectiveAt": iso(data.get("at")),
            }
        )
    fulfilments.sort(
        key=lambda item: (
            f"{item['effectiveAt']}|{item['eventStep']}|"
            f"{item.get('obligationRef') or ''}|{item['quantity']}"
        )
    )

    layers = []
    for row in snapshot.get("costBasis") or []:
        data = plain(row)
        layers.append(
            {
                "asset": str(row.get("assetIdentityKey") or data.get("assetIdentityKey") or ""),
                "quantity": norm_qty(data.get("remainingQuantity") or "0"),
                "carrying": str(data.get("carryingCostToman") or "0"),
                "acquisitionStep": step_of.get(str(data.get("acquisitionEventId") or ""), ""),
            }
        )
    layers.sort(key=lambda item: str(item["asset"]))

    receipts = []
    for row in snapshot.get("receipts") or []:
        data = plain(row)
        receipts.append(
            {
                "step": str(data.get("idempotencyKey") or row.get("idempotencyKey") or ""),
                "replayed": bool(data.get("replayed")),
            }
        )
    receipts.sort(key=lambda item: str(item["step"]))
    return {
        "events": events,
        "journals": journals,
        "movements": movements,
        "obligations": obligations,
        "fulfilments": fulfilments,
        "layers": layers,
        "receipts": receipts,
        "links": {"returns": returns, "reversals": reversals},
    }


def semantic_obligation_identity(row: dict[str, Any]) -> str:
    return "|".join(
        str(row.get(key) or "")
        for key in (
            "creationStep",
            "kind",
            "direction",
            "asset",
            "person",
            "tradeId",
            "original",
        )
    )


def assign_semantic_obligation_refs(obligations: list[dict[str, Any]]) -> dict[str, str]:
    counts: dict[str, int] = {}
    for row in obligations:
        identity = semantic_obligation_identity(row)
        counts[identity] = counts.get(identity, 0) + 1
    seen: dict[str, int] = {}
    refs: dict[str, str] = {}
    for row in obligations:
        identity = semantic_obligation_identity(row)
        total = counts.get(identity, 1)
        index = seen.get(identity, 0) + 1
        seen[identity] = index
        ref = identity if total == 1 else f"{identity}#{index}"
        row["ref"] = ref
        raw_id = row.pop("_id", None)
        if raw_id:
            refs[str(raw_id)] = ref
    return refs


def fixture_ref_step(raw: Any) -> str | None:
    if isinstance(raw, dict) and isinstance(raw.get("$ref"), str):
        ref = raw["$ref"]
        parts = ref.split(":", 1)
        return parts[1] if len(parts) == 2 else ref
    if isinstance(raw, str) and raw:
        return raw
    return None


def semantic_invariant(document: dict[str, Any], scenario: dict[str, Any]) -> str | None:
    events = document["events"]
    event_steps = {event["step"] for event in events}
    successful_keys = {
        step.get("idempotencyKey")
        for step in scenario["steps"]
        if step.get("action") != "lockPeriod"
        and not step.get("replayOf")
        and not step.get("expectRejected")
        and step.get("idempotencyKey")
    }
    expected = []
    for step in scenario["steps"]:
        if step.get("action") == "lockPeriod" or step.get("replayOf"):
            continue
        key = step.get("idempotencyKey")
        if not key:
            continue
        if step.get("expectRejected"):
            if key in event_steps and key not in successful_keys:
                return f"rejected step {key} persisted an economic event"
            continue
        expected.append(
            {"step": key, "type": step["economicType"], "effectiveAt": iso(step["effectiveAt"])}
        )
    expected.sort(key=lambda item: f"{item['effectiveAt']}|{item['step']}")
    if not same(events, expected):
        return "semantic events differ from fixture steps"
    obligations_by_ref: dict[str, dict[str, Any]] = {}
    refs: set[str] = set()
    for obligation in document["obligations"]:
        ref = str(obligation.get("ref") or "")
        if not ref or not obligation.get("creationStep"):
            return "obligation is missing a collision-safe semantic reference"
        if ref in refs:
            return "obligation semantic references collide"
        refs.add(ref)
        obligations_by_ref[ref] = obligation
    for fulfilment in document["fulfilments"]:
        if fulfilment.get("unresolved") or not fulfilment.get("obligationRef"):
            return "orphan or unresolved fulfilment evidence is present"
        obligation = obligations_by_ref.get(str(fulfilment["obligationRef"]))
        if obligation is None:
            return "fulfilment refers to an unknown obligation"
        for field in (
            "kind",
            "direction",
            "asset",
            "person",
            "tradeId",
            "openedAt",
            "original",
        ):
            if fulfilment.get(field) != obligation.get(field):
                return "fulfilment obligation identity does not match its reference"
    consumed: dict[str, Decimal] = {}
    for fulfilment in document["fulfilments"]:
        key = str(fulfilment["obligationRef"])
        consumed[key] = consumed.get(key, Decimal("0")) + Decimal(str(fulfilment["quantity"]))
    open_actual = []
    for obligation in obligations_by_ref.values():
        ref = str(obligation["ref"])
        taken = consumed.get(ref, Decimal("0"))
        explained = Decimal(str(obligation["original"])) - taken
        if norm_qty(explained) != str(obligation["remaining"]):
            return f"obligation history does not explain {obligation['kind']} {obligation['tradeId']}"
        if obligation["open"]:
            open_actual.append(
                {
                    "kind": obligation["kind"],
                    "direction": obligation["direction"],
                    "asset": obligation["asset"],
                    "remaining": obligation["remaining"],
                    "person": obligation["person"],
                    "tradeId": obligation["tradeId"],
                }
            )
    open_wanted = [dict(item) for item in scenario["expect"].get("obligations") or []]
    open_actual.sort(key=row_sort_key)
    open_wanted.sort(key=row_sort_key)
    if not same(open_actual, open_wanted):
        return "open semantic obligations differ from the independent aggregate list"
    intended_returns: dict[str, str] = {}
    intended_reversals: dict[str, str] = {}
    for step in scenario["steps"]:
        if step.get("expectRejected") or step.get("replayOf"):
            continue
        key = step.get("idempotencyKey")
        if not key:
            continue
        payload = step.get("payload") or {}
        etype = step.get("economicType")
        if etype in ("saleReturn", "purchaseReturn"):
            intended = fixture_ref_step(payload.get("originalEventId"))
            if not intended:
                return f"return {key} is missing the intended original delivery reference"
            intended_returns[key] = intended
        if etype == "adjustment" and payload.get("kind") == "journal_reversal":
            intended = fixture_ref_step(payload.get("reversesJournalId"))
            if not intended:
                return f"reversal {key} is missing the intended original journal reference"
            intended_reversals[key] = intended
    linked_returns: dict[str, str] = {}
    for link in document["links"]["returns"]:
        step = str(link["step"])
        original = str(link.get("originalStep") or "")
        if not original:
            return f"return {step} lost its original delivery reference"
        intended = intended_returns.get(step)
        if intended is None:
            return f"return {step} has no fixture-intended original reference"
        if original != intended:
            return f"return {step} links to {original} instead of intended {intended}"
        linked_returns[step] = original
    for link in document["links"]["reversals"]:
        step = str(link["step"])
        original = str(link.get("originalStep") or "")
        if not original:
            return f"reversal {step} lost its original journal reference"
        intended = intended_reversals.get(step)
        if intended is None:
            return f"reversal {step} has no fixture-intended original reference"
        if original != intended:
            return f"reversal {step} links to {original} instead of intended {intended}"
    if set(intended_returns) != set(linked_returns):
        return "return events and original-event links do not match"
    for journal in document["journals"]:
        debit = sum(int(line["debit"]) for line in journal["lines"])
        credit = sum(int(line["credit"]) for line in journal["lines"])
        if debit != credit:
            return f"journal {journal['step']} does not balance"
    return None


def rewrite_alias(value: Any, aliases: dict[str, str]) -> Any:
    if isinstance(value, str):
        return aliases.get(value, value)
    if isinstance(value, list):
        return [rewrite_alias(item, aliases) for item in value]
    if isinstance(value, dict):
        if set(value.keys()) == {"$ref"}:
            return value
        return {key: rewrite_alias(item, aliases) for key, item in value.items()}
    return value


def resolve_refs(value: Any, refs: dict[str, str]) -> Any:
    if isinstance(value, dict) and set(value.keys()) == {"$ref"}:
        ref = value["$ref"]
        if ref not in refs:
            raise AssertionError(f"missing fixture ref {ref}")
        return refs[ref]
    if isinstance(value, list):
        return [resolve_refs(item, refs) for item in value]
    if isinstance(value, dict):
        return {key: resolve_refs(item, refs) for key, item in value.items()}
    return value


def index_snapshot(snapshot: dict[str, Any]) -> dict[str, str]:
    refs: dict[str, str] = {}
    event_keys: dict[str, str] = {}
    for row in snapshot.get("events") or []:
        idem = row.get("idempotencyKey")
        if idem:
            refs[f"event:{idem}"] = row["id"]
            event_keys[row["id"]] = idem
    for row in snapshot.get("journals") or []:
        event_id = plain(row).get("eventId")
        idem = event_keys.get(event_id)
        if idem:
            refs[f"journal:{idem}"] = row["id"]
    for row in snapshot.get("obligations") or []:
        data = plain(row)
        trade = data.get("linkedTradeId") or ""
        kind = data.get("economicKind") or "executoryTrade"
        asset = data.get("assetIdentityKey")
        key = f"obl:{trade}:{kind}:{asset}"
        remaining = norm_qty(data.get("remainingQuantity") or "0")
        if remaining != "0" or key not in refs:
            refs[key] = row["id"]
    return refs


def alias_snapshot(snapshot: dict[str, Any], reverse: dict[str, str]) -> dict[str, Any]:
    cloned = json.loads(json.dumps(snapshot))

    def cashbox(value: Any) -> Any:
        if isinstance(value, str):
            return reverse.get(value, value)
        return value

    def role(value: Any) -> Any:
        if not isinstance(value, str):
            return value
        if value.startswith("cashbox:"):
            return "cashbox:" + reverse.get(value.split(":", 1)[1], value.split(":", 1)[1])
        if value.startswith("acct-cashbox-"):
            cashbox_id = value[len("acct-cashbox-") :]
            return "acct-cashbox-" + reverse.get(cashbox_id, cashbox_id)
        return value

    for row in cloned.get("movements") or []:
        data = row.get("data") or {}
        if "cashboxId" in data:
            data["cashboxId"] = cashbox(data["cashboxId"])
    for row in cloned.get("obligations") or []:
        data = row.get("data") or {}
        if "personId" in data:
            data["personId"] = cashbox(data["personId"])
    for row in cloned.get("journals") or []:
        for line in (row.get("data") or {}).get("lines") or []:
            if "cashboxId" in line:
                line["cashboxId"] = cashbox(line["cashboxId"])
            if "personId" in line:
                line["personId"] = cashbox(line["personId"])
            if "accountRole" in line:
                line["accountRole"] = role(line["accountRole"])
            if "accountId" in line:
                line["accountId"] = role(line["accountId"])
    return cloned


def snapshot_of(base_url: str, token: str, workspace_id: str) -> dict[str, Any]:
    status, body = _request(
        base_url,
        "GET",
        f"/api/zar/accounting/snapshot?workspaceId={workspace_id}",
        token=token,
    )
    if status != 200 or not isinstance(body, dict):
        raise RuntimeError(f"snapshot failed: {status} {body}")
    return body


def seed_workspace(
    base_url: str,
    token: str,
    user_id: str,
    workspace_id: str,
    aliases: dict[str, str],
    period_id: str,
) -> None:
    for fixture_id, actual in aliases.items():
        collection = "zar_cashboxes" if fixture_id.startswith("cashbox") else "zar_people"
        name = fixture_id
        status, body = _request(
            base_url,
            "POST",
            "/api/zar/write/upsert",
            token=token,
            body={
                "collection": collection,
                "id": actual,
                "workspaceId": workspace_id,
                "expectedRevision": 0,
                "idempotencyKey": f"seed-{actual}-e1c5parity",
                "data": {
                    "id": actual,
                    "displayName": name,
                    "name": name,
                    "archived": False,
                    "createdAt": "2026-08-01T00:00:00.000Z",
                    "updatedAt": "2026-08-01T00:00:00.000Z",
                    "createdBy": user_id,
                },
            },
        )
        if status != 200:
            raise RuntimeError(f"seed {actual} failed: {status} {body}")
    status, body = _request(
        base_url,
        "POST",
        "/api/zar/period/lock",
        token=token,
        body={
            "workspaceId": workspace_id,
            "id": period_id,
            "label": "e1-c5",
            "startsAt": PERIOD_START,
            "endsAt": PERIOD_END,
            "locked": False,
        },
    )
    if status != 200:
        raise RuntimeError(f"open period failed: {status} {body}")


def create_member(base_url: str, admin_token: str, email: str, password: str) -> tuple[str, str]:
    status, user = _request(
        base_url,
        "POST",
        "/api/collections/users/records",
        token=admin_token,
        body={
            "email": email,
            "password": password,
            "passwordConfirm": password,
            "verified": True,
        },
    )
    if status != 200 or not isinstance(user, dict) or not user.get("id"):
        raise RuntimeError(f"admin user create failed: HTTP {status} {user}")
    auth = None
    for attempt in range(6):
        status, auth = _request(
            base_url,
            "POST",
            "/api/collections/users/auth-with-password",
            body={"identity": email, "password": password},
        )
        if status == 200:
            break
        if status == 429:
            time.sleep(1 + attempt)
            continue
        break
    if status != 200 or not isinstance(auth, dict) or not auth.get("token"):
        raise RuntimeError(f"member auth failed: HTTP {status} {auth}")
    return str(user["id"]), str(auth["token"])


def bootstrap_member(
    base_url: str,
    admin_token: str,
    email: str,
    password: str,
    label: str,
) -> tuple[str, str, str]:
    user_id, token = create_member(base_url, admin_token, email, password)
    status, workspace = _request(
        base_url,
        "POST",
        "/api/zar/bootstrap/workspace",
        token=token,
        body={"displayName": label},
    )
    if status != 200 or not isinstance(workspace, dict):
        raise RuntimeError(f"bootstrap failed: {status} {workspace}")
    return user_id, token, str(workspace["workspaceId"])


def run(pocketbase: Path) -> int:
    spec = json.loads(FIXTURE.read_text(encoding="utf-8"))
    scenarios = spec["scenarios"]
    BUILD.mkdir(parents=True, exist_ok=True)
    (BUILD / "snapshots").mkdir(exist_ok=True)
    (BUILD / "semantics").mkdir(exist_ok=True)
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    results: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="titan-e1-c5-") as temp:
        temp_root = Path(temp)
        data_dir = temp_root / "pb_data"
        migrations_dir = temp_root / "pb_migrations"
        hooks_dir = temp_root / "pb_hooks"
        shutil.copytree(ROOT / "server" / "pb_migrations", migrations_dir)
        shutil.copytree(ROOT / "server" / "pb_hooks", hooks_dir)
        _migrate(pocketbase, data_dir, migrations_dir)
        (data_dir / "zar_accounting_foundation.enabled").write_text("1", encoding="utf-8")
        super_password = ensure_superuser(pocketbase, data_dir)
        log_path = temp_root / "pocketbase.log"
        child_env = os.environ.copy()
        child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
        with log_path.open("w", encoding="utf-8") as log:
            process = subprocess.Popen(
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
                stdout=log,
                stderr=subprocess.STDOUT,
                text=True,
                env=child_env,
            )
            try:
                _wait_for_health(base_url, process)
                admin_token = auth_superuser(base_url, super_password)
                _enable_foundation(base_url, admin_token)
                status, settings = _request(
                    base_url, "GET", "/api/settings", token=admin_token
                )
                if status != 200 or not isinstance(settings, dict):
                    raise RuntimeError(f"settings read failed: {status}")
                settings["rateLimits"] = {"enabled": False, "rules": []}
                status, patched = _request(
                    base_url,
                    "PATCH",
                    "/api/settings",
                    token=admin_token,
                    body=settings,
                )
                if status != 200:
                    raise RuntimeError(f"disable rate limits failed: {status} {patched}")
                suffix = secrets.token_hex(4)
                outsider_email = f"c5-out-{suffix}@example.test"
                outsider_password = f"Out-{suffix}-Aa1!"
                _, outsider_token = create_member(
                    base_url, admin_token, outsider_email, outsider_password
                )
                peer_email = f"c5-peer-{suffix}@example.test"
                peer_password = f"Peer-{suffix}-Aa1!"
                _, peer_token, peer_workspace = bootstrap_member(
                    base_url, admin_token, peer_email, peer_password, "E1-C5 peer"
                )
                steps = 0
                matched = 0
                for index, scenario in enumerate(scenarios):
                    scenario_id = scenario["id"]
                    email = f"c5-{index}-{suffix}@example.test"
                    password = f"C5-{suffix}-{index}-Aa1!"
                    user_id, token, workspace_id = bootstrap_member(
                        base_url, admin_token, email, password, f"E1-C5 {scenario_id}"
                    )
                    aliases = {
                        "cashbox-a": f"cba{index}",
                        "cashbox-b": f"cbb{index}",
                        "person-1": f"p1{index}",
                        "person-2": f"p2{index}",
                        "person-3": f"p3{index}",
                    }
                    reverse = {actual: fixture for fixture, actual in aliases.items()}
                    period_id = f"pc5{index}"
                    seed_workspace(
                        base_url, token, user_id, workspace_id, aliases, period_id
                    )
                    sent: dict[str, dict[str, Any]] = {}
                    refs: dict[str, str] = {}
                    error = None
                    rejected = 0
                    actual: dict[str, Any] = {}
                    aggregate_flag = False
                    semantic_flag = False
                    semantic_doc: dict[str, Any] = {}
                    expect = scenario["expect"]
                    try:
                        for step in scenario["steps"]:
                            steps += 1
                            before_snap = snapshot_of(base_url, token, workspace_id)
                            before = project(before_snap, expect, reverse)
                            if step.get("action") == "lockPeriod":
                                status, body = _request(
                                    base_url,
                                    "POST",
                                    "/api/zar/period/lock",
                                    token=token,
                                    body={
                                        "workspaceId": workspace_id,
                                        "id": period_id,
                                        "label": "e1-c5",
                                        "startsAt": PERIOD_START,
                                        "endsAt": PERIOD_END,
                                        "locked": True,
                                    },
                                )
                                if status != 200:
                                    raise AssertionError(f"lock failed: {status} {body}")
                                continue
                            auth = step.get("auth") or "member"
                            request_token = token
                            if step.get("replayOf"):
                                command = sent[step["replayOf"]]
                            else:
                                payload = resolve_refs(
                                    rewrite_alias(step["payload"], aliases),
                                    refs,
                                )
                                target_workspace = workspace_id
                                if auth == "crossWorkspace":
                                    target_workspace = peer_workspace
                                elif auth == "nonMember":
                                    request_token = outsider_token
                                command = {
                                    "workspaceId": target_workspace,
                                    "idempotencyKey": step["idempotencyKey"],
                                    "economicType": step["economicType"],
                                    "effectiveAt": step["effectiveAt"],
                                    "payload": payload,
                                }
                            peer_before = None
                            if auth == "crossWorkspace":
                                peer_before = durable_canonical(
                                    snapshot_of(base_url, peer_token, peer_workspace)
                                )
                            status, body = _request(
                                base_url,
                                "POST",
                                "/api/zar/accounting/post",
                                token=request_token,
                                body=command,
                            )
                            want_reject = bool(step.get("expectRejected"))
                            if want_reject:
                                if status < 400:
                                    raise AssertionError(
                                        f"expected rejection for {step.get('idempotencyKey')}: {status} {body}"
                                    )
                                category = observed_category(status, body)
                                wanted = intended_category(step)
                                if category != wanted:
                                    raise AssertionError(
                                        f"rejection category {category} != {wanted}: {status} {body}"
                                    )
                                after_snap = snapshot_of(base_url, token, workspace_id)
                                if durable_canonical(before_snap) != durable_canonical(after_snap):
                                    raise AssertionError(
                                        f"rejected command changed durable rows: {step.get('idempotencyKey')}"
                                    )
                                if auth == "crossWorkspace":
                                    peer_after = durable_canonical(
                                        snapshot_of(base_url, peer_token, peer_workspace)
                                    )
                                    if peer_before != peer_after:
                                        raise AssertionError(
                                            "rejected command changed the target workspace"
                                        )
                                rejected += 1
                                continue
                            if status != 200:
                                raise AssertionError(
                                    f"{step.get('idempotencyKey') or step.get('replayOf')} "
                                    f"HTTP {status} {body}"
                                )
                            if step.get("replayOf") and not (isinstance(body, dict) and body.get("replayed") is True):
                                raise AssertionError(f"replay was not idempotent: {body}")
                            if not step.get("replayOf"):
                                sent[step["idempotencyKey"]] = command
                            snap = snapshot_of(base_url, token, workspace_id)
                            refs = index_snapshot(snap)
                        final_snap = snapshot_of(base_url, token, workspace_id)
                        actual = project(final_snap, expect, reverse)
                        wanted = expected_projection(expect)
                        semantic_doc = semantic(final_snap, reverse)
                        invariant = semantic_invariant(semantic_doc, scenario)
                        if not same(actual, wanted):
                            error = f"projection mismatch\nactual={actual}\nexpect={wanted}"
                        elif invariant:
                            aggregate_flag = True
                            error = invariant
                        else:
                            aggregate_flag = True
                            semantic_flag = True
                            hydrated = alias_snapshot(final_snap, reverse)
                            (BUILD / "snapshots" / f"{scenario_id}.json").write_text(
                                json.dumps(hydrated),
                                encoding="utf-8",
                            )
                            (BUILD / "semantics" / f"{scenario_id}.json").write_text(
                                json.dumps(semantic_doc, ensure_ascii=False, indent=2),
                                encoding="utf-8",
                            )
                    except Exception as exc:  # noqa: BLE001 — scenario boundary
                        error = str(exc)
                        actual = {}
                    ok = error is None
                    if ok:
                        matched += 1
                    else:
                        print(f"FAIL {scenario_id}: {error}")
                    results.append(
                        {
                            "id": scenario_id,
                            "matched": ok,
                            "aggregateMatched": aggregate_flag,
                            "semanticMatched": semantic_flag,
                            "steps": len(scenario["steps"]),
                            "rejected": rejected,
                            "rejectionChecks": rejected if ok else 0,
                            "projection": actual if aggregate_flag else {},
                            "semantic": semantic_doc if semantic_flag else {},
                            "error": error,
                        }
                    )
                sync_note = "NOT EXECUTED"
                if os.environ.get("ZAR_C5_RUN_DART_SYNC") == "1":
                    sync_note = run_dart_sync(base_url, admin_token, suffix)
                cross_aggregate = None
                cross_semantic = None
                dart_path = BUILD / "dart-results.json"
                require_dart = os.environ.get("ZAR_C5_REQUIRE_DART_RESULTS") == "1"
                if dart_path.is_file():
                    dart = json.loads(dart_path.read_text(encoding="utf-8"))
                    dart_by_id = {item["id"]: item for item in dart["scenarios"]}
                    cross_aggregate = 0
                    cross_semantic = 0
                    for item in results:
                        dart_item = dart_by_id.get(item["id"]) or {}
                        if item["matched"] and same(item["projection"], dart_item.get("projection")):
                            cross_aggregate += 1
                        elif item["matched"]:
                            item["matched"] = False
                            item["error"] = "dart and pocketbase projections differ"
                            matched -= 1
                            print(f"FAIL cross aggregate {item['id']}")
                        if item["matched"] and same(item["semantic"], dart_item.get("semantic")):
                            cross_semantic += 1
                        elif item["matched"]:
                            item["matched"] = False
                            item["semanticMatched"] = False
                            item["error"] = "dart and pocketbase semantic records differ"
                            matched -= 1
                            print(f"FAIL cross semantic {item['id']}")
                elif require_dart:
                    print("FAIL dart projection file missing; cross-engine comparison not executed")
                    matched = -1
                aggregate_matched = sum(1 for item in results if item["aggregateMatched"])
                semantic_matched = sum(1 for item in results if item["semanticMatched"])
                rejection_checks = sum(int(item["rejectionChecks"]) for item in results)
                summary = {
                    "engine": "pocketbase",
                    "pbScenarios": len(scenarios),
                    "pbSteps": steps,
                    "pbMatched": matched,
                    "pbAggregate": aggregate_matched,
                    "pbSemantic": semantic_matched,
                    "crossAggregate": cross_aggregate,
                    "crossSemantic": cross_semantic,
                    "crossMatched": cross_aggregate,
                    "rejectionChecks": rejection_checks,
                    "sync": sync_note,
                    "policyBlocked": spec.get("policyBlocked"),
                    "scenarios": results,
                }
                (BUILD / "pb-results.json").write_text(
                    json.dumps(summary, ensure_ascii=False, indent=2),
                    encoding="utf-8",
                )
                print(
                    f"E1-C5 pbScenarios={len(scenarios)} pbSteps={steps} "
                    f"pbAggregate={aggregate_matched} pbSemantic={semantic_matched} "
                    f"crossAggregate={cross_aggregate} crossSemantic={cross_semantic} "
                    f"rejectionChecks={rejection_checks} pbMatched={matched} sync={sync_note}"
                )
                for item in spec.get("policyBlocked") or []:
                    print(f"BLOCKED {item['id']}: {item['disposition']}")
                return 0 if matched == len(scenarios) else 1
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
    return 1


def run_dart_sync(base_url: str, admin_token: str, suffix: str) -> str:
    email = f"c5-sync-{suffix}@example.test"
    password = f"Sync-{suffix}-Aa1!"
    user_id, token, workspace_id = bootstrap_member(
        base_url, admin_token, email, password, "E1-C5 sync"
    )
    aliases = {
        "cashbox-a": "cashbox-a",
        "cashbox-b": "cashbox-b",
        "person-1": "person-1",
        "person-2": "person-2",
        "person-3": "person-3",
    }
    seed_workspace(base_url, token, user_id, workspace_id, aliases, "pc5sync")
    lab = {
        "baseUrl": base_url,
        "token": token,
        "workspaceId": workspace_id,
        "userId": user_id,
        "periodId": "pc5sync",
        "startsAt": PERIOD_START,
        "endsAt": PERIOD_END,
    }
    lab_path = BUILD / "sync-lab.json"
    lab_path.write_text(json.dumps(lab), encoding="utf-8")
    env = os.environ.copy()
    env["ZAR_C5_SYNC_LAB"] = str(lab_path)
    command = "flutter test test/accounting/zar_e1_c5_sync_roundtrip_test.dart"
    completed = subprocess.run(
        command if os.name == "nt" else command.split(),
        cwd=str(ROOT),
        env=env,
        shell=os.name == "nt",
        check=False,
    )
    if completed.returncode != 0:
        raise RuntimeError(f"dart sync round trip failed: exit {completed.returncode}")
    return "PASS"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True)
    args = parser.parse_args()
    pocketbase = Path(args.pocketbase).resolve()
    if not pocketbase.is_file():
        raise SystemExit(f"PocketBase not found: {pocketbase}")
    ver = subprocess.run(
        [str(pocketbase), "--version"],
        check=False,
        capture_output=True,
        text=True,
    )
    print(f"PocketBase: {(ver.stdout or ver.stderr).strip()}")
    raise SystemExit(run(pocketbase))


if __name__ == "__main__":
    main()
