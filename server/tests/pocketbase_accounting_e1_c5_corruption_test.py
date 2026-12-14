"""E1-C5 PocketBase corruption-injection durable rejection checks.

Injects inconsistent cost-layer / fulfilment / obligation history into a
disposable PocketBase 0.40.4 database, then posts authenticated accounting
commands. Proves rejection without durable mutation. This is not a recovery
or repair workflow.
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

from pocketbase_accounting_e1_c5_parity_test import (
    bootstrap_member,
    durable_canonical,
    seed_workspace,
    snapshot_of,
)
from pocketbase_accounting_p2_1_test import (
    _enable_foundation,
    _free_port,
    _migrate,
    _request,
    _wait_for_health,
)
from pocketbase_test_users import auth_superuser, ensure_superuser

ROOT = Path(__file__).resolve().parents[2]


def plain(row: dict[str, Any]) -> dict[str, Any]:
    data = row.get("data")
    if isinstance(data, str):
        data = json.loads(data)
    return data if isinstance(data, dict) else {}


def post_accounting(
    base_url: str,
    token: str,
    workspace_id: str,
    key: str,
    economic_type: str,
    payload: dict[str, Any],
    at: str,
) -> tuple[int, Any]:
    return _request(
        base_url,
        "POST",
        "/api/zar/accounting/post",
        token=token,
        body={
            "workspaceId": workspace_id,
            "idempotencyKey": key,
            "economicType": economic_type,
            "effectiveAt": at,
            "payload": payload,
        },
    )


def inject_corruption(
    base_url: str,
    token: str,
    body: dict[str, Any],
) -> None:
    """Lab-gated synthetic corruption. Not a repair path."""
    status, response = _request(
        base_url,
        "POST",
        "/api/zar/accounting/test/inject-corruption",
        token=token,
        body=body,
    )
    if status != 200:
        raise RuntimeError(f"inject-corruption failed: {status} {response}")


def assert_rejected_unchanged(
    *,
    label: str,
    before: str,
    status: int,
    body: Any,
    after: str,
) -> None:
    if status < 400:
        raise AssertionError(f"{label}: expected rejection, got {status} {body}")
    if before != after:
        raise AssertionError(f"{label}: durable records changed after rejection")


def seed_owned_inventory(
    base_url: str,
    token: str,
    workspace_id: str,
    aliases: dict[str, str],
) -> None:
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-open",
        "openingInventory",
        {
            "assetIdentityKey": "gold:750",
            "quantity": "100",
            "carryingCostToman": "1600000000",
            "cashboxId": aliases["cashbox-a"],
        },
        "2026-06-01T11:00:00.000Z",
    )
    if status != 200:
        raise RuntimeError(f"opening inventory failed: {status} {body}")


def seed_delivered_sale(
    base_url: str,
    token: str,
    workspace_id: str,
    aliases: dict[str, str],
) -> str:
    seed_owned_inventory(base_url, token, workspace_id, aliases)
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-agr",
        "tradeAgreement",
        {
            "personId": aliases["person-1"],
            "side": "sell",
            "assetIdentityKey": "gold:750",
            "quantity": "10",
            "amountToman": "100000000",
            "tradeId": "t-corr",
        },
        "2026-06-01T12:00:00.000Z",
    )
    if status != 200:
        raise RuntimeError(f"sale agreement failed: {status} {body}")
    snap = snapshot_of(base_url, token, workspace_id)
    obligation_id = None
    for row in snap.get("obligations") or []:
        data = plain(row)
        if data.get("assetIdentityKey") == "gold:750" and data.get("linkedTradeId") == "t-corr":
            obligation_id = row["id"]
            break
    if not obligation_id:
        raise RuntimeError("sale obligation missing")
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-dlv",
        "delivery",
        {
            "obligationId": obligation_id,
            "quantity": "10",
            "cashboxId": aliases["cashbox-a"],
        },
        "2026-06-01T13:00:00.000Z",
    )
    if status != 200:
        raise RuntimeError(f"sale delivery failed: {status} {body}")
    snap = snapshot_of(base_url, token, workspace_id)
    for row in snap.get("events") or []:
        if row.get("idempotencyKey") == "corr-dlv":
            return str(row["id"])
    raise RuntimeError("delivery event missing")


def case_inconsistent_cost_layer(
    base_url: str,
    token: str,
    admin_token: str,
    workspace_id: str,
    aliases: dict[str, str],
) -> None:
    seed_owned_inventory(base_url, token, workspace_id, aliases)
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-sale-agr",
        "tradeAgreement",
        {
            "personId": aliases["person-1"],
            "side": "sell",
            "assetIdentityKey": "gold:750",
            "quantity": "10",
            "amountToman": "100000000",
            "tradeId": "t-layer",
        },
        "2026-06-01T12:00:00.000Z",
    )
    if status != 200:
        raise RuntimeError(f"sale agreement failed: {status} {body}")
    snap = snapshot_of(base_url, token, workspace_id)
    obligation_id = None
    for row in snap.get("obligations") or []:
        data = plain(row)
        if data.get("linkedTradeId") == "t-layer" and data.get("assetIdentityKey") == "gold:750":
            obligation_id = row["id"]
            break
    if not obligation_id:
        raise RuntimeError("layer-case obligation missing")
    layer = None
    for row in snap.get("costBasis") or []:
        data = plain(row)
        asset = row.get("assetIdentityKey") or data.get("assetIdentityKey")
        if asset == "gold:750":
            layer = row
            break
    if not layer:
        raise RuntimeError("cost layer missing before corruption")
    data = plain(layer)
    inject_corruption(
        base_url,
        token,
        {
            "workspaceId": workspace_id,
            "kind": "costLayer",
            "assetIdentityKey": "gold:750",
            "remainingQuantity": "150",
            "carryingCostToman": "1600000000",
        },
    )
    before_snap = snapshot_of(base_url, token, workspace_id)
    before = durable_canonical(before_snap)
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-sale-dlv",
        "delivery",
        {
            "obligationId": obligation_id,
            "quantity": "10",
            "cashboxId": aliases["cashbox-a"],
        },
        "2026-06-01T13:00:00.000Z",
    )
    after = durable_canonical(snapshot_of(base_url, token, workspace_id))
    assert_rejected_unchanged(
        label="inconsistent cost-layer sale",
        before=before,
        status=status,
        body=body,
        after=after,
    )


def case_inconsistent_original_fulfilment(
    base_url: str,
    token: str,
    admin_token: str,
    workspace_id: str,
    aliases: dict[str, str],
) -> None:
    delivery_id = seed_delivered_sale(base_url, token, workspace_id, aliases)
    snap = snapshot_of(base_url, token, workspace_id)
    fulfilment = None
    for row in snap.get("fulfilments") or []:
        data = plain(row)
        if data.get("eventId") != delivery_id:
            continue
        obligation = next(
            (
                plain(item)
                for item in snap.get("obligations") or []
                if item.get("id") == data.get("obligationId")
            ),
            {},
        )
        if obligation.get("assetIdentityKey") == "gold:750":
            fulfilment = row
            break
    if not fulfilment:
        raise RuntimeError("original asset fulfilment missing")
    inject_corruption(
        base_url,
        token,
        {
            "workspaceId": workspace_id,
            "kind": "fulfilment",
            "fulfilmentId": str(fulfilment["id"]),
            "quantity": "3",
        },
    )
    before = durable_canonical(snapshot_of(base_url, token, workspace_id))
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-ret-fulfil",
        "saleReturn",
        {
            "personId": aliases["person-1"],
            "cashboxId": aliases["cashbox-a"],
            "quantity": "4",
            "originalEventId": delivery_id,
            "reason": "corruption injection inconsistent fulfilment",
        },
        "2026-06-15T12:00:00.000Z",
    )
    after = durable_canonical(snapshot_of(base_url, token, workspace_id))
    assert_rejected_unchanged(
        label="inconsistent original fulfilment return",
        before=before,
        status=status,
        body=body,
        after=after,
    )


def case_unexplained_obligation_history(
    base_url: str,
    token: str,
    admin_token: str,
    workspace_id: str,
    aliases: dict[str, str],
) -> None:
    delivery_id = seed_delivered_sale(base_url, token, workspace_id, aliases)
    snap = snapshot_of(base_url, token, workspace_id)
    asset_obligation = None
    for row in snap.get("obligations") or []:
        data = plain(row)
        if data.get("linkedTradeId") == "t-corr" and data.get("assetIdentityKey") == "gold:750":
            asset_obligation = row
            break
    if not asset_obligation:
        raise RuntimeError("asset obligation missing")
    inject_corruption(
        base_url,
        token,
        {
            "workspaceId": workspace_id,
            "kind": "obligation",
            "obligationId": str(asset_obligation["id"]),
            "remainingQuantity": "5",
        },
    )
    before = durable_canonical(snapshot_of(base_url, token, workspace_id))
    status, body = post_accounting(
        base_url,
        token,
        workspace_id,
        "corr-ret-hist",
        "saleReturn",
        {
            "personId": aliases["person-1"],
            "cashboxId": aliases["cashbox-a"],
            "quantity": "4",
            "originalEventId": delivery_id,
            "reason": "corruption injection unexplained history",
        },
        "2026-06-15T12:00:00.000Z",
    )
    after = durable_canonical(snapshot_of(base_url, token, workspace_id))
    assert_rejected_unchanged(
        label="unexplained obligation history return",
        before=before,
        status=status,
        body=body,
        after=after,
    )


def run(pocketbase: Path) -> int:
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    cases = (
        ("inconsistent-cost-layer-sale", case_inconsistent_cost_layer),
        ("inconsistent-original-fulfilment-return", case_inconsistent_original_fulfilment),
        ("unexplained-obligation-history-return", case_unexplained_obligation_history),
    )
    passed = 0
    with tempfile.TemporaryDirectory(prefix="titan-e1-c5-corr-") as temp:
        temp_root = Path(temp)
        data_dir = temp_root / "pb_data"
        migrations_dir = temp_root / "pb_migrations"
        hooks_dir = temp_root / "pb_hooks"
        shutil.copytree(ROOT / "server" / "pb_migrations", migrations_dir)
        shutil.copytree(ROOT / "server" / "pb_hooks", hooks_dir)
        _migrate(pocketbase, data_dir, migrations_dir)
        (data_dir / "zar_accounting_foundation.enabled").write_text("1", encoding="utf-8")
        (data_dir / "zar_accounting_test_inject.enabled").write_text("1", encoding="utf-8")
        super_password = ensure_superuser(pocketbase, data_dir)
        log_path = temp_root / "pocketbase.log"
        child_env = os.environ.copy()
        child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
        child_env["ZAR_ACCOUNTING_TEST_INJECT"] = "1"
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
                for index, (name, fn) in enumerate(cases):
                    email = f"c5-corr-{index}-{suffix}@example.test"
                    password = f"Corr-{suffix}-{index}-Aa1!"
                    user_id, token, workspace_id = bootstrap_member(
                        base_url, admin_token, email, password, f"E1-C5 corr {name}"
                    )
                    aliases = {
                        "cashbox-a": f"cca{index}",
                        "cashbox-b": f"ccb{index}",
                        "person-1": f"cp1{index}",
                        "person-2": f"cp2{index}",
                        "person-3": f"cp3{index}",
                    }
                    seed_workspace(
                        base_url,
                        token,
                        user_id,
                        workspace_id,
                        aliases,
                        f"pcorr{index}",
                    )
                    try:
                        fn(base_url, token, admin_token, workspace_id, aliases)
                        print(f"PASS CORRUPTION-INJECTION {name}")
                        passed += 1
                    except Exception as exc:  # noqa: BLE001 — case boundary
                        print(f"FAIL CORRUPTION-INJECTION {name}: {exc}")
                print(
                    f"E1-C5 serverCorruptionInjectionCases={passed}/{len(cases)}"
                )
                return 0 if passed == len(cases) else 1
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
    return 1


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
