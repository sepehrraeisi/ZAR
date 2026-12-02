"""Disposable tests for atomic cashbox till-to-till transfer + idempotency."""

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
        base_url + path, data=payload, headers=headers, method=method
    )
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            raw = response.read().decode("utf-8")
            return response.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as error:
        raw = error.read().decode("utf-8")
        try:
            decoded = json.loads(raw) if raw else {}
        except json.JSONDecodeError:
            decoded = {"raw": raw}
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


def _migrate(pocketbase: Path, data_dir: Path, migrations_dir: Path) -> None:
    result = subprocess.run(
        [
            str(pocketbase),
            "migrate",
            "up",
            f"--dir={data_dir}",
            f"--migrationsDir={migrations_dir}",
        ],
        check=False,
        capture_output=True,
        text=True,
        timeout=60,
    )
    if result.returncode != 0:
        raise RuntimeError(
            f"PocketBase migrate up failed:\n{result.stdout}{result.stderr}"
        )


def _transfer_leg(
    leg_id: str,
    workspace_id: str,
    *,
    cashbox_id: str,
    direction: str,
    transfer_id: str,
    note: str,
) -> dict[str, Any]:
    return {
        "id": leg_id,
        "businessId": workspace_id,
        "cashboxId": cashbox_id,
        "kind": "transfer",
        "direction": direction,
        "amount": {
            "assetType": "currency",
            "currency": {
                "code": "TOMAN",
                "minorUnits": 5000,
                "minorUnitScale": 0,
            },
        },
        "occurredAt": "2026-11-30T12:00:00.000Z",
        "note": note,
        "dealId": None,
        "reversesId": None,
        "transferId": transfer_id,
        "countedQuantity": None,
        "expectedQuantity": None,
    }


def run(pocketbase: Path) -> None:
    repo = Path(__file__).resolve().parents[2]
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="zar-cash-xfer-") as tmp:
        root = Path(tmp)
        data_dir = root / "pb_data"
        migrations_dir = root / "pb_migrations"
        hooks_dir = root / "pb_hooks"
        log_path = root / "pocketbase.log"
        shutil.copytree(repo / "server" / "pb_migrations", migrations_dir)
        shutil.copytree(repo / "server" / "pb_hooks", hooks_dir)
        _migrate(pocketbase, data_dir, migrations_dir)
        print("PASS migration up")
        ensure_superuser(pocketbase, data_dir)

        with log_path.open("w", encoding="utf-8") as log_file:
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
                cwd=str(repo),
                stdout=log_file,
                stderr=subprocess.STDOUT,
                text=True,
            )
            try:
                _wait_for_health(base_url, process)
                email = f"xfer-{secrets.token_hex(4)}@example.test"
                password = f"Xfer-{secrets.token_hex(4)}-Aa1!"
                _, token = signup_public_member(
                    base_url,
                    email=email,
                    password=password,
                )
                print("PASS public signup + auth: HTTP 200")
                status, boot = _request(
                    base_url,
                    "POST",
                    "/api/zar/bootstrap/workspace",
                    body={"displayName": "Cash transfer CAS"},
                    token=token,
                )
                _expect("workspace", status, 200)
                workspace_id = str(boot["workspaceId"])

                branch_id = "cashbox-branch"
                stamp = "2026-11-30T12:00:00.000Z"
                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/upsert",
                    body={
                        "collection": "zar_cashboxes",
                        "workspaceId": workspace_id,
                        "id": branch_id,
                        "expectedRevision": 0,
                        "idempotencyKey": secrets.token_hex(16),
                        "data": {
                            "id": branch_id,
                            "name": "صندوق شعبه",
                            "archived": False,
                            "createdAt": stamp,
                            "updatedAt": stamp,
                        },
                    },
                    token=token,
                )
                _expect("second cashbox upsert", status, 200)

                transfer_id = "xfer" + secrets.token_hex(5)
                out_id = "cash" + secrets.token_hex(5)
                in_id = "cash" + secrets.token_hex(5)
                note = "till-to-till test"
                out_data = _transfer_leg(
                    out_id,
                    workspace_id,
                    cashbox_id="cashbox-main",
                    direction="deliver",
                    transfer_id=transfer_id,
                    note=note,
                )
                in_data = _transfer_leg(
                    in_id,
                    workspace_id,
                    cashbox_id=branch_id,
                    direction="receive",
                    transfer_id=transfer_id,
                    note=note,
                )
                key = secrets.token_hex(16)
                body = {
                    "workspaceId": workspace_id,
                    "transferId": transfer_id,
                    "idempotencyKey": key,
                    "out": {"id": out_id, "data": out_data},
                    "in": {"id": in_id, "data": in_data},
                }

                status, first = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/cash/transfer",
                    body=body,
                    token=token,
                )
                _expect("cash transfer", status, 200)
                if first.get("replayed") is not False:
                    raise AssertionError(f"unexpected first transfer: {first}")
                print("PASS cash transfer created")

                status, replay = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/cash/transfer",
                    body=body,
                    token=token,
                )
                _expect("cash transfer replay", status, 200)
                if replay.get("replayed") is not True:
                    raise AssertionError(f"expected replayed transfer: {replay}")
                print("PASS cash transfer idempotent replay")

                changed_note = "changed"
                status, mismatch = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/cash/transfer",
                    body={
                        **body,
                        "out": {
                            "id": out_id,
                            "data": _transfer_leg(
                                out_id,
                                workspace_id,
                                cashbox_id="cashbox-main",
                                direction="deliver",
                                transfer_id=transfer_id,
                                note=changed_note,
                            ),
                        },
                        "in": {
                            "id": in_id,
                            "data": _transfer_leg(
                                in_id,
                                workspace_id,
                                cashbox_id=branch_id,
                                direction="receive",
                                transfer_id=transfer_id,
                                note=changed_note,
                            ),
                        },
                    },
                    token=token,
                )
                _expect("idempotency payload mismatch", status, 409)
                print("PASS idempotency payload mismatch")

                tampered_note = "tamper"
                status, immutable = _request(
                    base_url,
                    "POST",
                    "/api/zar/write/cash/transfer",
                    body={
                        "workspaceId": workspace_id,
                        "transferId": transfer_id,
                        "idempotencyKey": secrets.token_hex(16),
                        "out": {
                            "id": out_id,
                            "data": _transfer_leg(
                                out_id,
                                workspace_id,
                                cashbox_id="cashbox-main",
                                direction="deliver",
                                transfer_id=transfer_id,
                                note=tampered_note,
                            ),
                        },
                        "in": {
                            "id": in_id,
                            "data": _transfer_leg(
                                in_id,
                                workspace_id,
                                cashbox_id=branch_id,
                                direction="receive",
                                transfer_id=transfer_id,
                                note=tampered_note,
                            ),
                        },
                    },
                    token=token,
                )
                _expect("immutable conflict", status, 409)
                message = (
                    immutable.get("message") if isinstance(immutable, dict) else ""
                )
                raw = message.rstrip(".") if isinstance(message, str) else ""
                details = json.loads(raw)
                if details.get("code") != "cash_transfer_immutable":
                    raise AssertionError(f"unexpected immutable payload: {immutable}")
                print("PASS cash transfer immutable")
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", type=Path, required=True)
    args = parser.parse_args()
    run(args.pocketbase.resolve())


if __name__ == "__main__":
    main()