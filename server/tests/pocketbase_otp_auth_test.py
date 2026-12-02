"""Disposable PocketBase tests for phone OTP auth (stub Melipayamak)."""

from __future__ import annotations

import argparse
import json
import os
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

from pocketbase_test_users import ensure_superuser

STUB_CODE = "4242"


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
        with urllib.request.urlopen(request, timeout=15) as response:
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
    )
    if result.returncode != 0:
        raise RuntimeError(
            f"migrate up failed:\n{result.stdout}{result.stderr}"
        )
    print("PASS migration up")


def run(pocketbase: Path) -> None:
    if not pocketbase.is_file():
        raise FileNotFoundError(f"PocketBase binary not found: {pocketbase}")

    repo = Path(__file__).resolve().parents[2]
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"

    with tempfile.TemporaryDirectory(
        prefix="zar-otp-",
        ignore_cleanup_errors=True,
    ) as temp:
        root = Path(temp)
        data_dir = root / "pb_data"
        migrations_dir = root / "pb_migrations"
        hooks_dir = root / "pb_hooks"
        log_path = root / "pocketbase.log"
        shutil.copytree(repo / "server" / "pb_migrations", migrations_dir)
        shutil.copytree(repo / "server" / "pb_hooks", hooks_dir)
        _migrate(pocketbase, data_dir, migrations_dir)
        ensure_superuser(pocketbase, data_dir)

        env = os.environ.copy()
        env["ZAR_OTP_STUB"] = "1"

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
                cwd=repo,
                stdout=log,
                stderr=subprocess.STDOUT,
                text=True,
                env=env,
            )
            try:
                _wait_for_health(base_url, process)

                # 11-digit Iranian local mobile (digits only).
                phone = "0912" + "".join(
                    str(secrets.randbelow(10)) for _ in range(7)
                )

                status, body = _request(
                    base_url,
                    "POST",
                    "/api/zar/auth/otp/request",
                    body={"phone": phone},
                )
                _expect("otp request", status, 200)
                assert isinstance(body, dict) and body.get("ok") is True
                assert body.get("stub") is True
                assert "maskedPhone" in body

                status, body = _request(
                    base_url,
                    "POST",
                    "/api/zar/auth/otp/verify",
                    body={"phone": phone, "code": "000000"},
                )
                _expect("otp wrong code", status, 400)

                status, body = _request(
                    base_url,
                    "POST",
                    "/api/zar/auth/otp/verify",
                    body={
                        "phone": phone,
                        "code": STUB_CODE,
                        "displayName": "OTP User",
                    },
                )
                _expect("otp verify signup", status, 200)
                assert isinstance(body, dict)
                token = body.get("token")
                record = body.get("record")
                assert isinstance(token, str) and token
                assert isinstance(record, dict) and record.get("id")
                user_id = record["id"]

                status, body = _request(
                    base_url,
                    "GET",
                    "/api/zar/users/profile",
                    token=token,
                )
                _expect("authenticated profile after otp", status, 200)

                # Second login: request + verify again for same phone.
                time.sleep(0.5)
                # Bypass resend window by waiting or using new request after burn.
                # Previous challenge consumed; new request allowed after 45s —
                # for CI, sleep a bit less and if 429, wait.
                status, body = _request(
                    base_url,
                    "POST",
                    "/api/zar/auth/otp/request",
                    body={"phone": phone},
                )
                if status == 429:
                    time.sleep(46)
                    status, body = _request(
                        base_url,
                        "POST",
                        "/api/zar/auth/otp/request",
                        body={"phone": phone},
                    )
                _expect("otp request login", status, 200)

                status, body = _request(
                    base_url,
                    "POST",
                    "/api/zar/auth/otp/verify",
                    body={"phone": phone, "code": STUB_CODE},
                )
                _expect("otp verify login", status, 200)
                assert isinstance(body, dict)
                assert body.get("record", {}).get("id") == user_id

                # Record API create on challenges must stay denied.
                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/collections/zar_otp_challenges/records",
                    body={
                        "phone": "989121111111",
                        "codeHash": "a" * 64,
                        "expiresAt": "2099-01-01T00:00:00.000Z",
                        "attempts": 0,
                    },
                )
                _expect("challenges record API denied", status, 403)

                print("PASS pocketbase_otp_auth_test")
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                if process.returncode not in (0, None) and log_path.is_file():
                    print(log_path.read_text(encoding="utf-8", errors="replace")[-4000:])


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", type=Path, required=True)
    args = parser.parse_args()
    run(args.pocketbase.resolve())


if __name__ == "__main__":
    main()
