"""E2-B5.4 — manufactured PocketBase aggregate parity (DEV scope only).

Independent expected literals from the E2-B design contract. This suite does
not install or claim a shared E2-A industry configuration (that remains E3).

Lite A–D: buy + receive pA 12,800,000 and pB 19,200,000.
Manufactured SID carrying sum 32,000,000, method specific_identification.

Fixture M: sell both collected.
Revenue 35,000,000 and COGS 32,000,000 from journal roles.
Manufactured carrying 0.
"""

from __future__ import annotations

import argparse
import os
import secrets
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Any

from pocketbase_accounting_e1_c5_parity_test import snapshot_of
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
from pocketbase_test_users import auth_superuser, ensure_superuser, signup_public_member

ROOT = Path(__file__).resolve().parents[2]

# Design literals — not copied from a prior engine response.
PA_COST = 12_800_000
PB_COST = 19_200_000
MFG_CARRY = 32_000_000
REV_M = 35_000_000
COGS_M = 32_000_000
SELL_A = 15_000_000
SELL_B = 20_000_000


def _plain(row: dict[str, Any]) -> dict[str, Any]:
    data = row.get("data")
    if isinstance(data, dict):
        return data
    return row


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


def _open_obligation_id(
    snap: dict[str, Any],
    *,
    asset_key: str,
    direction: str,
    kind: str,
) -> str:
    for row in snap.get("obligations") or []:
        data = _plain(row)
        if str(data.get("assetIdentityKey") or "") != asset_key:
            continue
        if str(data.get("direction") or "") != direction:
            continue
        if str(data.get("economicKind") or "") != kind:
            continue
        remaining = str(data.get("remainingQuantity") or "0")
        if remaining in ("0", "0.000"):
            continue
        oid = row.get("id") or data.get("obligationId") or data.get("id")
        if not oid:
            continue
        return str(oid)
    raise AssertionError(
        f"open obligation missing asset={asset_key} dir={direction} kind={kind}"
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
        try:
            _wait_for_health(base_url, proc)
            admin_token = auth_superuser(base_url, super_password)
            _enable_foundation(base_url, admin_token)
            _enable_manufactured_dev(base_url, admin_token)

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
                effective_at="2026-06-02T10:00:00.000Z",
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
                effective_at="2026-06-02T10:05:00.000Z",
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
                effective_at="2026-06-02T11:00:00.000Z",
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
                effective_at="2026-06-02T11:05:00.000Z",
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
            print(f"AGGREGATE receive carrying={carrying} method=specific_identification")

            def _sell(
                piece: str,
                trade: str,
                amount: int,
                snap_id: str,
                qty: str,
                agree_at: str,
                deliver_at: str,
                collect_at: str,
            ) -> None:
                _post_ok(
                    base_url,
                    token,
                    ws,
                    key=f"b5p-sell-{trade}-{suffix}",
                    economic_type="tradeAgreement",
                    payload={
                        "personId": "cust-1",
                        "side": "sell",
                        "assetIdentityKey": f"mgold:piece:{piece}",
                        "quantity": qty,
                        "amountToman": str(amount),
                        "tradeId": trade,
                        "pricingSnapshotId": snap_id,
                    },
                    effective_at=agree_at,
                )
                current = snapshot_of(base_url, token, ws)
                deliver_id = _open_obligation_id(
                    current,
                    asset_key=f"mgold:piece:{piece}",
                    direction="deliver",
                    kind="executoryTrade",
                )
                _post_ok(
                    base_url,
                    token,
                    ws,
                    key=f"b5p-dlv-{trade}-{suffix}",
                    economic_type="delivery",
                    payload={
                        "obligationId": deliver_id,
                        "quantity": qty,
                        "cashboxId": "main",
                        "transferControl": True,
                    },
                    effective_at=deliver_at,
                )
                current = snapshot_of(base_url, token, ws)
                ar_id = _open_obligation_id(
                    current,
                    asset_key="currency:TOMAN",
                    direction="receive",
                    kind="recognizedReceivable",
                )
                _post_ok(
                    base_url,
                    token,
                    ws,
                    key=f"b5p-col-{trade}-{suffix}",
                    economic_type="collection",
                    payload={
                        "personId": "cust-1",
                        "cashboxId": "main",
                        "amountToman": str(amount),
                        "obligationId": ar_id,
                    },
                    effective_at=collect_at,
                )

            _sell(
                "pA",
                "SELL-A",
                SELL_A,
                "snap-pa",
                "4.000",
                "2026-06-03T10:00:00.000Z",
                "2026-06-03T10:10:00.000Z",
                "2026-06-03T10:20:00.000Z",
            )
            _sell(
                "pB",
                "SELL-B",
                SELL_B,
                "snap-pb",
                "6.000",
                "2026-06-03T12:00:00.000Z",
                "2026-06-03T12:10:00.000Z",
                "2026-06-03T12:20:00.000Z",
            )

            snap = snapshot_of(base_url, token, ws)
            revenue, cogs = _role_amounts(snap)
            if revenue != REV_M:
                raise AssertionError(f"expected revenue {REV_M}, got {revenue}")
            if cogs != COGS_M:
                raise AssertionError(f"expected COGS {COGS_M}, got {cogs}")
            remaining = _carrying_sum(_manufactured_layers(snap))
            if remaining != 0:
                raise AssertionError(
                    f"expected manufactured carrying 0 after M, got {remaining} "
                    f"layers={_manufactured_layers(snap)}"
                )
            print(
                f"AGGREGATE sale revenue={revenue} cogs={cogs} manufactured_carrying={remaining}"
            )
            if rejects < 2:
                raise AssertionError(f"expected at least 2 fail-closed rejects, got {rejects}")
            print(
                "PASS manufactured PocketBase B5.4 parity "
                f"rejects={rejects} aggregates=2 "
                f"sid_carrying={MFG_CARRY} revenue={REV_M} cogs={COGS_M} "
                "manufactured_carrying_after_sales=0"
            )
        finally:
            _stop(proc)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
