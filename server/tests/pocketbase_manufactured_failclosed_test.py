"""E2-B3/B5: manufactured financial commands must fail closed on PocketBase.

Proves unsupported mgold / manufactured assetType commands are rejected and are
not coerced into melted gold:fineness identities. Existing C5 parity is not
manufactured parity. No B5 implementation.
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
        key=f"mgold-{name}-{suffix}",
        economic_type=economic_type,
        payload=payload,
    )
    if st < 400:
        raise AssertionError(
            f"{name} expected fail-closed HTTP>=400, got {st}: {body}"
        )
    # Must not look like a successful accounting acknowledgement.
    if isinstance(body, dict) and body.get("eventId") and st < 400:
        raise AssertionError(f"{name} returned event acknowledgement: {body}")
    text = json.dumps(body, ensure_ascii=False).lower()
    compact = text.replace(" ", "")
    if "gold:mgold" in compact:
        raise AssertionError(f"{name} leaked melted coercion in response: {body}")
    after = durable_canonical(snapshot_of(base_url, token, workspace_id))
    if after != before:
        raise AssertionError(
            f"{name} mutated server financial snapshot after reject"
        )
    print(f"REJECT {name} status={st}")


def _assert_accept(
    base_url: str,
    token: str,
    workspace_id: str,
    *,
    name: str,
    economic_type: str,
    payload: dict[str, Any],
    suffix: str,
) -> None:
    st, body = _post_acct(
        base_url,
        token,
        workspace_id=workspace_id,
        key=f"legacy-ok-{name}-{suffix}",
        economic_type=economic_type,
        payload=payload,
    )
    if st != 200:
        raise AssertionError(f"{name} expected accept HTTP 200, got {st}: {body}")
    if not isinstance(body, dict) or not body.get("eventId"):
        raise AssertionError(f"{name} missing event acknowledgement: {body}")
    print(f"ACCEPT {name} status={st}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True, type=Path)
    args = parser.parse_args()
    pocketbase = args.pocketbase.resolve()

    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="titan-mgold-fail-") as temp:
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
        super_password = ensure_superuser(pocketbase, data_dir)

        with log_path.open("w", encoding="utf-8") as log:
            child_env = os.environ.copy()
            child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
            child_env["ZAR_ACCOUNTING_TEST_INJECT"] = "1"
            proc = subprocess.Popen(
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
                _wait_for_health(base_url, proc)
                admin_token = auth_superuser(base_url, super_password)
                _enable_foundation(base_url, admin_token)

                suffix = secrets.token_hex(6)
                email = f"mgold-{suffix}@example.test"
                password = f"Mgold-{suffix}-Aa1!"
                user_id, token = signup_public_member(
                    base_url, email=email, password=password
                )
                status, workspace = _request(
                    base_url,
                    "POST",
                    "/api/zar/bootstrap/workspace",
                    body={"displayName": "Manufactured Fail Closed Lab"},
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
                        "id": f"period-mgold-{suffix}",
                        "label": "manufactured fail-closed open June",
                        "startsAt": "2026-06-01T00:00:00.000Z",
                        "endsAt": "2026-06-30T23:59:59.000Z",
                        "locked": False,
                    },
                )
                if st_period != 200:
                    raise RuntimeError(
                        f"seed open period failed: {st_period} {period_body}"
                    )

                # Authoritative snapshot must succeed (fail the test otherwise).
                baseline = snapshot_of(base_url, token, ws)
                if not isinstance(baseline, dict):
                    raise RuntimeError("authoritative accounting snapshot missing")

                deny_cases: list[tuple[str, str, dict[str, Any]]] = [
                    (
                        "1-mgold-piece-key",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "assetIdentityKey": "mgold:piece:pA",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L-mg-piece",
                        },
                    ),
                    (
                        "2-mgold-sku-key",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "assetIdentityKey": "mgold:sku:sku1",
                            "quantity": "2",
                            "amountToman": "1000",
                            "tradeId": "L-mg-sku",
                        },
                    ),
                    (
                        "3-fineness-mgold-fallback",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "fineness": "mgold:piece:pA",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L-mg-fine",
                        },
                    ),
                    (
                        "4-assetType-manufacturedGold-legacy-key",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "assetType": "manufacturedGold",
                            "assetIdentityKey": "gold:750",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L-mg-type-key",
                        },
                    ),
                    (
                        "5-assetType-manufactured-numeric-fineness",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "assetType": "manufactured",
                            "fineness": "750",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L-mg-type-fine",
                        },
                    ),
                    (
                        "6-assetType-mgold-legacy-key",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "assetType": "mgold",
                            "assetIdentityKey": "gold:750",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L-mgold-alias",
                        },
                    ),
                    (
                        "7a-opening-mgold-piece",
                        "openingInventory",
                        {
                            "cashboxId": "main",
                            "assetIdentityKey": "mgold:piece:pA",
                            "quantity": "4",
                            "carryingCostToman": "12800000",
                        },
                    ),
                    (
                        "7b-opening-assetType-manufacturedGold",
                        "openingInventory",
                        {
                            "cashboxId": "main",
                            "assetType": "manufacturedGold",
                            "fineness": "750",
                            "quantity": "4",
                            "carryingCostToman": "12800000",
                        },
                    ),
                    (
                        "7c-opening-assetType-mgold-legacy-key",
                        "openingInventory",
                        {
                            "cashboxId": "main",
                            "assetType": "mgold",
                            "assetIdentityKey": "gold:750",
                            "quantity": "4",
                            "carryingCostToman": "12800000",
                        },
                    ),
                ]

                for name, economic_type, payload in deny_cases:
                    _assert_reject(
                        base_url,
                        token,
                        ws,
                        name=name,
                        economic_type=economic_type,
                        payload=payload,
                        suffix=suffix,
                    )

                # 8. Valid equivalent legacy commands remain accepted.
                _assert_accept(
                    base_url,
                    token,
                    ws,
                    name="legacy-gold-trade",
                    economic_type="tradeAgreement",
                    payload={
                        "personId": "sup-1",
                        "side": "buy",
                        "assetIdentityKey": "gold:750",
                        "quantity": "1.000",
                        "amountToman": "1000000",
                        "tradeId": "L-legacy-ok",
                    },
                    suffix=suffix,
                )
                _assert_accept(
                    base_url,
                    token,
                    ws,
                    name="legacy-opening-gold",
                    economic_type="openingInventory",
                    payload={
                        "cashboxId": "main",
                        "assetIdentityKey": "gold:750",
                        "quantity": "2.000",
                        "carryingCostToman": "2000000",
                    },
                    suffix=suffix,
                )

                # Hard assertion via authoritative collection name as well.
                st, listed = _request(
                    base_url,
                    "GET",
                    f"/api/collections/zar_accounting_obligations/records"
                    f"?filter=(workspace='{ws}')&perPage=200",
                    token=token,
                )
                if st != 200 or not isinstance(listed, dict):
                    raise AssertionError(
                        f"zar_accounting_obligations list failed: {st} {listed}"
                    )
                for row in listed.get("items") or []:
                    blob = json.dumps(row, ensure_ascii=False)
                    if "mgold:" in blob:
                        raise AssertionError(
                            f"manufactured obligation persisted after reject: {blob}"
                        )

                print("PASS manufactured PocketBase fail-closed")
            finally:
                proc.terminate()
                try:
                    proc.wait(timeout=15)
                except Exception:
                    proc.kill()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
