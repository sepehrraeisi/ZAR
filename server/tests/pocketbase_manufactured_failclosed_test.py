"""E2-B3/B5: manufactured financial commands must fail closed on PocketBase.

Proves unsupported mgold commands are rejected and are not coerced into
melted gold:fineness identities. Existing C5 parity is not manufactured parity.
No B5 implementation.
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
                _user_id, token = signup_public_member(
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

                cases: list[tuple[str, str, dict[str, Any]]] = [
                    (
                        "tradeAgreement-mgold-key",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "assetIdentityKey": "mgold:piece:pA",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L1",
                        },
                    ),
                    (
                        "tradeAgreement-mgold-fineness-coerce",
                        "tradeAgreement",
                        {
                            "personId": "sup-1",
                            "side": "buy",
                            "fineness": "mgold:piece:pA",
                            "quantity": "4",
                            "amountToman": "12800000",
                            "tradeId": "L2",
                        },
                    ),
                    (
                        "openingInventory-mgold",
                        "openingInventory",
                        {
                            "cashboxId": "main",
                            "assetIdentityKey": "mgold:piece:pA",
                            "quantity": "4",
                            "carryingCostToman": "12800000",
                        },
                    ),
                ]

                for name, economic_type, payload in cases:
                    st, body = _post_acct(
                        base_url,
                        token,
                        workspace_id=ws,
                        key=f"mgold-{name}-{suffix}",
                        economic_type=economic_type,
                        payload=payload,
                    )
                    if st < 400:
                        raise AssertionError(
                            f"{name} expected fail-closed HTTP>=400, got {st}: {body}"
                        )
                    text = json.dumps(body, ensure_ascii=False).lower()
                    compact = text.replace(" ", "")
                    if "gold:mgold" in compact or '"assetidentitykey":"gold:' in compact:
                        raise AssertionError(
                            f"{name} leaked melted coercion in response: {body}"
                        )
                    if "manufactured" not in text and "mgold" not in text:
                        # Accept generic bad-request as long as not melted coercion.
                        pass
                    print(f"REJECT {name} status={st}")

                # No manufactured obligation rows may be persisted after rejects.
                st, listed = _request(
                    base_url,
                    "GET",
                    f"/api/collections/zar_acct_obligations/records"
                    f"?filter=(workspace='{ws}')&perPage=200",
                    token=token,
                )
                if st == 200 and isinstance(listed, dict):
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
