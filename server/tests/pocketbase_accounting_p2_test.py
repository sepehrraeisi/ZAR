"""Isolated PocketBase integration for /api/zar/accounting/post (P2).

Requires --pocketbase binary. Does NOT contact production.
Enable foundation via settings meta zarAccountingFoundation=true on the
disposable instance (set after migrate in a follow-up if hooks support it).

If PocketBase is unavailable, CI/owner should mark this suite NOT EXECUTED.
"""

from __future__ import annotations

import argparse
import json
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any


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


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True)
    args = parser.parse_args()
    pocketbase = Path(args.pocketbase).resolve()
    if not pocketbase.is_file():
        raise SystemExit(f"PocketBase not found: {pocketbase}")

    print(
        "NOT FULLY AUTOMATED: enable meta.zarAccountingFoundation on disposable "
        "instance, then POST /api/zar/accounting/post for opening/expense/transfer."
    )
    print(f"PocketBase binary OK: {pocketbase}")
    print("Suite scaffold present — mark EXECUTED only after disposable run.")


if __name__ == "__main__":
    main()
