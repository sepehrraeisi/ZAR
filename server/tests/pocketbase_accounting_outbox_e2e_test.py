"""P2.2 offline outbox E2E against disposable PocketBase (HTTP).

Simulates: offline persist → process kill → reopen → drain → ack →
timeout retry replay → rejection remains inspectable.
"""
from __future__ import annotations

import argparse
import json
import os
import secrets
import shutil
import sqlite3
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

from pocketbase_test_users import ensure_superuser, signup_public_member

RESULTS: list[dict] = []


def _record(name: str, expected: str, actual: str, status: str) -> None:
    RESULTS.append(
        {
            "name": name,
            "expected": expected,
            "actual": actual,
            "status": status,
            "testFile": "server/tests/pocketbase_accounting_outbox_e2e_test.py",
        }
    )
    print(f"{status} {name}: {actual}")


def _request(base, method, path, token=None, body=None):
    data = None if body is None else json.dumps(body).encode()
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = token
    req = urllib.request.Request(base + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode()
            return resp.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, raw


def _wait(base, proc):
    for _ in range(80):
        if proc.poll() is not None:
            raise RuntimeError("pb died")
        try:
            st, _ = _request(base, "GET", "/api/health")
            if st == 200:
                return
        except Exception:
            pass
        time.sleep(0.25)
    raise RuntimeError("health timeout")


def _post(base, token, wsid, key, etype, payload, at="2026-06-01T12:00:00.000Z"):
    return _request(
        base,
        "POST",
        "/api/zar/accounting/post",
        token=token,
        body={
            "workspaceId": wsid,
            "idempotencyKey": key,
            "economicType": etype,
            "effectiveAt": at,
            "payload": payload,
        },
    )


def run(pocketbase: Path) -> int:
    root = Path(__file__).resolve().parents[2]
    port = 18333
    base = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory(prefix="titan-outbox-e2e-") as tmp:
        tmp_p = Path(tmp)
        data = tmp_p / "pb_data"
        mig = tmp_p / "pb_migrations"
        hooks = tmp_p / "pb_hooks"
        log = tmp_p / "pb.log"
        outbox_db = tmp_p / "outbox.sqlite"
        shutil.copytree(root / "server" / "pb_migrations", mig)
        shutil.copytree(root / "server" / "pb_hooks", hooks)
        subprocess.check_call(
            [str(pocketbase), "migrate", "up", f"--dir={data}", f"--migrationsDir={mig}"],
            cwd=str(root),
        )
        (data / "zar_accounting_foundation.enabled").write_text("1", encoding="utf-8")
        ensure_superuser(pocketbase, data)
        env = os.environ.copy()
        env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
        with log.open("w", encoding="utf-8") as lf:
            proc = subprocess.Popen(
                [
                    str(pocketbase),
                    "serve",
                    f"--http=127.0.0.1:{port}",
                    f"--dir={data}",
                    f"--migrationsDir={mig}",
                    f"--hooksDir={hooks}",
                    "--hooksWatch=false",
                ],
                cwd=str(root),
                stdout=lf,
                stderr=subprocess.STDOUT,
                env=env,
                text=True,
            )
            try:
                _wait(base, proc)
                suffix = secrets.token_hex(4)
                uid, token = signup_public_member(
                    base, email=f"ob-{suffix}@example.test", password=f"Ob-{suffix}-Aa1!"
                )
                st, ws = _request(
                    base,
                    "POST",
                    "/api/zar/bootstrap/workspace",
                    token=token,
                    body={"displayName": "Outbox E2E"},
                )
                assert st == 200, ws
                wsid = ws["workspaceId"]
                for cid in ("cashbox-a",):
                    st, body = _request(
                        base,
                        "POST",
                        "/api/zar/write/upsert",
                        token=token,
                        body={
                            "collection": "zar_cashboxes",
                            "id": cid,
                            "workspaceId": wsid,
                            "expectedRevision": 0,
                            "idempotencyKey": f"ob-cb-{cid}-{suffix}",
                            "data": {
                                "id": cid,
                                "name": cid,
                                "archived": False,
                                "createdAt": "2026-06-01T00:00:00.000Z",
                                "updatedAt": "2026-06-01T00:00:00.000Z",
                                "createdBy": uid,
                            },
                        },
                    )
                    assert st == 200, body
                st, body = _request(
                    base,
                    "POST",
                    "/api/zar/period/lock",
                    token=token,
                    body={
                        "workspaceId": wsid,
                        "id": "period-ob-open",
                        "label": "Outbox open June",
                        "startsAt": "2026-06-01T00:00:00.000Z",
                        "endsAt": "2026-06-30T23:59:59.000Z",
                        "locked": False,
                    },
                )
                assert st == 200, body

                # Local outbox simulation (SQLite file survives "process kill").
                # NOTE: This Python harness validates server replay against a disposable
                # SQLite outbox stand-in. The real Flutter ZarAccountingOutbox path is
                # covered by test/accounting/zar_accounting_p3a_corrections_test.dart
                # and (when PocketBase binary available) zar_accounting_app_outbox_e2e_test.dart.
                conn = sqlite3.connect(outbox_db)
                conn.execute(
                    """CREATE TABLE outbox(
                    id TEXT PRIMARY KEY,
                    status TEXT NOT NULL,
                    payload TEXT NOT NULL,
                    last_error TEXT
                  )"""
                )
                cmd = {
                    "workspaceId": wsid,
                    "idempotencyKey": "outbox-open-1",
                    "economicType": "opening",
                    "effectiveAt": "2026-06-01T12:00:00.000Z",
                    "payload": {"amountToman": 500, "cashboxId": "cashbox-a"},
                }
                conn.execute(
                    "INSERT INTO outbox(id,status,payload,last_error) VALUES (?,?,?,?)",
                    ("row-1", "pending", json.dumps(cmd), None),
                )
                conn.commit()
                conn.close()

                # Kill simulation: reopen DB, drain pending.
                conn = sqlite3.connect(outbox_db)
                row = conn.execute(
                    "SELECT id, payload FROM outbox WHERE status='pending'"
                ).fetchone()
                assert row is not None
                payload = json.loads(row[1])
                st1, body1 = _post(
                    base,
                    token,
                    wsid,
                    payload["idempotencyKey"],
                    payload["economicType"],
                    payload["payload"],
                    payload["effectiveAt"],
                )
                _record(
                    "outbox drain first post",
                    "200 replayed=false",
                    f"{st1} {body1}",
                    "PASS" if st1 == 200 and not body1.get("replayed") else "FAIL",
                )
                event_id = body1.get("eventId")
                conn.execute(
                    "UPDATE outbox SET status=? WHERE id=?",
                    ("acknowledged", row[0]),
                )
                conn.commit()

                # Timeout before ack: reset to pending and retry.
                conn.execute(
                    "UPDATE outbox SET status='pending' WHERE id=?",
                    (row[0],),
                )
                conn.commit()
                st2, body2 = _post(
                    base,
                    token,
                    wsid,
                    payload["idempotencyKey"],
                    payload["economicType"],
                    payload["payload"],
                    payload["effectiveAt"],
                )
                _record(
                    "outbox retry after timeout",
                    "200 replayed=true same event",
                    f"{st2} replayed={body2.get('replayed')} same={body2.get('eventId')==event_id}",
                    "PASS"
                    if st2 == 200
                    and body2.get("replayed") is True
                    and body2.get("eventId") == event_id
                    else "FAIL",
                )
                conn.execute(
                    "UPDATE outbox SET status='acknowledged' WHERE id=?",
                    (row[0],),
                )
                conn.commit()

                # Rejection path: keep inspectable.
                bad = {
                    "workspaceId": wsid,
                    "idempotencyKey": "outbox-bad",
                    "economicType": "opening",
                    "effectiveAt": "2026-06-01T12:00:00.000Z",
                    "payload": {"amountToman": 0, "cashboxId": "cashbox-a"},
                }
                conn.execute(
                    "INSERT INTO outbox(id,status,payload,last_error) VALUES (?,?,?,?)",
                    ("row-bad", "pending", json.dumps(bad), None),
                )
                conn.commit()
                st3, body3 = _post(
                    base,
                    token,
                    wsid,
                    bad["idempotencyKey"],
                    bad["economicType"],
                    bad["payload"],
                    bad["effectiveAt"],
                )
                err = body3.get("message") if isinstance(body3, dict) else str(body3)
                conn.execute(
                    "UPDATE outbox SET status=?, last_error=? WHERE id=?",
                    ("rejected", str(err), "row-bad"),
                )
                conn.commit()
                kept = conn.execute(
                    "SELECT status, last_error, payload FROM outbox WHERE id='row-bad'"
                ).fetchone()
                _record(
                    "server rejection keeps inspectable outbox row",
                    "rejected + payload retained",
                    f"{st3} status={kept[0]} err={kept[1]!r} payload_len={len(kept[2])}",
                    "PASS"
                    if st3 == 400 and kept[0] == "rejected" and kept[2]
                    else "FAIL",
                )

                # Exactly one server event for successful key.
                st, listed = _request(
                    base,
                    "GET",
                    f"/api/collections/zar_accounting_events/records?filter=(workspace='{wsid}')&perPage=200",
                    token=token,
                )
                items = listed.get("items") if isinstance(listed, dict) else []
                opens = [
                    i
                    for i in items
                    if i.get("idempotencyKey") == "outbox-open-1"
                ]
                _record(
                    "exactly one committed opening event",
                    "1 event",
                    f"count={len(opens)}",
                    "PASS" if len(opens) == 1 else "FAIL",
                )
                conn.close()
            finally:
                proc.terminate()
                try:
                    proc.wait(timeout=8)
                except Exception:
                    proc.kill()

    out = (
        Path(__file__).resolve().parents[2]
        / "docs"
        / "stabilization"
        / "P2.2-OUTBOX-E2E-RESULTS.json"
    )
    out.write_text(json.dumps(RESULTS, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {out}")
    return 1 if any(r["status"] == "FAIL" for r in RESULTS) else 0


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True)
    args = parser.parse_args()
    pb = Path(args.pocketbase).resolve()
    raise SystemExit(run(pb))


if __name__ == "__main__":
    main()
