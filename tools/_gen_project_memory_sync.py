#!/usr/bin/env python3
"""Generate documentation-gate artifacts for project-memory sync (docs-only)."""

from __future__ import annotations

import csv
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "stabilization"

C5_ACCEPTED_HEAD = "7e68311653c24545f5bea643696b6a63f45f71e7"
C5_IMPL = "08281918b17bcd344ccaf3ea487cee3a73ca1fd7"
C5_PR = "#196"
C5_CI_PHASE = "49324160996"
C5_CI_SUPPLY = "49324160879"
C5_EVIDENCE = (
    "docs/stabilization/E1-CORE-C5-STRICT-DECIMAL-VALIDATION-EVIDENCE-2026-12-14.md; "
    "docs/stabilization/E1-CORE-C5-FINAL-REFERENTIAL-COST-INTEGRITY-EVIDENCE-2026-12-14.md; "
    "docs/stabilization/E1-CORE-C5-RESIDUAL-INTEGRITY-EVIDENCE-2026-12-14.md; "
    "docs/stabilization/E1-CORE-C5-CROSS-ENGINE-PARITY-EVIDENCE-2026-12-14.md"
)

# Accepted bounded development packages (immutable reviewed checkpoints).
ACCEPTED_PACKAGES = {
    "E1-A": {
        "sha": "d70521ffd8595e15a9889ae0c00908a96cb4b994",
        "pr": "#190",
        "ids": {"PRD-03", "ACC-22", "TX-19", "UX-22", "ACC-11"},
        "evidence": "docs/stabilization/E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md",
    },
    "E1-B": {
        "sha": "7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1",
        "pr": "#191",
        "ids": set(),  # layer boundaries — no product ID closed
        "evidence": "docs/stabilization/E1B-LAYER-BOUNDARIES-EVIDENCE-2026-12-12.md",
    },
    "E1-C1": {
        "sha": "7f7fd1b357cf59a44180708d5226fa5daba23ce0",
        "pr": "#192",
        "ids": {"ACC-01", "ACC-02", "ACC-06", "ACC-07", "ACC-08", "ACC-22", "ACC-23", "ACC-24"},
        "evidence": "docs/stabilization/E1-CORE-C1-INTEGRITY-EVIDENCE-2026-12-12.md",
    },
    "E1-C2": {
        "sha": "34acf6c2f28c2dd6d20b3d36fe6037abd67bd015",
        "pr": "#193",
        "ids": {"ACC-12", "ACC-13", "ACC-14", "ACC-15", "ACC-16", "ACC-17", "ACC-03", "ACC-04", "ACC-05"},
        "evidence": "docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md",
    },
    "E1-C3": {
        "sha": "edc2847749ea2166c29b5dd35675b7def3196d25",
        "pr": "#194",
        "ids": {"ACC-09", "ACC-10", "ACC-11", "ACC-18", "ACC-19", "TX-13"},
        "evidence": "docs/stabilization/E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md",
    },
    "E1-C4": {
        "sha": "ecca8618ebbda74f801200e620cd4edb5476e4e6",
        "pr": "#195",
        "ids": {
            "RPT-01", "RPT-02", "RPT-03", "RPT-04", "RPT-05", "RPT-06", "RPT-07", "RPT-08",
            "RPT-09", "RPT-10", "RPT-11", "RPT-12", "RPT-13",
            "CAP-01", "CAP-02", "CAP-03", "CAP-04", "CAP-05", "CAP-06", "ACC-24",
        },
        "evidence": "docs/stabilization/E1-CORE-C4-REPORTING-INTEGRITY-EVIDENCE-2026-12-14.md",
    },
    "E1-C5": {
        "sha": C5_IMPL,
        "reviewed_head": C5_ACCEPTED_HEAD,
        "pr": C5_PR,
        "ids": {
            "GATE-05",
            # Parity evidence spans ACC/RPT/CAP cores without product closure.
            "ACC-01", "ACC-02", "ACC-03", "ACC-04", "ACC-05", "ACC-06", "ACC-07", "ACC-08",
            "ACC-09", "ACC-10", "ACC-11", "ACC-12", "ACC-13", "ACC-14", "ACC-15", "ACC-16",
            "ACC-17", "ACC-18", "ACC-19", "ACC-22", "ACC-23", "ACC-24",
            "RPT-01", "RPT-02", "RPT-03", "RPT-04", "RPT-05", "RPT-06", "RPT-07", "RPT-08",
            "RPT-09", "RPT-10", "RPT-11", "RPT-12", "RPT-13",
            "CAP-01", "CAP-02", "CAP-03", "CAP-04", "CAP-05", "CAP-06",
            "SYS-03", "SYS-04", "SYS-07", "SYS-08", "SYS-09", "SYS-10", "SYS-11", "SYS-12",
        },
        "evidence": C5_EVIDENCE,
    },
}

POLICY_OPEN = {"ACC-20", "ACC-21", "FX-04", "SYS-17", "BIZ-06"}
DESIGN_ONLY = {"RPT-14", "UX-01", "GATE-06"}


def load_csv(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def map_lifecycle_to_bucket(lifecycle: str, initial: str, rid: str) -> str:
    if rid in POLICY_OPEN or initial == "DECISION":
        return "BLOCKED_POLICY"
    if rid in DESIGN_ONLY or initial == "DESIGN" or lifecycle == "DESIGN":
        return "DESIGN_ONLY"
    if initial == "REJECTED" or lifecycle == "REJECTED":
        return "DESIGN_ONLY"
    if lifecycle in {"MISSING", "ABSENT"}:
        return "NOT_IMPLEMENTED"
    if lifecycle in {"LAB_ONLY"}:
        return "PARTIAL_IMPLEMENTATION"
    if lifecycle in {"PARTIAL", "BASELINE", "UNVERIFIED"}:
        return "PARTIAL_IMPLEMENTATION"
    if lifecycle in {"VERIFIED", "TESTED"}:
        return "VERIFIED_DEV_EVIDENCE"
    return "PARTIAL_IMPLEMENTATION"


def packages_for(rid: str) -> list[str]:
    out = []
    for name, meta in ACCEPTED_PACKAGES.items():
        if rid in meta["ids"]:
            out.append(name)
    return out


def build_matrix() -> list[dict[str, str]]:
    register = load_csv(ROOT / "docs" / "product" / "TITAN-GOLD-REQUIREMENTS.csv")
    e0 = {
        r["RequirementID"]: r
        for r in load_csv(OUT / "E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv")
    }
    assert len(register) == 153, len(register)
    assert len(e0) == 153, len(e0)
    rows = []
    for reg in register:
        rid = reg["ID"]
        base = e0[rid]
        pkgs = packages_for(rid)
        bucket = map_lifecycle_to_bucket(base["LifecycleStatus"], reg["InitialStatus"], rid)
        if pkgs and bucket not in {"BLOCKED_POLICY", "DESIGN_ONLY", "NOT_IMPLEMENTED"}:
            # Bounded engineering packages accepted for development evidence only.
            bucket = "ACCEPTED_BOUNDED_DEV_PACKAGE"
        if rid == "RPT-14":
            bucket = "DESIGN_ONLY"
        if rid in {"ACC-20", "ACC-21"}:
            bucket = "BLOCKED_POLICY"
        if rid == "GATE-05" and "E1-C5" in pkgs:
            bucket = "ACCEPTED_BOUNDED_DEV_PACKAGE"
        if rid == "GATE-06":
            bucket = "DESIGN_ONLY"

        sha = ""
        pr = ""
        evidence = base.get("RuntimeEvidence", "")
        if "E1-C5" in pkgs:
            sha = C5_IMPL
            pr = C5_PR
            evidence = C5_EVIDENCE + f"; reviewed HEAD {C5_ACCEPTED_HEAD}; CI {C5_CI_PHASE}/{C5_CI_SUPPLY}"
        elif pkgs:
            # Prefer latest package that claims the ID.
            latest = pkgs[-1]
            sha = ACCEPTED_PACKAGES[latest]["sha"]
            pr = ACCEPTED_PACKAGES[latest]["pr"]
            evidence = ACCEPTED_PACKAGES[latest]["evidence"]

        target = base.get("EngineeringPackage", "")
        if rid.startswith(("GLD", "MLT", "FX", "COIN", "SLV", "JWL", "MIX")) or rid in {
            "TX-14", "TX-15", "TX-16", "TX-17", "TX-18", "PRD-04"
        }:
            target = "E2"
        if rid in POLICY_OPEN:
            target = "POLICY/R"
        if rid in {"RPT-14", "UX-01", "GATE-06"} or rid.startswith("UX-") and reg["InitialStatus"] == "DESIGN":
            if not target:
                target = "D"

        rows.append(
            {
                "RequirementID": rid,
                "OriginalRequirement": reg["Requirement"],
                "OriginalAcceptanceCriteria": reg["AcceptanceCriteria"],
                "Category": reg["Category"],
                "InitialStatus": reg["InitialStatus"],
                "CurrentImplementationCoverage": base["LifecycleStatus"],
                "DevelopmentAcceptanceScope": (
                    "; ".join(pkgs) + " — DEV SCOPE ONLY"
                    if pkgs
                    else "none"
                ),
                "CoverageBucket": bucket,
                "SourcePaths": base["SourcePathAndSymbol"],
                "Tests": base["ExactTestFileAndName"],
                "RuntimeEvidence": evidence,
                "VerifiedPR": pr or base.get("RemainingBlocker", ""),
                "VerifiedSHA": sha,
                "RemainingLimitations": base["MissingBehavior"],
                "UnresolvedPolicyDependencies": (
                    "ACC-20/ACC-21/FX/NRV/historical-WAC/open policy"
                    if rid.startswith(("ACC", "FX", "RPT", "CAP")) or rid in POLICY_OPEN
                    else base["RemainingBlocker"]
                ),
                "TargetEngineeringOrDesignPackage": target,
                "OwnerProductAcceptanceStatus": "NOT_ACCEPTED",
                "ProductionReadiness": "NOT_READY",
            }
        )
    return rows


def write_matrix(rows: list[dict[str, str]]) -> None:
    path = OUT / "TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv"
    fields = list(rows[0].keys())
    with path.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)
    # compact markdown summary
    counts = Counter(r["CoverageBucket"] for r in rows)
    md = OUT / "TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md"
    lines = [
        "# TITAN GOLD — Current Requirement Coverage Matrix (2026-12-14)",
        "",
        "**Authority:** Current documentation-gate coverage matrix. Preserves E0 corrected matrix as historical audit snapshot.",
        "**Not:** product acceptance, production readiness, or InitialStatus mutation.",
        "",
        f"- Register IDs: **{len(rows)}** (exact).",
        f"- InitialStatus values: preserved from `docs/product/TITAN-GOLD-REQUIREMENTS.csv`.",
        f"- E1-C5 accepted reviewed HEAD: `{C5_ACCEPTED_HEAD}`.",
        f"- E1-C5 implementation: `{C5_IMPL}` (Draft PR {C5_PR}).",
        f"- Historical E0 matrix: `docs/stabilization/E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv` (do not rewrite).",
        "",
        "## Coverage bucket counts",
        "",
        "| Bucket | Count |",
        "| --- | ---: |",
    ]
    for k, v in sorted(counts.items()):
        lines.append(f"| {k} | {v} |")
    lines += [
        "",
        "## Machine-readable matrix",
        "",
        "Full ID-by-ID rows: [`TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv`](./TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv).",
        "",
        "## Category meanings (do not conflate)",
        "",
        "- `NOT_IMPLEMENTED` — no meaningful implementation evidence.",
        "- `DESIGN_ONLY` — design/open visual or report design (e.g. RPT-14, GATE-06).",
        "- `PARTIAL_IMPLEMENTATION` — code/tests exist but incomplete vs acceptance criteria.",
        "- `VERIFIED_DEV_EVIDENCE` — verified tests without a bounded package acceptance.",
        "- `ACCEPTED_BOUNDED_DEV_PACKAGE` — engineering package accepted **DEV SCOPE ONLY**; OwnerProductAcceptanceStatus remains NOT_ACCEPTED.",
        "- `BLOCKED_POLICY` — accountant/owner policy decision required (ACC-20/21, etc.).",
        "- Owner product acceptance and production readiness are **separate columns** and remain NOT_ACCEPTED / NOT_READY for all 153 IDs in this gate.",
        "",
        "## Notable open IDs",
        "",
        "- ACC-20, ACC-21 — BLOCKED_POLICY.",
        "- RPT-14 — DESIGN_ONLY.",
        "- GATE-05 — ACCEPTED_BOUNDED_DEV_PACKAGE via E1-C5 (parity evidence); **not** product GATE acceptance.",
        "- GATE-06 — still open / DESIGN_ONLY.",
        "",
    ]
    md.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {path}")
    print(f"wrote {md}")
    print("buckets", dict(counts))


def build_inventory() -> None:
    docs = []
    for p in sorted((ROOT / "docs").rglob("*")):
        if not p.is_file():
            continue
        if p.suffix.lower() not in {".md", ".csv", ".html"}:
            continue
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        docs.append(rel)

    def classify(rel: str) -> tuple[str, str, str]:
        # purpose, authority, current/historical
        if rel.startswith("docs/product/TITAN-GOLD-REQUIREMENTS.csv"):
            return ("Requirement register (153 IDs)", "AUTHORITATIVE SoT", "CURRENT")
        if rel.startswith("docs/product/TITAN-GOLD-MASTER-HANDOFF.md"):
            return ("Master product handoff", "AUTHORITATIVE SoT", "CURRENT")
        if rel.startswith("docs/product/TITAN-GOLD-PROJECT-STATE.md"):
            return ("Canonical current-state / resume entry", "AUTHORITATIVE current-state", "CURRENT")
        if rel.startswith("docs/product/TITAN-GOLD-ENGINEERING-FIRST-ADR.md"):
            return ("Engineering-first delivery ADR", "AUTHORITATIVE ADR", "CURRENT")
        if rel.startswith("docs/product/TITAN-GOLD-ECC-CURSOR-WORKFLOW.md"):
            return ("ECC / Cursor Local workflow", "AUTHORITATIVE process", "CURRENT")
        if rel.startswith("docs/product/"):
            return ("Product / design / auth research or gate", "AUTHORITATIVE product family", "CURRENT")
        if "/superseded/" in rel:
            return ("Superseded / rejected audit artifact", "HISTORICAL only", "HISTORICAL")
        if "E0-CORRECTED" in rel:
            return ("E0 corrected planning baseline", "AUTHORITATIVE planning baseline", "CURRENT planning / NOT product complete")
        if "E1-CORE" in rel or "E1A-" in rel or "E1B-" in rel:
            return ("E1 package evidence / ECC fallback", "ACCEPTED-DEV evidence or NOT ACCEPTED draft", "CURRENT engineering evidence")
        if rel.endswith("HANDOFF.md") or "HANDOFF" in rel or "PROGRAMMER-HANDOFF" in rel or "NEXT-CHAT" in rel or "CODEX_HANDOFF" in rel:
            return ("Developer / chat handoff", "OPERATIONAL / possibly HISTORICAL", "CLASSIFY by date")
        if "ROADMAP" in rel or "BACKLOG" in rel or "BLOCKER" in rel or "WORK-QUEUE" in rel:
            return ("Roadmap / backlog / blockers", "PLANNING", "MIXED — prefer corrected + project-state")
        if "/design/" in rel:
            return ("Design review / preview", "DESIGN evidence", "CURRENT design (GATE-06 open)")
        if "RUNBOOK" in rel or "RESTORE" in rel or "DEPLOY" in rel or "INCIDENT" in rel:
            return ("Operational runbook / deploy evidence", "OPS", "CURRENT ops constraints; production dated separately")
        if "EVIDENCE" in rel:
            return ("Acceptance / test / deploy evidence", "EVIDENCE", "HISTORICAL or package-scoped")
        return ("Supporting documentation", "SUPPORTING", "REVIEW")

    lines = [
        "# TITAN GOLD — Documentation inventory (project-memory sync)",
        "",
        "**Gate:** Documentation & Project Memory Synchronization — NOT ACCEPTED pending independent review.",
        f"**Baseline accepted C5 reviewed HEAD:** `{C5_ACCEPTED_HEAD}`",
        f"**Baseline C5 implementation:** `{C5_IMPL}`",
        "",
        "Historical documents are preserved. Do not delete.",
        "",
        "| Path | Purpose | Authority | Classification | Last relevant checkpoint | Identified inconsistency | Required action |",
        "| --- | --- | --- | --- | --- | --- | --- |",
    ]
    for rel in docs:
        purpose, auth, clas = classify(rel)
        last = "see document header"
        inconsistency = "—"
        action = "preserve"
        if "E1-C5" in rel and "CROSS-ENGINE" in rel:
            inconsistency = "May still say NOT ACCEPTED at early SHA; superseded by later C5 acceptance + strict-decimal evidence"
            action = "add pointer to PROJECT-STATE + current C5 acceptance; preserve historical wording as dated"
        if rel.endswith("E0-CORRECTED-BACKLOG-2026-12-10.md") or rel.endswith("E1-CORE-ROADMAP-2026-12-12.md"):
            inconsistency = "Stale E1-C5 NOT ACCEPTED statements vs independent C5 acceptance"
            action = "amend current-state section; keep historical package rows"
        if "PROGRAMMER-HANDOFF" in rel or rel.endswith("docs/stabilization/HANDOFF.md") or "NEXT-CHAT" in rel or "CODEX_HANDOFF" in rel:
            inconsistency = "Could be mistaken for current development authority"
            action = "add dated historical banner + pointer to PROJECT-STATE"
        if rel.endswith("E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv"):
            action = "preserve as historical audit; current matrix is TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.*"
        lines.append(
            f"| `{rel}` | {purpose} | {auth} | {clas} | {last} | {inconsistency} | {action} |"
        )

    # root governance
    for rel, purpose in [
        ("AGENTS.md", "Agent onboarding / hard rules"),
        (".cursor/rules/titan-gold-product-sot.mdc", "Always-applied Cursor product SoT rule"),
        ("DESIGN.md", "Design system tokens / UI constraints"),
    ]:
        lines.append(
            f"| `{rel}` | {purpose} | AUTHORITATIVE governance | CURRENT | C5 accepted HEAD | must point to PROJECT-STATE | update read order without weakening rules |"
        )

    path = OUT / "TITAN-GOLD-DOCUMENTATION-INVENTORY-2026-12-14.md"
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {path} ({len(docs)} docs paths)")


if __name__ == "__main__":
    build_inventory()
    write_matrix(build_matrix())
