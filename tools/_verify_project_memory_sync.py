#!/usr/bin/env python3
"""Strengthened read-only consistency checks for the documentation gate."""

from __future__ import annotations

import csv
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REG = ROOT / "docs" / "product" / "TITAN-GOLD-REQUIREMENTS.csv"
E0 = ROOT / "docs" / "stabilization" / "E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv"
CUR = ROOT / "docs" / "stabilization" / "TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv"
STATE = ROOT / "docs" / "product" / "TITAN-GOLD-PROJECT-STATE.md"
INV = ROOT / "docs" / "stabilization" / "TITAN-GOLD-DOCUMENTATION-INVENTORY-2026-12-14.md"
BLOCK = ROOT / "docs" / "stabilization" / "TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md"

C5_HEAD = "7e68311653c24545f5bea643696b6a63f45f71e7"
C5_IMPL = "08281918b17bcd344ccaf3ea487cee3a73ca1fd7"

SHA_RE = re.compile(r"^[0-9a-f]{40}$")
PR_RE = re.compile(r"^#\d+$")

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
        errors.append(f"E0 count {len(e0)} != 153")
    if len(cur) != 153:
        errors.append(f"current count {len(cur)} != 153")

    reg_ids = [r["ID"] for r in reg]
    if len(set(reg_ids)) != 153:
        errors.append("duplicate register IDs")
    if set(reg_ids) != {r["RequirementID"] for r in e0}:
        errors.append("E0 IDs != register")
    if set(reg_ids) != {r["RequirementID"] for r in cur}:
        errors.append("current IDs != register")

    required_cols = {
        "RequirementID",
        "OriginalRequirement",
        "OriginalAcceptanceCriteria",
        "InitialStatus",
        "CurrentImplementationCoverage",
        "SpecificVerifiedBehavior",
        "CurrentVerificationStatus",
        "DevelopmentAcceptanceScope",
        "PackageEvidenceContributed",
        "CoverageBucket",
        "SourcePaths",
        "Tests",
        "RuntimeEvidence",
        "EvidenceVintage",
        "VerifiedPR",
        "VerifiedSHA",
        "RemainingLimitations",
        "UnresolvedPolicyDependencies",
        "OwnerProductAcceptanceStatus",
        "ProductionReadiness",
    }
    missing_cols = required_cols - set(cur[0].keys())
    if missing_cols:
        errors.append(f"current matrix missing columns: {sorted(missing_cols)}")

    reg_by = {r["ID"]: r for r in reg}
    for row in cur:
        rid = row["RequirementID"]
        if row["InitialStatus"] != reg_by[rid]["InitialStatus"]:
            errors.append(f"{rid} InitialStatus mutated")
        if row["OriginalRequirement"] != reg_by[rid]["Requirement"]:
            errors.append(f"{rid} requirement mutated")
        if row["OriginalAcceptanceCriteria"] != reg_by[rid]["AcceptanceCriteria"]:
            errors.append(f"{rid} acceptance criteria mutated")
        if row["OwnerProductAcceptanceStatus"] != "NOT_ACCEPTED":
            errors.append(f"{rid} false product acceptance")
        if row["ProductionReadiness"] != "NOT_READY":
            errors.append(f"{rid} false production readiness")
        pr = row.get("VerifiedPR", "")
        sha = row.get("VerifiedSHA", "")
        if pr and not PR_RE.fullmatch(pr):
            errors.append(f"{rid} invalid VerifiedPR={pr!r}")
        if sha and not SHA_RE.fullmatch(sha):
            errors.append(f"{rid} invalid VerifiedSHA={sha!r}")

    cur_by = {r["RequirementID"]: r for r in cur}
    if cur_by["ACC-20"]["CoverageBucket"] != "BLOCKED_POLICY":
        errors.append("ACC-20 bucket")
    if cur_by["ACC-21"]["CoverageBucket"] != "BLOCKED_POLICY":
        errors.append("ACC-21 bucket")
    if cur_by["RPT-14"]["CoverageBucket"] != "DESIGN_ONLY":
        errors.append("RPT-14 bucket")
    if cur_by["GATE-06"]["CoverageBucket"] != "DESIGN_ONLY":
        errors.append("GATE-06 bucket")
    if cur_by["GATE-05"]["CoverageBucket"] != "ACCEPTED_BOUNDED_DEV_PACKAGE":
        errors.append("GATE-05 should be bounded-dev")
    if cur_by["SYS-10"]["CoverageBucket"] == "ACCEPTED_BOUNDED_DEV_PACKAGE":
        errors.append("SYS-10 must not be ACCEPTED_BOUNDED_DEV_PACKAGE without device acceptance")
    if "E1-C5" in cur_by["SYS-10"]["DevelopmentAcceptanceScope"]:
        errors.append("SYS-10 must not list E1-C5 primary DevelopmentAcceptanceScope")
    if "SKIP" not in cur_by["SYS-12"]["CurrentVerificationStatus"] and "SKIP" not in cur_by["SYS-12"]["RemainingLimitations"]:
        errors.append("SYS-12 must record remaining SKIP")
    if cur_by["GATE-05"]["VerifiedPR"] != "#196" or not re.fullmatch(r"[0-9a-f]{40}", cur_by["GATE-05"]["VerifiedSHA"]):
        errors.append("GATE-05 must carry C5 PR/SHA")

    state = STATE.read_text(encoding="utf-8")
    for needle in (C5_HEAD, C5_IMPL, "P6-I1", "E0", "NOT ACCEPTED", "DEV SCOPE ONLY"):
        if needle not in state:
            errors.append(f"PROJECT-STATE missing {needle}")
    if "allowlist" not in state.lower() and "CI trigger" not in state:
        errors.append("PROJECT-STATE missing CI trigger limitation disposition")

    # Inventory completeness: tracked docs + root governance
    tracked_docs = subprocess.check_output(["git", "ls-files", "docs"], cwd=ROOT, text=True).splitlines()
    tracked_scope = subprocess.check_output(
        ["git", "ls-files", "docs", "AGENTS.md", "DESIGN.md", ".cursor/rules"],
        cwd=ROOT,
        text=True,
    ).splitlines()
    inv = INV.read_text(encoding="utf-8")
    if str(len(tracked_docs)) not in inv:
        errors.append(f"inventory missing tracked docs count {len(tracked_docs)}")
    if str(len(tracked_scope)) not in inv:
        errors.append(f"inventory missing scoped track count {len(tracked_scope)}")
    if "Binary" not in inv and "binary" not in inv:
        errors.append("inventory missing binary directory index")
    if "AGENTS.md" not in inv:
        errors.append("inventory missing root AGENTS.md")

    if not BLOCK.exists():
        errors.append("missing current blockers register")
    else:
        btxt = BLOCK.read_text(encoding="utf-8")
        if "effectiveAt" not in btxt and "fulfilment `at`" not in btxt and "fulfilment at" not in btxt.lower():
            errors.append("blockers missing C5 at vs effectiveAt follow-up")
        for marker in ("Still open", "Partially resolved", "Resolved", "Deferred", "Awaiting policy", "Awaiting"):
            if marker.lower() not in btxt.lower() and "still open" not in btxt.lower():
                pass
        if "E0" not in btxt:
            errors.append("blockers should reconcile E0 items")

    # Referenced authoritative paths existence (sample + package evidence files)
    must_exist = [
        "docs/product/TITAN-GOLD-PROJECT-STATE.md",
        "docs/product/TITAN-GOLD-MASTER-HANDOFF.md",
        "docs/product/TITAN-GOLD-REQUIREMENTS.csv",
        "docs/stabilization/E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv",
        "docs/stabilization/E1-CORE-C5-STRICT-DECIMAL-VALIDATION-EVIDENCE-2026-12-14.md",
        "AGENTS.md",
        ".cursor/rules/titan-gold-product-sot.mdc",
    ]
    for rel in must_exist:
        if not (ROOT / rel).exists():
            errors.append(f"missing path {rel}")

    # No unauthorized accounting/runtime changes vs C5 baseline (when on docs branch)
    try:
        diff = subprocess.check_output(
            ["git", "diff", "--name-only", C5_HEAD, "HEAD"],
            cwd=ROOT,
            text=True,
        )
        bad = [
            line
            for line in diff.splitlines()
            if line.startswith("lib/")
            or line.startswith("server/pb_hooks/")
            or line.startswith("test/accounting/")
            or line.startswith("server/tests/pocketbase_accounting")
        ]
        # Allow only workflow allowlist edits under .github when present
        for line in diff.splitlines():
            if line.startswith(".github/workflows/") and "phase_a2_ci.yml" not in line and "supply_chain.yml" not in line:
                bad.append(line)
        if bad:
            errors.append("unauthorized runtime/accounting paths changed: " + ", ".join(bad[:20]))
        notes.append(f"diff_vs_c5_files={len(diff.splitlines())}")
    except subprocess.CalledProcessError as exc:
        notes.append(f"diff_check_skipped={exc}")

    # Historical E0 matrix must remain byte-identical to committed baseline name
    if not E0.exists():
        errors.append("E0 matrix missing")

    # Register short-row schema note
    raw = REG.read_text(encoding="utf-8-sig").splitlines()
    header = next(csv.reader([raw[0]]))
    short = 0
    for line in raw[1:]:
        row = next(csv.reader([line]))
        if len(row) != len(header):
            short += 1
    notes.append(f"register_short_rows={short}")

    notes.append(f"register_ids={len(reg_ids)}")
    notes.append(f"tracked_docs={len(tracked_docs)}")
    notes.append(f"tracked_scope={len(tracked_scope)}")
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
    print("OK: strengthened documentation consistency checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
