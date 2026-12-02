"""Period lock + owner-only cancel / reversal gates."""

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
from pathlib import Path
from typing import Any

from pocketbase_test_users import (
    _request,
    auth_superuser,
    ensure_superuser,
    provision_member,
)


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
        listener.bind(("127.0.0.1", 0))
        return int(listener.getsockname()[1])


def _expect(label: str, actual: int, expected: int) -> None:
    if actual != expected:
        raise AssertionError(f"{label}: expected HTTP {expected}, got {actual}")
    print(f"PASS {label}: HTTP {actual}")


def _conflict_code(payload: Any) -> str | None:
    if not isinstance(payload, dict):
        return None
    message = payload.get("message")
    if not isinstance(message, str):
        return None
    raw = message[:-1] if message.endswith(".") else message
    try:
        parsed = json.loads(raw)
    except json.JSONDecodeError:
        return None
    if isinstance(parsed, dict):
        code = parsed.get("code")
        return code if isinstance(code, str) else None
    return None


def _wait_for_health(base_url: str, process: subprocess.Popen[Any]) -> None:
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError(
                f"PocketBase exited before healthy (exit {process.returncode})"
            )
        try:
            status, _ = _request(base_url, "GET", "/api/health")
            if status == 200:
                return
        except urllib.error.URLError:
            pass
        time.sleep(0.2)
    raise TimeoutError("PocketBase did not become healthy")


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
        raise RuntimeError(f"migrate failed:\n{result.stdout}{result.stderr}")


def _person(person_id: str, actor_id: str) -> dict[str, Any]:
    return {
        "id": person_id,
        "displayName": "Period Person",
        "phone": None,
        "note": None,
        "archived": False,
        "createdAt": "2026-11-01T00:00:00.000Z",
        "updatedAt": "2026-11-01T00:00:00.000Z",
        "createdBy": actor_id,
    }


def _deal(
    deal_id: str,
    person_id: str,
    actor_id: str,
    *,
    status: str = "active",
    deal_at: str = "2026-11-15T12:00:00.000Z",
    deal_type: str = "buy",
    reverses_id: str | None = None,
) -> dict[str, Any]:
    row: dict[str, Any] = {
        "id": deal_id,
        "type": deal_type,
        "personId": person_id,
        "amount": {
            "assetType": "currency",
            "currency": {
                "code": "TOMAN",
                "minorUnits": 1000,
                "minorUnitScale": 0,
            },
        },
        "pricing": None,
        "dealAt": deal_at,
        "status": status,
        "note": None,
        "createdBy": actor_id,
        "createdAt": "2026-11-15T12:00:00.000Z",
        "updatedAt": "2026-11-15T12:00:00.000Z",
    }
    if reverses_id is not None:
        row["reversesId"] = reverses_id
    return row


def run(pocketbase: Path) -> None:
    repo = Path(__file__).resolve().parents[2]
    migrations_dir = repo / "server" / "pb_migrations"
    hooks_dir = repo / "server" / "pb_hooks"
    with tempfile.TemporaryDirectory(prefix="zar-period-lock-") as tmp:
        data_dir = Path(tmp) / "pb_data"
        data_dir.mkdir()
        shutil.copytree(hooks_dir, data_dir / "hooks")
        _migrate(pocketbase, data_dir, migrations_dir)
        super_password = ensure_superuser(pocketbase, data_dir)
        port = _free_port()
        base_url = f"http://127.0.0.1:{port}"
        process = subprocess.Popen(
            [
                str(pocketbase),
                "serve",
                f"--dir={data_dir}",
                f"--hooksDir={data_dir / 'hooks'}",
                f"--http=127.0.0.1:{port}",
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        try:
            _wait_for_health(base_url, process)
            admin_token = auth_superuser(base_url, super_password)
            owner_id, owner_token = provision_member(
                base_url,
                admin_token=admin_token,
                email="owner-period@zar.test",
                password="OwnerPeriod1!",
            )
            member_id, member_token = provision_member(
                base_url,
                admin_token=admin_token,
                email="member-period@zar.test",
                password="MemberPeriod1!",
            )
            status, boot = _request(
                base_url,
                "POST",
                "/api/zar/bootstrap/workspace",
                body={"displayName": "Period Lock Shop"},
                token=owner_token,
            )
            _expect("owner bootstrap", status, 200)
            workspace_id = str(boot["workspaceId"])

            status, list_body = _request(
                base_url,
                "GET",
                f"/api/zar/workspace/members/list?workspaceId={workspace_id}",
                token=owner_token,
            )
            _expect("list members", status, 200)
            owner_epoch = int(list_body["epoch"])

            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/workspace/members/add",
                body={
                    "workspaceId": workspace_id,
                    "email": "member-period@zar.test",
                    "expectedEpoch": owner_epoch,
                    "idempotencyKey": secrets.token_hex(16),
                },
                token=owner_token,
            )
            _expect("owner adds member", status, 200)

            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/workspace/switch",
                body={"workspaceId": workspace_id},
                token=member_token,
            )
            _expect("member switch workspace", status, 200)

            person_id = "person-period-1"
            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_people",
                    "id": person_id,
                    "workspaceId": workspace_id,
                    "expectedRevision": 0,
                    "idempotencyKey": secrets.token_hex(16),
                    "data": _person(person_id, owner_id),
                },
                token=owner_token,
            )
            _expect("create person", status, 200)

            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/period/lock",
                body={
                    "workspaceId": workspace_id,
                    "id": "period-nov-2026",
                    "label": "آبان ۱۴۰۵",
                    "startsAt": "2026-11-01T00:00:00.000Z",
                    "endsAt": "2026-11-30T23:59:59.000Z",
                },
                token=member_token,
            )
            _expect("member lock denied", status, 403)

            status, locked = _request(
                base_url,
                "POST",
                "/api/zar/period/lock",
                body={
                    "workspaceId": workspace_id,
                    "id": "period-nov-2026",
                    "label": "آبان ۱۴۰۵",
                    "startsAt": "2026-11-01T00:00:00.000Z",
                    "endsAt": "2026-11-30T23:59:59.000Z",
                },
                token=owner_token,
            )
            _expect("owner lock", status, 200)
            if not isinstance(locked, dict) or "period" not in locked:
                raise AssertionError(f"lock response malformed: {locked}")

            deal_id = "deal-in-locked"
            status, denied = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": deal_id,
                    "workspaceId": workspace_id,
                    "expectedRevision": 0,
                    "idempotencyKey": secrets.token_hex(16),
                    "data": _deal(deal_id, person_id, owner_id),
                },
                token=owner_token,
            )
            _expect("deal in locked period denied", status, 409)
            if _conflict_code(denied) != "period_locked":
                raise AssertionError(f"expected period_locked: {denied}")
            print("PASS period_locked on in-range write")

            open_deal = "deal-open-dec"
            status, created = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": open_deal,
                    "workspaceId": workspace_id,
                    "expectedRevision": 0,
                    "idempotencyKey": secrets.token_hex(16),
                    "data": _deal(
                        open_deal,
                        person_id,
                        owner_id,
                        deal_at="2026-12-05T12:00:00.000Z",
                    ),
                },
                token=owner_token,
            )
            _expect("deal outside lock", status, 200)

            cancelled = _deal(
                open_deal,
                person_id,
                owner_id,
                status="cancelled",
                deal_at="2026-12-05T12:00:00.000Z",
            )
            cancelled["updatedAt"] = "2026-12-05T13:00:00.000Z"
            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": open_deal,
                    "workspaceId": workspace_id,
                    "expectedRevision": int(created["revision"]),
                    "idempotencyKey": secrets.token_hex(16),
                    "data": cancelled,
                },
                token=member_token,
            )
            _expect("member cancel denied", status, 403)

            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": open_deal,
                    "workspaceId": workspace_id,
                    "expectedRevision": int(created["revision"]),
                    "idempotencyKey": secrets.token_hex(16),
                    "data": cancelled,
                },
                token=owner_token,
            )
            _expect("owner cancel open", status, 200)
            print("PASS owner-only cancel")

            completed_id = "deal-completed-dec"
            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": completed_id,
                    "workspaceId": workspace_id,
                    "expectedRevision": 0,
                    "idempotencyKey": secrets.token_hex(16),
                    "data": _deal(
                        completed_id,
                        person_id,
                        owner_id,
                        status="completed",
                        deal_at="2026-12-06T12:00:00.000Z",
                    ),
                },
                token=owner_token,
            )
            _expect("create completed deal", status, 200)

            reverse_id = "deal-reverse-dec"
            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": reverse_id,
                    "workspaceId": workspace_id,
                    "expectedRevision": 0,
                    "idempotencyKey": secrets.token_hex(16),
                    "data": _deal(
                        reverse_id,
                        person_id,
                        owner_id,
                        status="completed",
                        deal_at="2026-12-06T14:00:00.000Z",
                        deal_type="sell",
                        reverses_id=completed_id,
                    ),
                },
                token=member_token,
            )
            _expect("member reversal denied", status, 403)

            status, _ = _request(
                base_url,
                "POST",
                "/api/zar/write/upsert",
                body={
                    "collection": "zar_deals",
                    "id": reverse_id,
                    "workspaceId": workspace_id,
                    "expectedRevision": 0,
                    "idempotencyKey": secrets.token_hex(16),
                    "data": _deal(
                        reverse_id,
                        person_id,
                        owner_id,
                        status="completed",
                        deal_at="2026-12-06T14:00:00.000Z",
                        deal_type="sell",
                        reverses_id=completed_id,
                    ),
                },
                token=owner_token,
            )
            _expect("owner reversal", status, 200)
            print("PASS owner deal reversal")

            status, snap = _request(
                base_url,
                "GET",
                "/api/zar/read/snapshot",
                token=owner_token,
            )
            _expect("snapshot", status, 200)
            if not isinstance(snap, dict) or "periods" not in snap:
                raise AssertionError("snapshot missing periods")
            if len(snap["periods"]) < 1:
                raise AssertionError("expected locked period in snapshot")
            print("PASS snapshot includes periods")
        finally:
            process.terminate()
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pocketbase", required=True)
    args = parser.parse_args()
    run(Path(args.pocketbase).resolve())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
