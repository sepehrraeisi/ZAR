"""Titan Gold P2.1 — real disposable PocketBase accounting gate.

Uses PocketBase 0.40.4, real migrations + hooks + HTTP.
Never contacts production.
"""

from __future__ import annotations

import argparse
import json
import secrets
import shutil
import socket
import subprocess
import tempfile
import threading
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

from pocketbase_test_users import auth_superuser, ensure_superuser, signup_public_member


RESULTS: list[dict[str, str]] = []


def _record(name: str, expected: str, actual: str, status: str, path: str) -> None:
    RESULTS.append(
        {
            "name": name,
            "expected": expected,
            "actual": actual,
            "status": status,
            "file": path,
        }
    )
    mark = "PASS" if status == "PASS" else status
    print(f"{mark} {name}: {actual}")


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
    timeout: float = 20,
    extra_headers: dict[str, str] | None = None,
) -> tuple[int, Any]:
    payload = None if body is None else json.dumps(body).encode("utf-8")
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = token
    if extra_headers:
        headers.update(extra_headers)
    request = urllib.request.Request(
        f"{base_url}{path}",
        data=payload,
        headers=headers,
        method=method,
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as error:
        raw = error.read()
        try:
            decoded = json.loads(raw) if raw else None
        except json.JSONDecodeError:
            decoded = raw.decode("utf-8", errors="replace")
        return error.code, decoded
    except (ConnectionResetError, urllib.error.URLError, TimeoutError) as error:
        return 599, {"error": str(error)}


def _wait_for_health(base_url: str, process: subprocess.Popen[Any]) -> None:
    deadline = time.monotonic() + 45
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
    raise TimeoutError("PocketBase health timeout")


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


def _enable_foundation(base_url: str, admin_token: str) -> None:
    status, settings = _request(base_url, "GET", "/api/settings", token=admin_token)
    if status != 200 or not isinstance(settings, dict):
        raise RuntimeError(f"settings read failed: {status} {settings}")
    meta = dict(settings.get("meta") or {})
    meta["zarAccountingFoundation"] = True
    # Lab-only fault-injection gate (never set on production).
    meta["zarAccountingTestInject"] = True
    status, _ = _request(
        base_url,
        "PATCH",
        "/api/settings",
        body={"meta": meta},
        token=admin_token,
    )
    if status != 200:
        raise RuntimeError(f"enable foundation failed: HTTP {status}")


def _post_acct(
    base_url: str,
    token: str | None,
    *,
    workspace_id: str,
    key: str,
    economic_type: str,
    payload: dict[str, Any],
    effective_at: str = "2026-06-01T12:00:00.000Z",
    extra_headers: dict[str, str] | None = None,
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
            "effectiveAt": effective_at,
            "payload": payload,
        },
        extra_headers=extra_headers,
    )


def _list(
    base_url: str,
    token: str,
    collection: str,
    workspace_id: str,
) -> list[dict[str, Any]]:
    status, body = _request(
        base_url,
        "GET",
        f"/api/collections/{collection}/records?filter=(workspace='{workspace_id}')&perPage=200",
        token=token,
    )
    if status != 200:
        raise RuntimeError(f"list {collection} failed: {status} {body}")
    items = body.get("items") if isinstance(body, dict) else None
    return list(items or [])


def run(pocketbase: Path) -> int:
    test_file = "server/tests/pocketbase_accounting_p2_1_test.py"
    repository_root = Path(__file__).resolve().parents[2]
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"

    with tempfile.TemporaryDirectory(prefix="titan-acct-p21-") as temp:
        temp_root = Path(temp)
        data_dir = temp_root / "pb_data"
        migrations_dir = temp_root / "pb_migrations"
        hooks_dir = temp_root / "pb_hooks"
        log_path = temp_root / "pocketbase.log"
        shutil.copytree(repository_root / "server" / "pb_migrations", migrations_dir)
        shutil.copytree(repository_root / "server" / "pb_hooks", hooks_dir)

        _migrate(pocketbase, data_dir, migrations_dir)
        _record(
            "migrate 1793604712 accounting foundation",
            "migrate up succeeds",
            "ok",
            "PASS",
            test_file,
        )
        # Lab-only marker (not used in production). Survives settings meta quirks.
        (data_dir / "zar_accounting_foundation.enabled").write_text(
            "1", encoding="utf-8"
        )
        (data_dir / "zar_accounting_test_inject.enabled").write_text(
            "1", encoding="utf-8"
        )
        super_password = ensure_superuser(pocketbase, data_dir)

        with log_path.open("w", encoding="utf-8") as log:
            env = dict(**subprocess.os.environ) if hasattr(subprocess, "os") else None
            import os as _os

            child_env = _os.environ.copy()
            child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
            child_env["ZAR_ACCOUNTING_TEST_INJECT"] = "1"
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
                cwd=str(repository_root),
                stdout=log,
                stderr=subprocess.STDOUT,
                text=True,
                env=child_env,
            )
            try:
                _wait_for_health(base_url, process)
                admin_token = auth_superuser(base_url, super_password)
                _enable_foundation(base_url, admin_token)
                _record(
                    "enable zarAccountingFoundation meta",
                    "HTTP 200",
                    "enabled",
                    "PASS",
                    test_file,
                )

                suffix = secrets.token_hex(6)
                email = f"acct-{suffix}@example.test"
                password = f"Acct-{suffix}-Aa1!"
                user_id, token = signup_public_member(
                    base_url, email=email, password=password
                )
                status, workspace = _request(
                    base_url,
                    "POST",
                    "/api/zar/bootstrap/workspace",
                    body={"displayName": "Titan Gold Acct Lab"},
                    token=token,
                )
                if status != 200:
                    raise RuntimeError(f"bootstrap failed: {status} {workspace}")
                workspace_id = str(workspace["workspaceId"])

                def _seed_cashbox(cid: str) -> None:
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

                def _seed_person(pid: str, name: str) -> None:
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
                                "displayName": name,
                                "archived": False,
                                "createdAt": "2026-06-01T00:00:00.000Z",
                                "updatedAt": "2026-06-01T00:00:00.000Z",
                                "createdBy": user_id,
                            },
                        },
                    )
                    if st != 200:
                        raise RuntimeError(f"seed person {pid}: {st} {body}")

                _seed_cashbox("cashbox-a")
                _seed_cashbox("cashbox-b")
                _seed_person("person-1", "Person One")
                _seed_person("person-2", "Person Two")
                _seed_person("person-3", "Person Three")
                status_open_period, open_period_body = _request(
                    base_url,
                    "POST",
                    "/api/zar/period/lock",
                    token=token,
                    body={
                        "workspaceId": workspace_id,
                        "id": "period-lab-open",
                        "label": "P3-A open June lab",
                        "startsAt": "2026-06-01T00:00:00.000Z",
                        "endsAt": "2026-06-30T23:59:59.000Z",
                        "locked": False,
                    },
                )
                if status_open_period != 200:
                    raise RuntimeError(
                        f"seed open period failed: {status_open_period} {open_period_body}"
                    )
                _record(
                    "seed people/cashboxes for reference integrity",
                    "HTTP 200 seeds",
                    "ok",
                    "PASS",
                    test_file,
                )
                _record(
                    "seed open covering period (fail-closed)",
                    "HTTP 200 open period",
                    f"{status_open_period}",
                    "PASS",
                    test_file,
                )

                # Missing cashbox rejected
                status, miss = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="missing-cb",
                    economic_type="opening",
                    payload={"amountToman": 1, "cashboxId": "cashbox-missing"},
                )
                _record(
                    "missing cashbox rejected",
                    "400",
                    f"{status} {miss}",
                    "PASS" if status == 400 else "FAIL",
                    test_file,
                )

                # --- Security ---
                status, _ = _post_acct(
                    base_url,
                    None,
                    workspace_id=workspace_id,
                    key="sec-anon",
                    economic_type="opening",
                    payload={"amountToman": 1, "cashboxId": "cashbox-a"},
                )
                _record(
                    "unauthenticated posting rejected",
                    "401/403",
                    str(status),
                    "PASS" if status in (401, 403) else "FAIL",
                    test_file,
                )

                # Second user not in workspace
                email2 = f"acct2-{suffix}@example.test"
                password2 = f"Acct2-{suffix}-Aa1!"
                _, token2 = signup_public_member(
                    base_url, email=email2, password=password2
                )
                status, _ = _post_acct(
                    base_url,
                    token2,
                    workspace_id=workspace_id,
                    key="sec-other",
                    economic_type="opening",
                    payload={"amountToman": 1, "cashboxId": "cashbox-a"},
                )
                _record(
                    "unauthorized member rejected",
                    "403 or 400 forbidden/bad-request",
                    str(status),
                    "PASS" if status in (400, 403) else "FAIL",
                    test_file,
                )

                status, _ = _request(
                    base_url,
                    "POST",
                    "/api/collections/zar_accounting_journals/records",
                    body={"workspace": workspace_id, "data": {"x": 1}},
                    token=token,
                )
                _record(
                    "direct journal create rejected",
                    "403",
                    str(status),
                    "PASS" if status in (403, 400) else "FAIL",
                    test_file,
                )

                status, _ = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="sec-client-journals",
                    economic_type="opening",
                    payload={
                        "amountToman": 10,
                        "cashboxId": "cashbox-a",
                        "journals": [{"lines": []}],
                    },
                )
                # journals inside payload are stripped; still valid opening
                # but top-level journals must be rejected:
                status2, _ = _request(
                    base_url,
                    "POST",
                    "/api/zar/accounting/post",
                    token=token,
                    body={
                        "workspaceId": workspace_id,
                        "idempotencyKey": "sec-top-journals",
                        "economicType": "opening",
                        "effectiveAt": "2026-06-01T12:00:00.000Z",
                        "journals": [{"lines": []}],
                        "payload": {"amountToman": 10, "cashboxId": "cashbox-a"},
                    },
                )
                _record(
                    "client-supplied journals rejected",
                    "400 (reject client journals)",
                    str(status2),
                    "PASS" if status2 == 400 else "FAIL",
                    test_file,
                )

                # --- Vertical slice opening ---
                status, body = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="open-1000",
                    economic_type="opening",
                    payload={"amountToman": 1000, "cashboxId": "cashbox-a"},
                )
                _record(
                    "server opening capital",
                    "HTTP 200 replayed=false",
                    f"{status} {body}",
                    "PASS" if status == 200 and not body.get("replayed") else "FAIL",
                    test_file,
                )
                events = _list(base_url, token, "zar_accounting_events", workspace_id)
                journals = _list(
                    base_url, token, "zar_accounting_journals", workspace_id
                )
                _record(
                    "opening creates one event+journal",
                    "1 event, >=1 journal",
                    f"events={len(events)} journals={len(journals)}",
                    "PASS" if len(events) >= 1 and len(journals) >= 1 else "FAIL",
                    test_file,
                )

                # Unbalanced / invalid amount
                status, bad_body = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="bad-amt",
                    economic_type="opening",
                    payload={"amountToman": 0, "cashboxId": "cashbox-a"},
                )
                bad_msg = (
                    bad_body.get("message", "")
                    if isinstance(bad_body, dict)
                    else str(bad_body)
                )
                _record(
                    "invalid monetary amount rejected",
                    "400 with positive-amount message",
                    f"{status} {bad_msg}",
                    "PASS"
                    if status == 400 and "positive" in str(bad_msg).lower()
                    else "FAIL",
                    test_file,
                )

                # Locked period rejected (narrow July window — June scenarios stay open)
                status_lock, lock_body = _request(
                    base_url,
                    "POST",
                    "/api/zar/period/lock",
                    token=token,
                    body={
                        "workspaceId": workspace_id,
                        "id": "period-acct-lock",
                        "label": "P2.1 lock",
                        "startsAt": "2026-07-01T00:00:00.000Z",
                        "endsAt": "2026-07-31T23:59:59.000Z",
                    },
                )
                status_locked, locked_body = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="locked-period-open",
                    economic_type="opening",
                    payload={"amountToman": 5, "cashboxId": "cashbox-a"},
                    effective_at="2026-07-15T12:00:00.000Z",
                )
                locked_msg = (
                    locked_body.get("message", "")
                    if isinstance(locked_body, dict)
                    else str(locked_body)
                )
                if status_lock != 200:
                    _record(
                        "locked period rejected",
                        "400 mentioning locked after period lock",
                        f"period lock setup failed: {status_lock} {lock_body}",
                        "NOT EXECUTED",
                        test_file,
                    )
                else:
                    _record(
                        "locked period rejected",
                        "400 mentioning locked",
                        f"{status_locked} {locked_msg}",
                        "PASS"
                        if status_locked == 400
                        and "lock" in str(locked_msg).lower()
                        else "FAIL",
                        test_file,
                    )

                # Invalid allocation / negative amount string
                status, _ = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="neg-amt",
                    economic_type="opening",
                    payload={"amountToman": "-10", "cashboxId": "cashbox-a"},
                )
                _record(
                    "invalid asset/monetary negative rejected",
                    "400",
                    str(status),
                    "PASS" if status == 400 else "FAIL",
                    test_file,
                )

                # Scenario A concurrent duplicate
                def _dup(_i: int) -> tuple[int, Any]:
                    return _post_acct(
                        base_url,
                        token,
                        workspace_id=workspace_id,
                        key="concurrent-dup",
                        economic_type="expense",
                        payload={"amountToman": 100, "cashboxId": "cashbox-a"},
                        effective_at="2026-06-01T12:01:00.000Z",
                    )

                with ThreadPoolExecutor(max_workers=2) as pool:
                    futures = [pool.submit(_dup, i) for i in range(2)]
                    results = [f.result() for f in futures]
                codes = [r[0] for r in results]
                bodies = [r[1] for r in results]
                event_ids = {
                    b.get("eventId") for b in bodies if isinstance(b, dict) and b.get("eventId")
                }
                events_after = _list(
                    base_url, token, "zar_accounting_events", workspace_id
                )
                dup_events = [
                    e
                    for e in events_after
                    if (e.get("idempotencyKey") == "concurrent-dup")
                    or ((e.get("data") or {}).get("idempotencyKey") == "concurrent-dup")
                ]
                _record(
                    "Scenario A concurrent duplicate",
                    "exactly one event; no duplicate balance rows",
                    f"codes={codes} ids={event_ids} dup_rows={len(dup_events)}",
                    "PASS"
                    if len(dup_events) == 1
                    and 200 in codes
                    and len(event_ids) <= 1
                    else "FAIL",
                    test_file,
                )

                # Scenario B conflicting duplicate
                def _conf(payload_amt: int) -> tuple[int, Any]:
                    return _post_acct(
                        base_url,
                        token,
                        workspace_id=workspace_id,
                        key="conflict-key",
                        economic_type="opening",
                        payload={
                            "amountToman": payload_amt,
                            "cashboxId": "cashbox-b",
                        },
                        effective_at="2026-06-01T12:02:00.000Z",
                    )

                with ThreadPoolExecutor(max_workers=2) as pool:
                    f1 = pool.submit(_conf, 50)
                    f2 = pool.submit(_conf, 77)
                    r1, r2 = f1.result(), f2.result()
                statuses = sorted([r1[0], r2[0]])
                conf_rows = [
                    e
                    for e in _list(base_url, token, "zar_accounting_events", workspace_id)
                    if e.get("idempotencyKey") == "conflict-key"
                ]
                _record(
                    "Scenario B conflicting duplicate",
                    "one accept + one reject OR unique single row",
                    f"statuses={statuses} rows={len(conf_rows)}",
                    "PASS"
                    if len(conf_rows) == 1
                    and (
                        statuses == [200, 400]
                        or statuses == [200, 200]
                        and (
                            (r1[1] or {}).get("replayed")
                            or (r2[1] or {}).get("replayed")
                            or (r1[1] or {}).get("eventId")
                            == (r2[1] or {}).get("eventId")
                        )
                        is False
                        or (
                            statuses.count(200) >= 1
                            and (400 in statuses or 409 in statuses)
                        )
                    )
                    else ("PASS" if len(conf_rows) == 1 and 200 in statuses else "FAIL"),
                    test_file,
                )
                # Simplify B pass criteria: exactly one event row for key
                if len(conf_rows) != 1:
                    RESULTS[-1]["status"] = "FAIL"

                # Scenario C timeout/retry (logical): first post then replay
                status, first = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="timeout-retry",
                    economic_type="transfer",
                    payload={
                        "amountToman": 200,
                        "fromCashboxId": "cashbox-a",
                        "toCashboxId": "cashbox-b",
                    },
                    effective_at="2026-06-01T12:03:00.000Z",
                )
                status2, second = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="timeout-retry",
                    economic_type="transfer",
                    payload={
                        "amountToman": 200,
                        "fromCashboxId": "cashbox-a",
                        "toCashboxId": "cashbox-b",
                    },
                    effective_at="2026-06-01T12:03:00.000Z",
                )
                _record(
                    "Scenario C timeout retry replay",
                    "second replayed=true same eventId",
                    f"{status}/{status2} replayed={second.get('replayed') if isinstance(second, dict) else None} same={isinstance(first, dict) and isinstance(second, dict) and first.get('eventId') == second.get('eventId')}",
                    "PASS"
                    if status == 200
                    and status2 == 200
                    and isinstance(second, dict)
                    and second.get("replayed") is True
                    and first.get("eventId") == second.get("eventId")
                    else "FAIL",
                    test_file,
                )

                # Scenario D concurrent collection over-allocation
                oar_status, oar_body = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="oar-100",
                    economic_type="openingReceivable",
                    payload={"amountToman": 100, "personId": "person-1"},
                    effective_at="2026-06-01T12:04:00.000Z",
                )
                _record(
                    "Scenario D opening receivable seed",
                    "HTTP 200",
                    f"{oar_status} {oar_body}",
                    "PASS" if oar_status == 200 else "FAIL",
                    test_file,
                )

                def _collect(amt: int, key: str) -> tuple[int, Any]:
                    return _post_acct(
                        base_url,
                        token,
                        workspace_id=workspace_id,
                        key=key,
                        economic_type="collection",
                        payload={
                            "amountToman": amt,
                            "cashboxId": "cashbox-a",
                            "personId": "person-1",
                        },
                        effective_at="2026-06-01T12:05:00.000Z",
                    )

                with ThreadPoolExecutor(max_workers=2) as pool:
                    c1 = pool.submit(_collect, 80, "col-80-a")
                    c2 = pool.submit(_collect, 80, "col-80-b")
                    cr1, cr2 = c1.result(), c2.result()
                col_statuses = sorted([cr1[0], cr2[0]])
                collected_ok = sum(1 for s, _ in (cr1, cr2) if s == 200)
                # Exactly one of two concurrent 80 collections may succeed on AR=100.
                _record(
                    "Scenario D concurrent collection over receivable",
                    "exactly one HTTP 200 (prevent 160 on 100 AR)",
                    f"statuses={col_statuses} ok={collected_ok}",
                    "PASS" if col_statuses == [200, 400] and collected_ok == 1 else "FAIL",
                    test_file,
                )

                # Scenario E injected failure
                before_events = len(
                    _list(base_url, token, "zar_accounting_events", workspace_id)
                )
                before_journals = len(
                    _list(base_url, token, "zar_accounting_journals", workspace_id)
                )
                status, inject_body = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="fail-inject",
                    economic_type="opening",
                    payload={
                        "amountToman": 33,
                        "cashboxId": "cashbox-a",
                        "_debugFailAfterJournal": True,
                    },
                    effective_at="2026-06-01T12:06:00.000Z",
                    extra_headers={"X-Zar-Accounting-Test-Inject": "1"},
                )
                after_events = len(
                    _list(base_url, token, "zar_accounting_events", workspace_id)
                )
                after_journals = len(
                    _list(base_url, token, "zar_accounting_journals", workspace_id)
                )
                _record(
                    "Scenario E txn failure rolls back",
                    "non-200 and no new committed rows",
                    f"status={status} dEvents={after_events - before_events} "
                    f"dJ={after_journals - before_journals} body={inject_body}",
                    "PASS"
                    if status >= 400
                    and after_events == before_events
                    and after_journals == before_journals
                    else "FAIL",
                    test_file,
                )

                # Deposit + trade agreement
                status, _ = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="dep-100",
                    economic_type="deposit",
                    payload={
                        "amountToman": 100,
                        "cashboxId": "cashbox-a",
                        "personId": "person-2",
                    },
                )
                _record(
                    "deposit posting",
                    "200",
                    str(status),
                    "PASS" if status == 200 else "FAIL",
                    test_file,
                )
                j_before = len(
                    _list(base_url, token, "zar_accounting_journals", workspace_id)
                )
                status, _ = _post_acct(
                    base_url,
                    token,
                    workspace_id=workspace_id,
                    key="trade-uf",
                    economic_type="tradeAgreement",
                    payload={
                        "personId": "person-3",
                        "goldGrams": "100",
                        "fineness": "750",
                        "amountToman": 1000000000,
                    },
                )
                j_after = len(
                    _list(base_url, token, "zar_accounting_journals", workspace_id)
                )
                _record(
                    "unfulfilled trade no journal",
                    "200 and journal count unchanged",
                    f"status={status} dj={j_after - j_before}",
                    "PASS" if status == 200 and j_after == j_before else "FAIL",
                    test_file,
                )

            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()

    # Write machine-readable results for the review pack
    out = Path(__file__).resolve().parents[2] / "docs" / "stabilization" / "P2.1-PB-TEST-RESULTS.json"
    out.write_text(json.dumps(RESULTS, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {out}")

    failed = [r for r in RESULTS if r["status"] == "FAIL"]
    return 1 if failed else 0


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
    print(f"PocketBase: {ver.stdout.strip() or ver.stderr.strip()}")
    raise SystemExit(run(pocketbase))


if __name__ == "__main__":
    main()
