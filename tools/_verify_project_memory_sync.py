#!/usr/bin/env python3
"""Read-only consistency checks for the documentation gate (no CI/workflow edits)."""

from __future__ import annotations

import csv
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REG = ROOT / "docs" / "product" / "TITAN-GOLD-REQUIREMENTS.csv"
E0 = ROOT / "docs" / "stabilization" / "E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv"
CUR = ROOT / "docs" / "stabilization" / "TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv"
STATE = ROOT / "docs" / "product" / "TITAN-GOLD-PROJECT-STATE.md"

C5_HEAD = "7e68311653c24545f5bea643696b6a63f45f71e7"
C5_IMPL = "08281918b17bcd344ccaf3ea487cee3a73ca1fd7"

errors: list[str] = []
notes: list[str] = []


def load(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def main() -> int:
    reg = load(REG)
    e0 = load(E0)
    cur = load(CUR)
    if len(reg) != 153:
        errors.append(f"register count {len(reg)} != 153")
    if len(e0) != 153:
        errors.append(f"E0 matrix count {len(e0)} != 153")
    if len(cur) != 153:
        errors.append(f"current matrix count {len(cur)} != 153")

    reg_ids = [r["ID"] for r in reg]
    if len(set(reg_ids)) != 153:
        errors.append("duplicate IDs in register")
    e0_ids = [r["RequirementID"] for r in e0]
    cur_ids = [r["RequirementID"] for r in cur]
    if set(reg_ids) != set(e0_ids):
        errors.append("E0 IDs != register IDs")
    if set(reg_ids) != set(cur_ids):
        errors.append("current matrix IDs != register IDs")

    reg_by = {r["ID"]: r for r in reg}
    for row in cur:
        rid = row["RequirementID"]
        if row["InitialStatus"] != reg_by[rid]["InitialStatus"]:
            errors.append(f"{rid} InitialStatus mutated")
        if row["OriginalRequirement"] != reg_by[rid]["Requirement"]:
            errors.append(f"{rid} OriginalRequirement mutated")
        if row["OriginalAcceptanceCriteria"] != reg_by[rid]["AcceptanceCriteria"]:
            errors.append(f"{rid} AcceptanceCriteria mutated")
        if row["OwnerProductAcceptanceStatus"] != "NOT_ACCEPTED":
            errors.append(f"{rid} owner product acceptance not NOT_ACCEPTED")
        if row["ProductionReadiness"] != "NOT_READY":
            errors.append(f"{rid} production readiness not NOT_READY")

    # Spot-check open IDs
    cur_by = {r["RequirementID"]: r for r in cur}
    if cur_by["ACC-20"]["CoverageBucket"] != "BLOCKED_POLICY":
        errors.append("ACC-20 not BLOCKED_POLICY")
    if cur_by["ACC-21"]["CoverageBucket"] != "BLOCKED_POLICY":
        errors.append("ACC-21 not BLOCKED_POLICY")
    if cur_by["RPT-14"]["CoverageBucket"] != "DESIGN_ONLY":
        errors.append("RPT-14 not DESIGN_ONLY")
    if cur_by["GATE-06"]["CoverageBucket"] != "DESIGN_ONLY":
        errors.append("GATE-06 not DESIGN_ONLY")

    state = STATE.read_text(encoding="utf-8")
    for sha in (C5_HEAD, C5_IMPL):
        if sha not in state:
            errors.append(f"PROJECT-STATE missing SHA {sha}")

    required_paths = [
        "docs/product/TITAN-GOLD-PROJECT-STATE.md",
        "docs/stabilization/TITAN-GOLD-DOCUMENTATION-INVENTORY-2026-12-14.md",
        "docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md",
        "docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv",
        "docs/stabilization/TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md",
        "docs/stabilization/E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md",
        "docs/stabilization/E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv",
        "AGENTS.md",
        ".cursor/rules/titan-gold-product-sot.mdc",
    ]
    for rel in required_paths:
        if not (ROOT / rel).exists():
            errors.append(f"missing path {rel}")

    # No secrets patterns in new docs (lightweight)
    secretish = re.compile(r"(?i)(password\s*=\s*\S+|BEGIN (RSA |OPENSSH )?PRIVATE KEY|api[_-]?key\s*=\s*\S{8,})")
    for rel in required_paths:
        p = ROOT / rel
        if p.suffix.lower() in {".md", ".csv", ".mdc"} and p.exists():
            text = p.read_text(encoding="utf-8", errors="replace")
            if secretish.search(text):
                errors.append(f"possible secret pattern in {rel}")

    notes.append(f"register_ids={len(reg_ids)}")
    notes.append(f"current_buckets_ok=ACC-20/21/RPT-14/GATE-06")
    notes.append(f"c5_head={C5_HEAD}")
    notes.append(f"c5_impl={C5_IMPL}")

    print("NOTES:")
    for n in notes:
        print(" ", n)
    if errors:
        print("ERRORS:")
        for e in errors:
            print(" ", e)
        return 1
    print("OK: documentation consistency checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
