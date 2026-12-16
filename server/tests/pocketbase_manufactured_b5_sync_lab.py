"""Bootstrap disposable PocketBase labs for B5 manufactured sync roundtrips.

Runs compound Fixture P and staged sync against **separate** disposable
PocketBase instances so baselines, periods, and SID acquisitions never collide.

Production defaults remain disabled. Shared industry config remains E3.
"""

from __future__ import annotations

import argparse
import json
import os
import secrets
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from pocketbase_accounting_p2_1_test import (
    _enable_foundation,
    _free_port,
    _migrate,
    _request,
    _wait_for_health,
)
from pocketbase_manufactured_b5_support_test import (
    _enable_manufactured_dev,
    _seed_cashbox,
    _seed_catalog_snapshot,
    _seed_person,
)
from pocketbase_test_users import auth_superuser, ensure_superuser, signup_public_member

ROOT = Path(__file__).resolve().parents[2]


def _run_one_lab(
    *,
    pocketbase: Path,
    lab_out: Path,
    piece_id: str,
    snapshot_id: str,
    flutter_label: str,
    flutter_test: str,
    marker_name: str,
    skip_flutter: bool,
) -> None:
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    temp_root = Path(tempfile.mkdtemp(prefix="titan-b5-sync-"))
    data_dir = temp_root / "pb_data"
    migrations_dir = temp_root / "pb_migrations"
    hooks_dir = temp_root / "pb_hooks"
    log_path = temp_root / "pocketbase.log"
    shutil.copytree(ROOT / "server" / "pb_migrations", migrations_dir)
    shutil.copytree(ROOT / "server" / "pb_hooks", hooks_dir)
    _migrate(pocketbase, data_dir, migrations_dir)
    (data_dir / "zar_accounting_foundation.enabled").write_text("1", encoding="utf-8")
    (data_dir / "zar_accounting_test_inject.enabled").write_text("1", encoding="utf-8")
    (data_dir / "zar_manufactured_financial_dev.enabled").write_text(
        "1", encoding="utf-8"
    )
    super_password = ensure_superuser(pocketbase, data_dir)

    child_env = os.environ.copy()
    child_env["ZAR_ACCOUNTING_FOUNDATION"] = "1"
    child_env["ZAR_ACCOUNTING_TEST_INJECT"] = "1"
    child_env["ZAR_MANUFACTURED_FINANCIAL_DEV"] = "1"
    with log_path.open("w", encoding="utf-8") as log:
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
            _enable_manufactured_dev(base_url, admin_token)

            suffix = secrets.token_hex(6)
            email = f"b5sync-{suffix}@example.test"
            password = f"B5Sync-{suffix}-Aa1!"
            user_id, token = signup_public_member(
                base_url, email=email, password=password
            )
            status, workspace = _request(
                base_url,
                "POST",
                "/api/zar/bootstrap/workspace",
                body={"displayName": f"Manufactured B5 {flutter_label}"},
                token=token,
            )
            if status != 200:
                raise RuntimeError(f"bootstrap failed: {status} {workspace}")
            ws = str(workspace["workspaceId"])
            _seed_cashbox(base_url, token, ws, user_id, "main", suffix)
            _seed_person(base_url, token, ws, user_id, "sup-1", suffix)
            period_id = f"period-b5-sync-{suffix}"
            st_period, period_body = _request(
                base_url,
                "POST",
                "/api/zar/period/lock",
                token=token,
                body={
                    "workspaceId": ws,
                    "id": period_id,
                    "label": f"{flutter_label} open",
                    "startsAt": "2026-06-01T00:00:00.000Z",
                    "endsAt": "2026-06-30T23:59:59.000Z",
                    "locked": False,
                },
            )
            if st_period != 200:
                raise RuntimeError(f"period seed failed: {st_period} {period_body}")

            _seed_catalog_snapshot(
                base_url,
                token,
                ws,
                piece_id=piece_id,
                snapshot_id=snapshot_id,
                net="3.000",
                consideration="5000000",
            )

            lab = {
                "baseUrl": base_url,
                "token": token,
                "workspaceId": ws,
                "userId": user_id,
                "periodId": period_id,
                "startsAt": "2026-06-01T00:00:00.000Z",
                "endsAt": "2026-06-30T23:59:59.000Z",
                "pieceIdentityKey": f"mgold:piece:{piece_id}",
                "pricingSnapshotId": snapshot_id,
                "compoundPieceIdentityKey": f"mgold:piece:{piece_id}",
                "compoundPricingSnapshotId": snapshot_id,
                "supplierId": "sup-1",
                "cashboxId": "main",
                "note": "DEV fixture only — not production authorization",
            }
            lab_out.parent.mkdir(parents=True, exist_ok=True)
            lab_out.write_text(json.dumps(lab, indent=2), encoding="utf-8")
            print(f"WROTE {lab_out}")
            if skip_flutter:
                return
            flutter = shutil.which("flutter") or "flutter"
            print(f"RUN flutter {flutter_label}...")
            env = os.environ.copy()
            env["ZAR_B5_SYNC_LAB"] = str(lab_out)
            flutter_proc = subprocess.run(
                [flutter, "test", flutter_test],
                cwd=str(ROOT),
                env=env,
                check=False,
            )
            if flutter_proc.returncode != 0:
                raise RuntimeError(
                    f"flutter {flutter_label} failed with code {flutter_proc.returncode}"
                )
            marker = ROOT / "build" / "e2b5" / marker_name
            if not marker.is_file():
                raise RuntimeError(f"{marker_name} missing after flutter PASS")
            print(f"FLUTTER PASS marker={marker}")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=15)
            except Exception:
                proc.kill()
            shutil.rmtree(temp_root, ignore_errors=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pocketbase", required=True, type=Path)
    parser.add_argument(
        "--out",
        type=Path,
        default=ROOT / "build" / "e2b5" / "sync-lab.json",
    )
    parser.add_argument(
        "--hold-seconds",
        type=int,
        default=0,
        help="Optional extra hold after Flutter (default: run Flutter then exit).",
    )
    parser.add_argument(
        "--skip-flutter",
        action="store_true",
        help="Only write lab JSON and hold — do not invoke Flutter.",
    )
    args = parser.parse_args()
    pocketbase = args.pocketbase.resolve()
    out = args.out.resolve()
    out_compound = out.parent / "sync-lab-compound.json"

    # Compound first (historical order); each gets an isolated PB instance.
    _run_one_lab(
        pocketbase=pocketbase,
        lab_out=out_compound,
        piece_id="pCmp",
        snapshot_id="snap-cmp",
        flutter_label="compound Fixture P HTTP sync",
        flutter_test="test/accounting/zar_e2b5_fixture_p_compound_http_sync_test.dart",
        marker_name="compound-sync-result.json",
        skip_flutter=args.skip_flutter,
    )
    _run_one_lab(
        pocketbase=pocketbase,
        lab_out=out,
        piece_id="pSync",
        snapshot_id="snap-sync",
        flutter_label="staged sync roundtrip",
        flutter_test="test/accounting/zar_e2b5_manufactured_sync_roundtrip_test.dart",
        marker_name="sync-result.json",
        skip_flutter=args.skip_flutter,
    )
    if args.hold_seconds > 0:
        print(f"HOLD {args.hold_seconds}s...")
        time.sleep(args.hold_seconds)
    print("PASS manufactured B5 sync lab")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
