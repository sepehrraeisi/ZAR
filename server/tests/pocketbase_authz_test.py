"""PocketBase authorization smoke tests using only the Python standard library.

The test starts a disposable PocketBase instance, applies the repository's real
migrations, and exercises the HTTP API as anonymous and normal member clients.
It never contacts production and never uses production data.
"""

from __future__ import annotations

import argparse
import json
import secrets
import shutil
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

from pocketbase_test_users import ensure_superuser, signup_public_member


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
        listener.bind(("127.0.0.1", 0))
        return int(listener.getsockname()[1])


def _request(
    base_url: str,
    method: str,
    path: str,
    *,
    body: dict[str, Any] | None = None,
    token: str | None = None,
) -> tuple[int, Any]:
    payload = None if body is None else json.dumps(body).encode("utf-8")
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = token
    request = urllib.request.Request(
        f"{base_url}{path}",
        data=payload,
        headers=headers,
        method=method,
    )
    try:
        with urllib.request.urlopen(request, timeout=10) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as error:
        raw = error.read()
        try:
            decoded = json.loads(raw) if raw else None
        except json.JSONDecodeError:
            decoded = raw.decode("utf-8", errors="replace")
        return error.code, decoded


def _expect(label: str, actual: int, expected: int) -> None:
    if actual != expected:
        raise AssertionError(f"{label}: expected HTTP {expected}, got {actual}")
    print(f"PASS {label}: HTTP {actual}")


def _wait_for_health(base_url: str, process: subprocess.Popen[Any]) -> None:
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError(
                f"PocketBase exited before becoming healthy (exit {process.returncode})"
            )
        try:
            status, _ = _request(base_url, "GET", "/api/health")
            if status == 200:
                return
        except urllib.error.URLError:
            pass
        time.sleep(0.2)
    raise TimeoutError("PocketBase did not become healthy within 30 seconds")


def _migrate(
    pocketbase: Path,
    data_dir: Path,
    migrations_dir: Path,
    *arguments: str,
) -> None:
    result = subprocess.run(
        [
            str(pocketbase),
            "migrate",
            *arguments,
            f"--dir={data_dir}",
            f"--migrationsDir={migrations_dir}",
        ],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise RuntimeError(
            f"PocketBase migrate {' '.join(arguments)} failed:\n"
            f"{result.stdout}{result.stderr}"
        )
    print(f"PASS migration {' '.join(arguments)}")


def run(pocketbase: Path) -> None:
    if not pocketbase.is_file():
        raise FileNotFoundError(f"PocketBase binary not found: {pocketbase}")

    repository_root = Path(__file__).resolve().parents[2]
    source_migrations = repository_root / "server" / "pb_migrations"
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"

    with tempfile.TemporaryDirectory(
        prefix="zar-pocketbase-authz-",
        ignore_cleanup_errors=True,
    ) as temp:
        temp_root = Path(temp)
        data_dir = temp_root / "pb_data"
        migrations_dir = temp_root / "pb_migrations"
        hooks_dir = temp_root / "pb_hooks"
        log_path = temp_root / "pocketbase.log"
        shutil.copytree(source_migrations, migrations_dir)
        shutil.copytree(repository_root / "server" / "pb_hooks", hooks_dir)

        _migrate(pocketbase, data_dir, migrations_dir, "up")
        _migrate(pocketbase, data_dir, migrations_dir, "down", "2")
        _migrate(pocketbase, data_dir, migrations_dir, "up")
        ensure_superuser(pocketbase, data_dir)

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
                cwd=repository_root,
                stdout=log,
                stderr=subprocess.STDOUT,
                text=True,
            )
            try:
                _wait_for_health(base_url, process)

                suffix = secrets.token_hex(8)
                email = f"authz-{suffix}@example.test"
                password = f"Staging-{suffix}-Aa1!"

                user_id, token = signup_public_member(
                    base_url,
                    email=email,
                    password=password,
                )
                print("PASS public signup + authentication: HTTP 200")

                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/collections/zar_workspaces/records",
                    body={"displayName": "Authorization test", "members": [user_id]},
                    token=token,
                )
                _expect("member workspace Record API create denied", status, 403)

                status, workspace = _request(
                    base_url,
                    "POST",
                    "/api/zar/bootstrap/workspace",
                    body={"displayName": "Authorization test"},
                    token=token,
                )
                _expect("member workspace bootstrap", status, 200)
                workspace_id = str(workspace["workspaceId"])
                record_path = (
                    f"/api/collections/zar_workspaces/records/{workspace_id}"
                )

                status, _ = _request(base_url, "GET", record_path, token=token)
                _expect("member workspace view", status, 200)

                status, _ = _request(
                    base_url,
                    "PATCH",
                    record_path,
                    body={"displayName": "Authorization test updated"},
                    token=token,
                )
                _expect("member workspace update", status, 200)

                status, _ = _request(
                    base_url,
                    "PATCH",
                    record_path,
                    body={"members": []},
                    token=token,
                )
                _expect("workspace membership mutation denied", status, 404)

                status, workspace_after_denial = _request(
                    base_url,
                    "GET",
                    record_path,
                    token=token,
                )
                _expect("workspace survives denied membership mutation", status, 200)
                if workspace_after_denial["members"] != [user_id]:
                    raise AssertionError("denied membership mutation changed members")

                status, _ = _request(base_url, "DELETE", record_path)
                _expect("anonymous workspace delete denied", status, 403)

                status, _ = _request(
                    base_url,
                    "DELETE",
                    record_path,
                    token=token,
                )
                _expect("member workspace delete denied", status, 403)

                status, _ = _request(base_url, "GET", record_path, token=token)
                _expect("workspace survives denied deletes", status, 200)

                cash_id = "cash00000000001"
                cash_path = f"/api/collections/zar_cash_entries/records/{cash_id}"
                cash_amount = {
                    "assetType": "currency",
                    "currency": {
                        "code": "TOMAN",
                        "minorUnits": 1000,
                        "minorUnitScale": 0,
                    },
                }
                cash_data = {
                    "id": cash_id,
                    "businessId": workspace_id,
                    "cashboxId": "cashbox-main",
                    "kind": "contribution",
                    "direction": "receive",
                    "amount": cash_amount,
                    "occurredAt": "2026-01-01T00:00:00.000Z",
                    "note": "Authorization test contribution",
                    "dealId": None,
                    "reversesId": None,
                    "countedQuantity": None,
                    "expectedQuantity": None,
                }
                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/collections/zar_cash_entries/records",
                    body={
                        "id": cash_id,
                        "workspace": workspace_id,
                        "data": cash_data,
                    },
                    token=token,
                )
                _expect("member cash entry Record API create denied", status, 403)

                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/cash/append",
                    body={
                        "workspaceId": workspace_id,
                        "id": cash_id,
                        "idempotencyKey": secrets.token_hex(16),
                        "data": cash_data,
                    },
                    token=token,
                )
                _expect("member cash entry create", status, 200)

                status, _ = _request(
                    base_url,
                    "PATCH",
                    cash_path,
                    body={"data": {"note": "Forbidden rewrite"}},
                    token=token,
                )
                _expect("member cash entry update denied", status, 403)

                status, _ = _request(base_url, "DELETE", cash_path)
                _expect("anonymous cash entry delete denied", status, 403)

                status, _ = _request(
                    base_url,
                    "DELETE",
                    cash_path,
                    token=token,
                )
                _expect("member cash entry delete denied", status, 403)

                status, _ = _request(base_url, "GET", cash_path, token=token)
                _expect("cash entry survives denied mutations", status, 200)

                reversal_id = "cash00000000002"
                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/cash/append",
                    body={
                        "workspaceId": workspace_id,
                        "id": reversal_id,
                        "idempotencyKey": secrets.token_hex(16),
                        "data": {
                            "id": reversal_id,
                            "businessId": workspace_id,
                            "cashboxId": "cashbox-main",
                            "kind": "reversal",
                            "direction": "deliver",
                            "amount": cash_amount,
                            "occurredAt": "2026-01-02T00:00:00.000Z",
                            "note": "Authorization test reversal",
                            "dealId": None,
                            "reversesId": cash_id,
                            "countedQuantity": None,
                            "expectedQuantity": None,
                        },
                    },
                    token=token,
                )
                _expect("member reversal create remains allowed", status, 200)

                invitee_suffix = secrets.token_hex(8)
                invitee_email = f"invite-{invitee_suffix}@example.test"
                invitee_password = f"Staging-{invitee_suffix}-Bb2!"
                invitee_id, _ = signup_public_member(
                    base_url,
                    email=invitee_email,
                    password=invitee_password,
                )

                status, list_body = _request(
                    base_url,
                    "GET",
                    f"/api/zar/workspace/members/list?workspaceId={workspace_id}",
                    token=token,
                )
                _expect("owner list members", status, 200)
                if not list_body.get("actorIsOwner"):
                    raise AssertionError("bootstrap user should be workspace owner")
                owner_epoch = int(list_body["epoch"])

                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/workspace/members/add",
                    body={
                        "workspaceId": workspace_id,
                        "email": invitee_email,
                        "expectedEpoch": owner_epoch,
                        "idempotencyKey": secrets.token_hex(16),
                    },
                    token=token,
                )
                _expect("owner add member", status, 200)

                status, list_after = _request(
                    base_url,
                    "GET",
                    f"/api/zar/workspace/members/list?workspaceId={workspace_id}",
                    token=token,
                )
                _expect("owner list members after add", status, 200)
                member_ids = [
                    row["userId"] for row in list_after.get("members", [])
                ]
                if invitee_id not in member_ids:
                    raise AssertionError("invitee missing after add")

                status, invitee_auth = _request(
                    base_url,
                    "POST",
                    "/api/collections/users/auth-with-password",
                    body={"identity": invitee_email, "password": invitee_password},
                )
                _expect("invitee authentication", status, 200)
                invitee_token = invitee_auth["token"]

                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/workspace/members/add",
                    body={
                        "workspaceId": workspace_id,
                        "email": email,
                        "expectedEpoch": int(list_after["epoch"]),
                        "idempotencyKey": secrets.token_hex(16),
                    },
                    token=invitee_token,
                )
                _expect("non-owner add denied", status, 403)

                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/workspace/members/remove",
                    body={
                        "workspaceId": workspace_id,
                        "userId": user_id,
                        "expectedEpoch": int(list_after["epoch"]),
                        "idempotencyKey": secrets.token_hex(16),
                    },
                    token=token,
                )
                _expect("remove last owner denied", status, 403)

                status, fresh_list = _request(
                    base_url,
                    "GET",
                    f"/api/zar/workspace/members/list?workspaceId={workspace_id}",
                    token=token,
                )
                _expect("list after denied owner removal", status, 200)
                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/workspace/members/remove",
                    body={
                        "workspaceId": workspace_id,
                        "userId": invitee_id,
                        "expectedEpoch": int(fresh_list["epoch"]),
                        "idempotencyKey": secrets.token_hex(16),
                    },
                    token=token,
                )
                _expect("owner remove member", status, 200)

                status, _ = _request(
                    base_url,
                    "GET",
                    "/api/zar/read/snapshot",
                    token=invitee_token,
                )
                _expect("revoked invitee snapshot denied", status, 403)

                revoked_person_id = "p" + secrets.token_hex(6)
                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/upsert",
                    body={
                        "collection": "zar_people",
                        "id": revoked_person_id,
                        "workspaceId": workspace_id,
                        "expectedRevision": 0,
                        "idempotencyKey": secrets.token_hex(16),
                        "data": {
                            "id": revoked_person_id,
                            "displayName": "revoked",
                            "archived": False,
                            "createdBy": invitee_id,
                            "createdAt": "2026-11-30T00:00:00.000Z",
                            "updatedAt": "2026-11-30T00:00:00.000Z",
                        },
                    },
                    token=invitee_token,
                )
                _expect("revoked invitee upsert denied", status, 403)
            except Exception:
                log.flush()
                details = log_path.read_text(encoding="utf-8", errors="replace")
                if details:
                    print("PocketBase log follows:\n" + details)
                raise
            finally:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--pocketbase",
        required=True,
        type=Path,
        help="Path to the PocketBase 0.40.4 executable",
    )
    arguments = parser.parse_args()
    run(arguments.pocketbase.resolve())


if __name__ == "__main__":
    main()
