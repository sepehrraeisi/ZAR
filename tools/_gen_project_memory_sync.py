#!/usr/bin/env python3
"""Generate documentation-gate artifacts (corrected reconciliation; docs-only)."""

from __future__ import annotations

import csv
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "stabilization"

C5_ACCEPTED_HEAD = "7e68311653c24545f5bea643696b6a63f45f71e7"
C5_IMPL = "08281918b17bcd344ccaf3ea487cee3a73ca1fd7"
C5_PR = "#196"
C5_CI_PHASE = "49324160996"
C5_CI_SUPPLY = "49324160879"
E0_DATE = "2026-12-10"

# Primary accepted package membership (bounded DEV behaviors — not product closure).
PACKAGES: dict[str, dict] = {
    "E1-A": {
        "sha": "d70521ffd8595e15a9889ae0c00908a96cb4b994",
        "pr": "#190",
        "ids": {"PRD-03", "ACC-22", "TX-19", "UX-22", "ACC-11"},
        "evidence": "docs/stabilization/E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md",
        "date": "2026-12-11",
    },
    "E1-B": {
        "sha": "7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1",
        "pr": "#191",
        "ids": set(),
        "evidence": "docs/stabilization/E1B-LAYER-BOUNDARIES-EVIDENCE-2026-12-12.md",
        "date": "2026-12-12",
    },
    "E1-C1": {
        "sha": "7f7fd1b357cf59a44180708d5226fa5daba23ce0",
        "pr": "#192",
        "ids": {"ACC-01", "ACC-02", "ACC-06", "ACC-07", "ACC-08", "ACC-22", "ACC-23", "ACC-24"},
        "evidence": "docs/stabilization/E1-CORE-C1-INTEGRITY-EVIDENCE-2026-12-12.md",
        "date": "2026-12-12",
    },
    "E1-C2": {
        "sha": "34acf6c2f28c2dd6d20b3d36fe6037abd67bd015",
        "pr": "#193",
        "ids": {
            "ACC-12",
            "ACC-13",
            "ACC-14",
            "ACC-15",
            "ACC-16",
            "ACC-17",
            "ACC-03",
            "ACC-04",
            "ACC-05",
        },
        "evidence": "docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md",
        "date": "2026-12-12",
    },
    "E1-C3": {
        "sha": "edc2847749ea2166c29b5dd35675b7def3196d25",
        "pr": "#194",
        "ids": {"ACC-09", "ACC-10", "ACC-11", "ACC-18", "ACC-19", "TX-13"},
        "evidence": "docs/stabilization/E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md",
        "date": "2026-12-13",
    },
    "E1-C4": {
        "sha": "ecca8618ebbda74f801200e620cd4edb5476e4e6",
        "pr": "#195",
        "ids": {
            "RPT-01",
            "RPT-02",
            "RPT-03",
            "RPT-04",
            "RPT-05",
            "RPT-06",
            "RPT-07",
            "RPT-08",
            "RPT-09",
            "RPT-10",
            "RPT-11",
            "RPT-12",
            "RPT-13",
            "CAP-01",
            "CAP-02",
            "CAP-03",
            "CAP-04",
            "CAP-05",
            "CAP-06",
            "ACC-24",
        },
        "evidence": "docs/stabilization/E1-CORE-C4-REPORTING-INTEGRITY-EVIDENCE-2026-12-14.md",
        "date": "2026-12-14",
    },
    # C5 primary accepted scope matches independent review: GATE-05 parity package.
    "E1-C5": {
        "sha": C5_IMPL,
        "reviewed_head": C5_ACCEPTED_HEAD,
        "pr": C5_PR,
        "ids": {"GATE-05"},
        "evidence": (
            "docs/stabilization/E1-CORE-C5-CROSS-ENGINE-PARITY-EVIDENCE-2026-12-14.md; "
            "docs/stabilization/E1-CORE-C5-RESIDUAL-INTEGRITY-EVIDENCE-2026-12-14.md; "
            "docs/stabilization/E1-CORE-C5-FINAL-REFERENTIAL-COST-INTEGRITY-EVIDENCE-2026-12-14.md; "
            "docs/stabilization/E1-CORE-C5-STRICT-DECIMAL-VALIDATION-EVIDENCE-2026-12-14.md"
        ),
        "date": "2026-12-14",
    },
}

# C5 contributed cross-engine parity evidence without expanding accepted package scope.
C5_PARITY_SUPPORT_IDS = {
    "ACC-01",
    "ACC-02",
    "ACC-03",
    "ACC-04",
    "ACC-05",
    "ACC-06",
    "ACC-07",
    "ACC-08",
    "ACC-09",
    "ACC-10",
    "ACC-11",
    "ACC-12",
    "ACC-13",
    "ACC-14",
    "ACC-15",
    "ACC-16",
    "ACC-17",
    "ACC-18",
    "ACC-19",
    "ACC-22",
    "ACC-23",
    "ACC-24",
    "RPT-01",
    "RPT-02",
    "RPT-03",
    "RPT-04",
    "RPT-05",
    "RPT-06",
    "RPT-07",
    "RPT-08",
    "RPT-09",
    "RPT-10",
    "RPT-11",
    "RPT-12",
    "RPT-13",
    "CAP-01",
    "CAP-02",
    "CAP-03",
    "CAP-04",
    "CAP-05",
    "CAP-06",
    "SYS-03",
    "SYS-04",
    "SYS-07",
    "SYS-08",
    "SYS-09",
}

POLICY_OPEN = {"ACC-20", "ACC-21", "FX-04", "SYS-17", "BIZ-06"}
DESIGN_ONLY = {"RPT-14", "UX-01", "GATE-06"}

# E2-A primary IDs — DRAFT evidence only (package NOT ACCEPTED; not product closure).
E2A_DRAFT_IDS = {"PRD-04", "PRD-08", "PRD-09", "PRD-10", "PRD-11", "MIX-01"}
E2A_EVIDENCE = "docs/stabilization/E2A-INDUSTRY-CAPABILITIES-EVIDENCE-2026-12-14.md"
E2A_TESTS = (
    "test/industry/zar_e2a_industry_capabilities_test.dart; "
    "test/industry/zar_industry_adaptive_test.dart"
)

# Requirement-specific attention notes (semantic review; no invented evidence).
ATTENTION: dict[str, dict[str, str]] = {
    "PRD-04": {
        "specific": "E2-A DRAFT: six activities + 63 nonempty combinations at config boundary; mixed derived.",
        "gaps": "Five-path industry transaction acceptance not claimed; E2-B…G remain.",
        "current_verification": "DRAFT_E2A — config/domain evidence only; NOT ACCEPTED",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pkg_evidence": E2A_EVIDENCE,
    },
    "PRD-08": {
        "specific": "E2-A DRAFT: typed ZarIndustryConfigurationAuthority separates profile/assets/UX from permissions/policy.",
        "gaps": "Not all screens migrated off any remaining hardcoded paths.",
        "current_verification": "DRAFT_E2A — typed authority; NOT ACCEPTED",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pkg_evidence": E2A_EVIDENCE,
    },
    "PRD-09": {
        "specific": "E2-A DRAFT: runtime activity/asset/order/UX changes with zero financial mutation (Fixture A).",
        "gaps": "Multi-device shared workspace config sync not implemented (no PB CAS field).",
        "current_verification": "DRAFT_E2A — durable local prefs; NOT ACCEPTED",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pkg_evidence": E2A_EVIDENCE,
    },
    "PRD-10": {
        "specific": "E2-A DRAFT: disable keeps history/visibility; Fixture A/B EUR obligations/inventory.",
        "gaps": "Full product cashbox UI proof across all surfaces still open.",
        "current_verification": "DRAFT_E2A — disable/history integrity; NOT ACCEPTED",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pkg_evidence": E2A_EVIDENCE,
    },
    "PRD-11": {
        "specific": "E2-A DRAFT: configured vs operational readiness; undeveloped/roadmap not fullyOperational.",
        "gaps": "Specialized industry workflows still undeveloped (E2-B…G).",
        "current_verification": "DRAFT_E2A — readiness honesty; NOT ACCEPTED",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pkg_evidence": E2A_EVIDENCE,
    },
    "MIX-01": {
        "specific": "E2-A DRAFT: mixed derived composition; ledger unchanged; capability query for mixed.",
        "gaps": "Dashboard/Quick Add visual composition not built (no final UI).",
        "current_verification": "DRAFT_E2A — mixed config; NOT ACCEPTED",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pkg_evidence": E2A_EVIDENCE,
    },

    "SYS-10": {
        "specific": "Historical multi-device soak / CAS evidence; independent current Android+Windows acceptance not re-verified in E1-C5.",
        "gaps": "Windows continuous second-device parity and current dual-device acceptance remain open (E3).",
        "current_verification": "INCOMPLETE — historical soak only; not current device acceptance",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
    },
    "SYS-11": {
        "specific": "v11 codec/tests exist; full prefs/cost/coin/receipts/audit/pending roundtrip + secret scrub not closed as product acceptance.",
        "gaps": "Complete backup v11 requirement vs partial suite; scrub audit incomplete.",
        "current_verification": "INCOMPLETE — partial suite; E0/historical evidence dated",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
    },
    "SYS-12": {
        "specific": "Restore/reauth routes and lab drain test exist; live drain remains SKIP without lab credentials — SKIP is not PASS.",
        "gaps": "Live 0→1→1 independent backup drain + owner reauth proof still gated on lab credentials.",
        "current_verification": "INCOMPLETE — remaining live SKIP",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
    },
    "ACC-11": {
        "specific": "E1-A/C3: canPostManualJournal + controlled posting guards / corrections path; professional account-management UI incomplete.",
        "gaps": "Pro account-management UI/audit completeness vs permission bit + engine guards.",
        "current_verification": "PARTIAL — engine/guards DEV-accepted; requirement UI/audit incomplete",
        "bucket": "PARTIAL_IMPLEMENTATION",
        "policy": "",
        "pr": "#194",
        "sha": "edc2847749ea2166c29b5dd35675b7def3196d25",
        "pkg_evidence": "docs/stabilization/E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md; docs/stabilization/E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md",
    },
    "TX-13": {
        "specific": "E1-C3: sale/purchase return and correction posting with original-cost reversal boundaries; physical movement retention under accepted contracts.",
        "gaps": "Full ops return UX and every instrument path not product-closed; historical WAC/backdated policies still open.",
        "current_verification": "BOUNDED_DEV — C3 corrections/returns",
        "bucket": "ACCEPTED_BOUNDED_DEV_PACKAGE",
        "policy": "historical-WAC / backdated correction policy still open",
        "pr": "#194",
        "sha": "edc2847749ea2166c29b5dd35675b7def3196d25",
        "pkg_evidence": "docs/stabilization/E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md",
    },
    "ACC-14": {
        "specific": "E1-C2: exact mesghal/gram and fineness conversion helpers; identity preservation under asset posting validation.",
        "gaps": "Silent-identity product audits across all UI surfaces still open.",
        "current_verification": "BOUNDED_DEV — C2 exact arithmetic",
        "bucket": "ACCEPTED_BOUNDED_DEV_PACKAGE",
        "policy": "",
        "pr": "#193",
        "sha": "34acf6c2f28c2dd6d20b3d36fe6037abd67bd015",
        "pkg_evidence": "docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md",
    },
    "ACC-15": {
        "specific": "E1-C2: moving WAC / homogeneous cost pools under accepted lab/engine contracts; restart/persist tests in package evidence.",
        "gaps": "Historical WAC reconstruction and day-rate prohibition as full product policy remain open.",
        "current_verification": "BOUNDED_DEV — C2 WAC boundaries; historical policy open",
        "bucket": "ACCEPTED_BOUNDED_DEV_PACKAGE",
        "policy": "historical WAC reconstruction policy open",
        "pr": "#193",
        "sha": "34acf6c2f28c2dd6d20b3d36fe6037abd67bd015",
        "pkg_evidence": "docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md",
    },
    "ACC-16": {
        "specific": "E1-C2: matched/validZero/missing COGS gates; missing carrying rejected; explicit zero preserved; no silent zero-COGS substitution. C5 parity support only.",
        "gaps": "Zero-COGS return policy and mixed-cost purchase-return policy remain blocked.",
        "current_verification": "BOUNDED_DEV — C2 COGS boundaries; policy exceptions open; C5 parity support only",
        "bucket": "ACCEPTED_BOUNDED_DEV_PACKAGE",
        "policy": "zero-COGS return; mixed-cost purchase return",
        "pr": "#193",
        "sha": "34acf6c2f28c2dd6d20b3d36fe6037abd67bd015",
        "pkg_evidence": "docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md",
    },
    "GATE-05": {
        "specific": "E1-C5 DEV: Dart↔PB 34/108 aggregate/semantic 34; hydration 34; rejection 19; corruption 13/13; flutter-checks sync=PASS on accepted C5 HEAD.",
        "gaps": "Full product GATE-05 acceptance (confirmed fulfilment/custody/no book-substitution across product UI) remains open.",
        "current_verification": "BOUNDED_DEV — C5 parity package accepted; product GATE open",
        "bucket": "ACCEPTED_BOUNDED_DEV_PACKAGE",
        "policy": "",
        "pr": C5_PR,
        "sha": C5_IMPL,
        "pkg_evidence": PACKAGES["E1-C5"]["evidence"]
        + f"; reviewed HEAD {C5_ACCEPTED_HEAD}; CI {C5_CI_PHASE}/{C5_CI_SUPPLY}",
    },
}


def load_csv(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def packages_touching(rid: str) -> list[str]:
    return [name for name, meta in PACKAGES.items() if rid in meta["ids"]]


def map_bucket(lifecycle: str, initial: str, rid: str, primary_pkgs: list[str]) -> str:
    if rid in ATTENTION and ATTENTION[rid].get("bucket"):
        return ATTENTION[rid]["bucket"]
    if rid in POLICY_OPEN or initial == "DECISION":
        return "BLOCKED_POLICY"
    if rid in DESIGN_ONLY or initial in {"DESIGN", "REJECTED"} or lifecycle in {"DESIGN", "REJECTED"}:
        return "DESIGN_ONLY"
    if lifecycle in {"MISSING", "ABSENT"}:
        return "NOT_IMPLEMENTED"
    # Primary package membership may justify bounded-dev bucket only when not missing/design/policy.
    if primary_pkgs and lifecycle not in {"MISSING", "ABSENT"}:
        return "ACCEPTED_BOUNDED_DEV_PACKAGE"
    if lifecycle == "LAB_ONLY":
        return "PARTIAL_IMPLEMENTATION"
    if lifecycle in {"PARTIAL", "BASELINE", "UNVERIFIED"}:
        return "PARTIAL_IMPLEMENTATION"
    if lifecycle in {"VERIFIED", "TESTED"}:
        return "VERIFIED_DEV_EVIDENCE"
    return "PARTIAL_IMPLEMENTATION"


def policy_deps(rid: str, base_blocker: str, attention_policy: str) -> str:
    if attention_policy:
        return attention_policy
    if rid in POLICY_OPEN:
        return f"{rid} open decision"
    if rid in {"ACC-15", "ACC-16", "ACC-18", "TX-13"}:
        return "historical-WAC / correction / return policy as applicable"
    if rid.startswith("FX") or rid == "FX-04":
        return "formal FX policy (FX-04) open"
    # Do not assign policy via broad ACC/RPT/CAP prefix matching.
    return base_blocker if base_blocker and base_blocker not in {"—", "-"} else ""


def build_matrix() -> tuple[list[dict[str, str]], dict]:
    register = load_csv(ROOT / "docs" / "product" / "TITAN-GOLD-REQUIREMENTS.csv")
    e0_rows = load_csv(OUT / "E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv")
    e0 = {r["RequirementID"]: r for r in e0_rows}
    assert len(register) == 153, len(register)
    assert len(e0) == 153, len(e0)

    # Pre-existing register schema-quality: short CSV rows (missing trailing empty field).
    raw_lines = (ROOT / "docs" / "product" / "TITAN-GOLD-REQUIREMENTS.csv").read_text(
        encoding="utf-8-sig"
    ).splitlines()
    header = next(csv.reader([raw_lines[0]]))
    short_ids = []
    for line in raw_lines[1:]:
        row = next(csv.reader([line]))
        if len(row) != len(header) and row:
            short_ids.append(row[0])

    rows: list[dict[str, str]] = []
    for reg in register:
        rid = reg["ID"]
        base = e0[rid]
        primary = packages_touching(rid)
        attn = ATTENTION.get(rid, {})

        bucket = map_bucket(base["LifecycleStatus"], reg["InitialStatus"], rid, primary)

        # Evidence: retain historical E0 unless package/attention supplies dated package evidence.
        historical = (
            f"[HISTORICAL E0 {E0_DATE}] runtime={base.get('RuntimeEvidence', '')}"
        )
        pkg_ev_parts = []
        for name in primary:
            meta = PACKAGES[name]
            pkg_ev_parts.append(f"[PACKAGE {name} {meta['date']}] {meta['evidence']}")
        if rid in C5_PARITY_SUPPORT_IDS:
            pkg_ev_parts.append(
                f"[C5 PARITY SUPPORT — not expanded package acceptance] "
                f"cross-engine parity fixtures on HEAD {C5_ACCEPTED_HEAD} / impl {C5_IMPL} ({C5_PR})"
            )
        if attn.get("pkg_evidence"):
            pkg_ev_parts.append(f"[ATTENTION REVIEW] {attn['pkg_evidence']}")

        runtime = "; ".join(pkg_ev_parts) if pkg_ev_parts else historical
        if pkg_ev_parts:
            runtime = runtime + "; " + historical

        # PR/SHA: only real references.
        pr = attn.get("pr", "")
        sha = attn.get("sha", "")
        if not pr and primary:
            # Prefer latest primary package PR (not C5 support-only).
            latest = primary[-1]
            pr = PACKAGES[latest]["pr"]
            sha = PACKAGES[latest]["sha"]
        if rid == "GATE-05":
            pr = C5_PR
            sha = C5_IMPL

        specific = attn.get("specific") or base.get("IndependentExpectedScenario", "")
        gaps = attn.get("gaps") or base.get("MissingBehavior", "")
        current_ver = attn.get("current_verification") or (
            f"BOUNDED_DEV via {', '.join(primary)}"
            if primary
            else f"UNVERIFIED_CURRENT — retain E0 {E0_DATE} evidence only"
        )
        if rid in C5_PARITY_SUPPORT_IDS and "E1-C5" not in primary:
            scope = (
                (", ".join(primary) + " — DEV SCOPE ONLY; " if primary else "")
                + "E1-C5 contributed parity evidence only (not package-scope expansion)"
            )
        elif primary:
            scope = ", ".join(primary) + " — DEV SCOPE ONLY (not product acceptance)"
        elif rid in E2A_DRAFT_IDS:
            scope = "E2-A DRAFT — NOT ACCEPTED (bounded evidence only; not product acceptance)"
        else:
            scope = "none"
        if rid in E2A_DRAFT_IDS and attn.get("pkg_evidence"):
            # Ensure draft evidence listed even without accepted package membership.
            if not any("E2A" in p or "E2-A" in p for p in pkg_ev_parts):
                pkg_ev_parts.append(f"[DRAFT E2-A] {E2A_EVIDENCE}; tests={E2A_TESTS}")
                runtime = "; ".join(pkg_ev_parts) + "; " + historical

        target = base.get("EngineeringPackage", "")
        if rid.startswith(("GLD", "MLT", "FX", "COIN", "SLV", "JWL", "MIX")) or rid in {
            "TX-14",
            "TX-15",
            "TX-16",
            "TX-17",
            "TX-18",
            "PRD-04",
        }:
            target = "E2"
        if rid in POLICY_OPEN:
            target = "POLICY/R"
        if rid in DESIGN_ONLY:
            target = "D" if rid != "GATE-06" else "D/GATE-06"

        rows.append(
            {
                "RequirementID": rid,
                "OriginalRequirement": reg["Requirement"],
                "OriginalAcceptanceCriteria": reg["AcceptanceCriteria"],
                "Category": reg["Category"],
                "InitialStatus": reg["InitialStatus"],
                "CurrentImplementationCoverage": base["LifecycleStatus"],
                "SpecificVerifiedBehavior": specific,
                "CurrentVerificationStatus": current_ver,
                "DevelopmentAcceptanceScope": scope,
                "PackageEvidenceContributed": "; ".join(pkg_ev_parts) if pkg_ev_parts else "none",
                "CoverageBucket": bucket,
                "SourcePaths": base["SourcePathAndSymbol"],
                "Tests": base["ExactTestFileAndName"],
                "RuntimeEvidence": runtime,
                "EvidenceVintage": (
                    f"package:{','.join(primary)}" if primary else f"historical-E0-{E0_DATE}"
                ),
                "VerifiedPR": pr,
                "VerifiedSHA": sha,
                "RemainingLimitations": gaps,
                "UnresolvedPolicyDependencies": policy_deps(
                    rid, base.get("RemainingBlocker", ""), attn.get("policy", "")
                ),
                "TargetEngineeringOrDesignPackage": target,
                "OwnerProductAcceptanceStatus": "NOT_ACCEPTED",
                "ProductionReadiness": "NOT_READY",
            }
        )

    meta = {
        "register_short_rows": short_ids,
        "header_cols": len(header),
    }
    return rows, meta


def write_matrix(rows: list[dict[str, str]], meta: dict) -> None:
    path = OUT / "TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv"
    fields = list(rows[0].keys())
    with path.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)

    counts = Counter(r["CoverageBucket"] for r in rows)
    non_pr = sum(1 for r in rows if r["VerifiedPR"] and not re.fullmatch(r"#\d+", r["VerifiedPR"]))
    empty_pr = sum(1 for r in rows if not r["VerifiedPR"])
    md = OUT / "TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md"
    lines = [
        "# TITAN GOLD — Current Requirement Coverage Matrix (2026-12-14)",
        "",
        "**Authority:** Current documentation-gate coverage matrix after evidence-traceability correction.",
        "**Not:** product acceptance, production readiness, completion percentages, or InitialStatus mutation.",
        "",
        f"- Register IDs: **{len(rows)}** unique.",
        f"- InitialStatus / original requirement / acceptance criteria: preserved from register.",
        f"- Historical E0 matrix preserved: `E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv` (audit snapshot {E0_DATE}).",
        f"- E1-C5 primary accepted scope: **GATE-05** DEV ONLY @ reviewed `{C5_ACCEPTED_HEAD}` / impl `{C5_IMPL}` ({C5_PR}).",
        f"- C5 parity support IDs receive contributed evidence without silent package-scope expansion.",
        f"- Register schema-quality (pre-existing): {len(meta['register_short_rows'])} rows have {meta['header_cols']-1} fields vs {meta['header_cols']} header columns ({', '.join(meta['register_short_rows'])}). Recorded only — meanings not rewritten.",
        "",
        "## Coverage bucket counts (not product completion %)",
        "",
        "| Bucket | Count |",
        "| --- | ---: |",
    ]
    for k, v in sorted(counts.items()):
        lines.append(f"| {k} | {v} |")
    lines += [
        "",
        f"- VerifiedPR empty/unverified rows: {empty_pr}",
        f"- VerifiedPR non-`#N` values (must be 0): {non_pr}",
        "",
        "## Attention examples (semantic)",
        "",
        "- **SYS-10** — historical soak ≠ current Android/Windows acceptance.",
        "- **SYS-11** — partial v11 suite ≠ complete backup requirements.",
        "- **SYS-12** — live SKIP remaining; SKIP ≠ PASS.",
        "- **ACC-11** — PARTIAL: controlled journal guards DEV-accepted; Pro account UI incomplete (package ≠ full requirement).",
        "- **TX-13** — C3 returns/corrections bounded; historical policies open.",
        "- **ACC-14/15/16** — C2 exact/WAC/COGS boundaries (retain C2 PR/SHA); C5 parity support only; historical/zero-COGS policies open.",
        "- **GATE-05** — sole C5 primary accepted ID (DEV); product GATE still open.",
        "",
        "CSV: [`TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv`](./TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv).",
        "",
    ]
    md.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {path}")
    print(f"wrote {md}")
    print("buckets", dict(counts), "non_pr", non_pr, "empty_pr", empty_pr)


def tracked_docs() -> list[str]:
    out = subprocess.check_output(["git", "ls-files", "docs", "AGENTS.md", "DESIGN.md", ".cursor/rules"], cwd=ROOT, text=True)
    return [line.replace("\\", "/") for line in out.splitlines() if line]


def build_inventory() -> None:
    files = tracked_docs()
    # Group large binary/design asset directories
    groups: dict[str, list[str]] = defaultdict(list)
    singles: list[str] = []
    binary_ext = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".xml"}
    for rel in files:
        p = Path(rel)
        if p.suffix.lower() in binary_ext:
            parent = str(p.parent).replace("\\", "/")
            groups[parent].append(rel)
        else:
            singles.append(rel)

    lines = [
        "# TITAN GOLD — Documentation inventory (project-memory sync, corrected)",
        "",
        "**Gate:** Documentation & Project Memory Synchronization — NOT ACCEPTED pending independent review.",
        f"**Baseline accepted C5 reviewed HEAD:** `{C5_ACCEPTED_HEAD}`",
        f"**Baseline C5 implementation:** `{C5_IMPL}`",
        "",
        f"- Tracked under `docs/` only (`git ls-files docs`): **{sum(1 for f in files if f.startswith('docs/'))}**",
        f"- Tracked paths in inventory scope (`git ls-files docs` + `AGENTS.md` + `DESIGN.md` + `.cursor/rules`): **{len(files)}**",
        f"- Individual non-binary entries tabulated below; binary/design asset directories summarized.",
        "- Classification uses path + header inspection for authoritative governance docs; filename-only notes are marked as such.",
        "- Untracked local `.tmp-*` / device dump copies are excluded (not in `git ls-files`).",
        "",
        "## Binary / design asset directory index",
        "",
        "| Directory | File count | Purpose | Authority |",
        "| --- | ---: | --- | --- |",
    ]
    for parent, items in sorted(groups.items()):
        purpose = "Design/device visual artifacts"
        auth = "EVIDENCE / DESIGN"
        if "rejected" in parent.lower() or "superseded" in parent.lower():
            purpose = "Rejected/superseded comparison artifacts"
            auth = "HISTORICAL"
        if "p6-i1-device" in parent or "device" in parent.lower():
            purpose = "Device QA captures / UI dumps"
            auth = "EVIDENCE — lab/device; not product acceptance"
        if "/design/" in parent:
            purpose = "P6 design images / tokens / previews"
            auth = "DESIGN (GATE-06 open)"
        lines.append(f"| `{parent}/` | {len(items)} | {purpose} | {auth} |")

    lines += [
        "",
        "## Individual tracked documents",
        "",
        "| Path | Purpose | Authority | Classification | Checkpoint / date note | Inconsistency | Action |",
        "| --- | --- | --- | --- | --- | --- | --- |",
    ]

    def classify(rel: str) -> tuple[str, str, str, str, str, str]:
        purpose, auth, clas = "Supporting documentation", "SUPPORTING", "REVIEW"
        last, inconsistency, action = "see header", "—", "preserve"
        text_head = ""
        path = ROOT / rel
        if path.suffix.lower() in {".md", ".csv", ".txt", ".json", ".mdc"} and path.exists():
            try:
                text_head = path.read_text(encoding="utf-8", errors="replace")[:1200]
            except OSError:
                text_head = ""
        if "TITAN-GOLD-PROJECT-STATE" in rel:
            return (
                "Canonical current-state / resume",
                "AUTHORITATIVE current-state",
                "CURRENT",
                "docs gate",
                "—",
                "keep canonical",
            )
        if "TITAN-GOLD-REQUIREMENTS.csv" in rel:
            return (
                "Requirement register (153 IDs)",
                "AUTHORITATIVE SoT",
                "CURRENT",
                "registered 2026-12-09",
                "13 short CSV rows (pre-existing schema quality)",
                "record only; do not rewrite meanings",
            )
        if "MASTER-HANDOFF" in rel:
            return ("Master product handoff", "AUTHORITATIVE SoT", "CURRENT", "header dates", "—", "keep + Project State pointer")
        if "ENGINEERING-FIRST-ADR" in rel:
            return ("Engineering-first ADR", "AUTHORITATIVE ADR", "CURRENT + later amendment 2026-12-14", "2026-12-10", "—", "amendments only")
        if "ECC-CURSOR" in rel:
            return ("ECC workflow", "AUTHORITATIVE process", "CURRENT", "ECC FALLBACK", "—", "preserve FALLBACK honesty")
        if rel == "AGENTS.md" or rel.endswith("titan-gold-product-sot.mdc") or rel == "DESIGN.md":
            return ("Agent/design governance", "AUTHORITATIVE governance", "CURRENT", "docs gate", "—", "do not weaken rules")
        if "/superseded/" in rel:
            return ("Superseded audit artifact", "HISTORICAL", "HISTORICAL", "see folder", "—", "preserve")
        if "E0-CORRECTED" in rel:
            return ("E0 corrected planning baseline", "PLANNING baseline", "CURRENT planning / NOT product complete", E0_DATE, "—", "preserve as audit")
        if "E1-CORE-C5" in rel or "E1A-" in rel or "E1B-" in rel or "E1-CORE-C" in rel:
            clas = "ENGINEERING evidence"
            auth = "ACCEPTED-DEV evidence (package-scoped)"
            if "NOT ACCEPTED" in text_head and "Later decision" not in text_head and "E1-C5" in rel:
                inconsistency = "historical NOT ACCEPTED line may remain; later decision banners required"
                action = "banner + Project State"
            return ("E1 package evidence / ECC fallback", auth, clas, "package SHA in file", inconsistency, action)
        if "HANDOFF" in rel or "NEXT-CHAT" in rel or "CODEX_HANDOFF" in rel:
            return ("Historical handoff", "OPS/HISTORICAL", "HISTORICAL snapshot", "dated banner", "not current authority", "pointer to Project State")
        if "CURRENT-COVERAGE" in rel or "DOCUMENTATION-INVENTORY" in rel or "CURRENT-BLOCKERS" in rel or "DOCUMENTATION-GATE" in rel:
            return ("Documentation gate artifact", "CURRENT governance", "CURRENT", "docs gate", "—", "review with gate")
        if "E2-INDUSTRY" in rel:
            return ("E2 proposal only", "PROPOSAL", "NOT AUTHORIZED", "2026-12-14", "—", "do not implement from this alone")
        if rel.endswith(".json"):
            return ("JSON verification / fixture evidence", "EVIDENCE", "HISTORICAL or package", "filename date", "filename classification", "preserve")
        if rel.endswith(".txt"):
            return ("TXT test/output evidence", "EVIDENCE", "HISTORICAL", "filename date", "filename classification", "preserve")
        if "/design/" in rel:
            return ("Design review / tokens / preview", "DESIGN", "GATE-06 open", "P6-Dx dates", "—", "no Flutter claim")
        if "RUNBOOK" in rel or "DEPLOY" in rel or "RESTORE" in rel or "INCIDENT" in rel:
            return ("Ops runbook / deploy evidence", "OPS", "dated ops", "document date", "≠ current eng state", "keep dated")
        if "EVIDENCE" in rel:
            return ("Acceptance/test/deploy evidence", "EVIDENCE", "package/historical", "document date", "—", "preserve")
        return (purpose, auth, clas, last, inconsistency, action)

    for rel in sorted(singles):
        purpose, auth, clas, last, inconsistency, action = classify(rel)
        lines.append(
            f"| `{rel}` | {purpose} | {auth} | {clas} | {last} | {inconsistency} | {action} |"
        )

    path = OUT / "TITAN-GOLD-DOCUMENTATION-INVENTORY-2026-12-14.md"
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {path} tracked={len(files)} singles={len(singles)} binary_dirs={len(groups)}")


if __name__ == "__main__":
    build_inventory()
    matrix, meta = build_matrix()
    write_matrix(matrix, meta)
