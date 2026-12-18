"""E2-B5.2: bounded unique-piece manufactured support on PocketBase (DEV only).

Proves:
- Fail-closed remains when manufactured DEV enablement is off.
- With trusted DEV enablement + authoritative catalog/snapshot seed, a
  complete unique-piece purchase agreement + receipt succeeds with SID layer.
- Unsupported SKU / openingInventory / custody / fractional delivery /
  caller-supplied catalog maps still reject.
- Legacy melted gold still accepts.

Shared industry configuration remains E3. This is not production authorization.
"""

from __future__ import annotations

import argparse
import json
import os
import secrets
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Any

from pocketbase_accounting_e1_c5_parity_test import durable_canonical, snapshot_of
from pocketbase_accounting_p2_1_test import (
    _enable_foundation,
    _free_port,
    _migrate,
    _post_acct,
    _request,
    _wait_for_health,
)
from pocketbase_test_users import auth_superuser, ensure_superuser, signup_public_member

ROOT = Path(__file__).resolve().parents[2]


def _enable_manufactured_dev(base_url: str, admin_token: str) -> None:
    status, settings = _request(base_url, "GET", "/api/settings", token=admin_token)
    if status != 200 or not isinstance(settings, dict):
        raise RuntimeError(f"settings read failed: {status} {settings}")
    meta = dict(settings.get("meta") or {})
    meta["zarManufacturedFinancialDevEnabled"] = True
    status, _ = _request(
        base_url,
        "PATCH",
        "/api/settings",
        body={"meta": meta},
        token=admin_token,
    )
    if status != 200:
        raise RuntimeError(f"enable manufactured DEV failed: HTTP {status}")


def _seed_cashbox(
    base_url: str, token: str, workspace_id: str, user_id: str, cid: str, suffix: str
) -> None:
    st, body = _request(
        base_url,
        "POST",
        "/api/zar/write/upsert",
        token=token,
        body={
            "collection": "zar_cashboxes",
            "id": cid,
            "workspaceId": workspace_id,
            "expectedRevision": 0,
            "idempotencyKey": f"seed-cb-{cid}-{suffix}",
            "data": {
                "id": cid,
                "name": cid,
                "archived": False,
                "createdAt": "2026-06-01T00:00:00.000Z",
                "updatedAt": "2026-06-01T00:00:00.000Z",
                "createdBy": user_id,
            },
        },
    )
    if st != 200:
        raise RuntimeError(f"seed cashbox {cid}: {st} {body}")


def _seed_person(
    base_url: str, token: str, workspace_id: str, user_id: str, pid: str, suffix: str
) -> None:
    st, body = _request(
        base_url,
        "POST",
        "/api/zar/write/upsert",
        token=token,
        body={
            "collection": "zar_people",
            "id": pid,
            "workspaceId": workspace_id,
            "expectedRevision": 0,
            "idempotencyKey": f"seed-p-{pid}-{suffix}",
            "data": {
                "id": pid,
                "displayName": pid,
                "archived": False,
                "createdAt": "2026-06-01T00:00:00.000Z",
                "updatedAt": "2026-06-01T00:00:00.000Z",
                "createdBy": user_id,
            },
        },
    )
    if st != 200:
        raise RuntimeError(f"seed person {pid}: {st} {body}")


def _assert_reject(
    base_url: str,
    token: str,
    workspace_id: str,
    *,
    name: str,
    economic_type: str,
    payload: dict[str, Any],
    suffix: str,
) -> None:
    before = durable_canonical(snapshot_of(base_url, token, workspace_id))
    st, body = _post_acct(
        base_url,
        token,
        workspace_id=workspace_id,
        key=f"b5-rej-{name}-{suffix}",
        economic_type=economic_type,
        payload=payload,
    )
    if st < 400:
        raise AssertionError(f"{name} expected reject HTTP>=400, got {st}: {body}")
    after = durable_canonical(snapshot_of(base_url, token, workspace_id))
    if after != before:
        raise AssertionError(f"{name} mutated snapshot after reject")
    print(f"REJECT {name} status={st}")


def _seed_catalog_snapshot(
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
    identity = f"mgold:piece:{piece_id}"
    # Matches Dart zarManufacturedSealedAttributeFingerprint field order.
    sealed_fp = "|".join(
        [
            identity,
            net,
            "750",
            "3.000",  # pure for N=4.000 F=750 → overridden below per piece
            "5.000",
            "1.000",
            "1",
            cashbox_id,
            "owned",
            "",
        ]
    )
    # Fixture A pA: N=4.000 F=750 → P=3.000
    pure = "3.000" if net == "4.000" else "4.500"
    gross = "5.000" if net == "4.000" else "7.500"
    stone = "1.000" if net == "4.000" else "1.500"
    sealed_fp = "|".join(
        [
            identity,
            net,
            "750",
            pure,
            gross,
            stone,
            "1",
            cashbox_id,
            "owned",
            "",
        ]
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
    print(f"SEED catalog+snapshot {piece_id}/{snapshot_id}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True, type=Path)
    args = parser.parse_args()
    pocketbase = args.pocketbase.resolve()

    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="titan-mgold-b5-") as temp:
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
        # Marker present but we also toggle meta — fail-closed phase clears meta.
        super_password = ensure_superuser(pocketbase, data_dir)

        def _serve(env_extra: dict[str, str] | None = None) -> subprocess.Popen:
            child_env = os.environ.copy()
            child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
            child_env["ZAR_ACCOUNTING_TEST_INJECT"] = "1"
            if env_extra:
                child_env.update(env_extra)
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
        try:
            _wait_for_health(base_url, proc)
            admin_token = auth_superuser(base_url, super_password)
            _enable_foundation(base_url, admin_token)

            suffix = secrets.token_hex(6)
            email = f"b5-{suffix}@example.test"
            password = f"B5mgold-{suffix}-Aa1!"
            user_id, token = signup_public_member(
                base_url, email=email, password=password
            )
            status, workspace = _request(
                base_url,
                "POST",
                "/api/zar/bootstrap/workspace",
                body={"displayName": "Manufactured B5 Support Lab"},
                token=token,
            )
            if status != 200:
                raise RuntimeError(f"bootstrap failed: {status} {workspace}")
            ws = str(workspace["workspaceId"])
            _seed_cashbox(base_url, token, ws, user_id, "main", suffix)
            _seed_person(base_url, token, ws, user_id, "sup-1", suffix)
            st_period, period_body = _request(
                base_url,
                "POST",
                "/api/zar/period/lock",
                token=token,
                body={
                    "workspaceId": ws,
                    "id": f"period-b5-{suffix}",
                    "label": "manufactured b5 open June",
                    "startsAt": "2026-06-01T00:00:00.000Z",
                    "endsAt": "2026-06-30T23:59:59.000Z",
                    "locked": False,
                },
            )
            if st_period != 200:
                raise RuntimeError(
                    f"seed open period failed: {st_period} {period_body}"
                )

            # --- Phase 1: DEV off → piece still fail-closed ---
            _assert_reject(
                base_url,
                token,
                ws,
                name="dev-off-piece",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:piece:pA",
                    "quantity": "4.000",
                    "amountToman": "12800000",
                    "tradeId": "L1-off",
                    "pricingSnapshotId": "snap-pa",
                },
                suffix=suffix,
            )

            # --- Phase 2: restart with trusted DEV env (not client payload) ---
            _stop(proc)
            (data_dir / "zar_manufactured_financial_dev.enabled").write_text(
                "1", encoding="utf-8"
            )
            proc = _serve({"ZAR_MANUFACTURED_FINANCIAL_DEV": "1"})
            _wait_for_health(base_url, proc)
            admin_token = auth_superuser(base_url, super_password)
            _enable_foundation(base_url, admin_token)
            _enable_manufactured_dev(base_url, admin_token)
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
            # Re-auth member after restart (token still valid for same DB).
            _seed_catalog_snapshot(
                base_url,
                token,
                ws,
                piece_id="pA",
                snapshot_id="snap-pa",
                net="4.000",
                consideration="12800000",
            )

            # Reject SKU even when enabled.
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
            # Reject openingInventory manufactured.
            _assert_reject(
                base_url,
                token,
                ws,
                name="opening-piece",
                economic_type="openingInventory",
                payload={
                    "cashboxId": "main",
                    "assetIdentityKey": "mgold:piece:pA",
                    "quantity": "4.000",
                    "carryingCostToman": "12800000",
                },
                suffix=suffix,
            )
            # Reject caller-supplied catalog maps.
            _assert_reject(
                base_url,
                token,
                ws,
                name="caller-catalog-map",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:piece:pA",
                    "quantity": "4.000",
                    "amountToman": "12800000",
                    "tradeId": "L1-caller",
                    "pricingSnapshotId": "snap-pa",
                    "catalogPiece": {"identityKey": "mgold:piece:pA"},
                },
                suffix=suffix,
            )
            # Reject missing snapshot id.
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
                    "amountToman": "12800000",
                    "tradeId": "L1-nosnap",
                },
                suffix=suffix,
            )

            # --- Positive: agreement + complete receipt (Fixture A/C lite) ---
            st, body = _post_acct(
                base_url,
                token,
                workspace_id=ws,
                key=f"b5-agree-pa-{suffix}",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "mgold:piece:pA",
                    "quantity": "4.000",
                    "amountToman": "12800000",
                    "tradeId": "L1",
                    "pricingSnapshotId": "snap-pa",
                },
            )
            if st != 200:
                raise AssertionError(f"agreement expected 200, got {st}: {body}")
            print(f"ACCEPT agreement-pA eventId={body.get('eventId')}")

            snap = snapshot_of(base_url, token, ws)
            asset_obl = None
            for row in snap.get("obligations") or []:
                data = row.get("data") or {}
                if (
                    data.get("assetIdentityKey") == "mgold:piece:pA"
                    and data.get("direction") == "receive"
                    and data.get("economicKind") == "executoryTrade"
                ):
                    asset_obl = row
                    break
            if not asset_obl:
                raise AssertionError("asset obligation for pA missing")
            obl_id = asset_obl["id"]
            obl_data = asset_obl.get("data") or {}
            if obl_data.get("intendedCashboxId") != "main":
                raise AssertionError(
                    f"intendedCashboxId missing/wrong: {obl_data}"
                )
            if obl_data.get("pricingSnapshotId") != "snap-pa":
                raise AssertionError(
                    f"pricingSnapshotId missing/wrong: {obl_data}"
                )

            # Fractional delivery reject.
            _assert_reject(
                base_url,
                token,
                ws,
                name="fractional-delivery",
                economic_type="delivery",
                payload={
                    "obligationId": obl_id,
                    "quantity": "2.000",
                    "cashboxId": "main",
                    "transferControl": True,
                },
                suffix=suffix,
            )
            # Custody reject.
            _assert_reject(
                base_url,
                token,
                ws,
                name="custody-delivery",
                economic_type="delivery",
                payload={
                    "obligationId": obl_id,
                    "quantity": "4.000",
                    "cashboxId": "main",
                    "transferControl": False,
                },
                suffix=suffix,
            )

            st, body = _post_acct(
                base_url,
                token,
                workspace_id=ws,
                key=f"b5-dlv-pa-{suffix}",
                economic_type="delivery",
                payload={
                    "obligationId": obl_id,
                    "quantity": "4.000",
                    "cashboxId": "main",
                    "transferControl": True,
                },
            )
            if st != 200:
                raise AssertionError(f"delivery expected 200, got {st}: {body}")
            print(f"ACCEPT delivery-pA eventId={body.get('eventId')}")

            snap2 = snapshot_of(base_url, token, ws)
            layers = [
                r
                for r in (snap2.get("costBasis") or [])
                if (r.get("data") or {}).get("assetIdentityKey") == "mgold:piece:pA"
                or r.get("assetIdentityKey") == "mgold:piece:pA"
            ]
            if not layers:
                raise AssertionError(
                    f"SID cost layer missing; snapshot keys={list(snap2.keys())}"
                )
            layer_data = layers[0].get("data") or layers[0]
            if layer_data.get("method") != "specific_identification":
                raise AssertionError(f"expected SID method, got {layer_data}")
            if str(layer_data.get("carryingCostToman")) != "12800000":
                raise AssertionError(
                    f"expected carrying 12800000, got {layer_data}"
                )
            if str(layer_data.get("remainingQuantity")) != "4.000":
                raise AssertionError(
                    f"expected remaining 4.000, got {layer_data}"
                )

            ap_open = [
                r
                for r in (snap2.get("obligations") or [])
                if (r.get("data") or {}).get("economicKind") == "recognizedPayable"
                and str((r.get("data") or {}).get("remainingQuantity")) == "12800000"
            ]
            if not ap_open:
                raise AssertionError("recognized AP 12800000 missing after receipt")

            # Legacy melted still works while manufactured DEV is on.
            st, body = _post_acct(
                base_url,
                token,
                workspace_id=ws,
                key=f"b5-legacy-gold-{suffix}",
                economic_type="tradeAgreement",
                payload={
                    "personId": "sup-1",
                    "side": "buy",
                    "assetIdentityKey": "gold:750",
                    "quantity": "1.000",
                    "amountToman": "1000000",
                    "tradeId": "L-legacy-b5",
                },
            )
            if st != 200:
                raise AssertionError(f"legacy gold expected 200, got {st}: {body}")
            print(f"ACCEPT legacy-gold eventId={body.get('eventId')}")

            print("PASS manufactured PocketBase B5.2 support")
        finally:
            _stop(proc)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
