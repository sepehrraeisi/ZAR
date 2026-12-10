#!/usr/bin/env python3
"""Generate E0 engineering coverage matrix from TITAN-GOLD-REQUIREMENTS.csv.

Produces docs/stabilization/E0-ENGINEERING-COVERAGE-MATRIX-2026-12-10.md
and a CSV companion. Statuses are engineering audit judgments — never ACCEPTED.
"""
from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REQ = ROOT / "docs/product/TITAN-GOLD-REQUIREMENTS.csv"
OUT_MD = ROOT / "docs/stabilization/E0-ENGINEERING-COVERAGE-MATRIX-2026-12-10.md"
OUT_CSV = ROOT / "docs/stabilization/E0-ENGINEERING-COVERAGE-MATRIX-2026-12-10.csv"

# Curated audit knowledge keyed by ID. Fields override defaults.
# status values (audit only): MISSING | STUB | PARTIAL_LAB | PARTIAL | IMPLEMENTED_UNVERIFIED | BLOCKED | DESIGN_OPEN | POLICY_OPEN | GATE_OPEN
AUDIT: dict[str, dict[str, str]] = {
    # Product / personalization
    "PRD-01": dict(impl="Branding strings Titan Gold / ZAR internal", path="lib/features/theme; pubspec; AGENTS.md", tests="widget smoke", status="PARTIAL", missing="Consistent user-facing naming audit across all surfaces", fin="low", sec="low", arch="presentation strings", scenario="User sees تایتان گلد consistently", pkg="E4", blocker="naming sweep incomplete"),
    "PRD-02": dict(impl="Simple vs Professional experience mode prefs", path="lib/features/accounting/zar_accounting_mode_prefs.dart; repository_phase_a2_app_v2.dart", tests="p6_i1 widget", status="PARTIAL_LAB", missing="Full Simple workflows without accounting jargon; Pro accountant path incomplete", fin="med", sec="low", arch="presentation+prefs; engine shared", scenario="Novice records buy/sell; Pro opens formal reports", pkg="E4", blocker="industry engines + reports incomplete"),
    "PRD-03": dict(impl="Six industries + mixed lab profile picker", path="lib/features/industry/zar_lab_industry_profile.dart; zar_home_widget_registry.dart", tests="p6_i1 industry", status="PARTIAL_LAB", missing="Production readiness per industry (E2)", fin="high", sec="low", arch="profile → widget defaults only", scenario="Each industry distinct defaults without claiming readiness", pkg="E2", blocker="trade engines partial"),
    "PRD-04": dict(impl="Workspace-scoped data model", path="server pb_hooks; lib/data/pocketbase", tests="pocketbase_authz*", status="PARTIAL", missing="Full multi-branch product UX", fin="med", sec="high", arch="workspace isolation OK", scenario="Cross-workspace read denied", pkg="E3", blocker="membership invite later"),
    "PRD-05": dict(impl="Offline local store + cloud sync path", path="lib/application/zar_write_coordinator.dart; zar_phase_a2_store", tests="sync skips without snapshot", status="PARTIAL", missing="Cold-start outbox completeness evidence", fin="high", sec="med", arch="outbox present", scenario="Airplane mode write then sync", pkg="E3", blocker="snapshot acceptance skip"),
    "PRD-06": dict(impl="Android primary + Windows build", path="android/; windows/", tests="CI flutter; local windows build Pass", status="PARTIAL", missing="Full desktop UX acceptance", fin="low", sec="med", arch="Flutter multi-platform", scenario="Same workspace on Android+Windows", pkg="E3", blocker="device matrix incomplete"),
    "PRD-07": dict(impl="Persian RTL Vazirmatn Material3", path="DESIGN.md; ZarTheme", tests="widget RTL", status="PARTIAL", missing="Final visual GATE-06", fin="low", sec="low", arch="theme tokens", scenario="RTL layout without truncation", pkg="D", blocker="GATE-06 OPEN; UX-01 REJECTED visuals"),
    "PRD-08": dict(impl="Self-hosted PocketBase backend", path="server/; app.titangold.ir", tests="PB python suites", status="PARTIAL", missing="Public advertise / RC gates per ops", fin="med", sec="high", arch="loopback+Caddy", scenario="Client talks only to approved URL", pkg="R", blocker="ops soak/advertise"),
    "PRD-09": dict(impl="Requirement register 153 IDs", path="docs/product/TITAN-GOLD-REQUIREMENTS.csv", tests="docs", status="IMPLEMENTED_UNVERIFIED", missing="Live coverage matrix upkeep", fin="n/a", sec="n/a", arch="SoT", scenario="Every PR cites IDs", pkg="E0", blocker="none for register existence"),
    "PRD-10": dict(impl="Engineering-first sequencing ADR", path="docs/product/TITAN-GOLD-ENGINEERING-FIRST-ADR.md", tests="n/a", status="PARTIAL", missing="E1+ packages not started", fin="n/a", sec="n/a", arch="process", scenario="E0 audit published before E1", pkg="E0", blocker="E0 in progress"),
    "PRD-11": dict(impl="Owner-controlled scope decisions", path="docs/product/*; AGENTS.md", tests="n/a", status="PARTIAL", missing="Ongoing owner gates", fin="n/a", sec="n/a", arch="governance", scenario="Scope change needs ADR", pkg="E5", blocker="policy decisions open"),
    "PRD-12": dict(impl="No checklist theater rule in ADR/AGENTS", path="TITAN-GOLD-ENGINEERING-FIRST-ADR.md §5", tests="n/a", status="PARTIAL", missing="Culture enforcement on future PRs", fin="n/a", sec="n/a", arch="process", scenario="Green CI ≠ done", pkg="E5", blocker="review discipline"),
}

# Batch helpers for prefixes with shared paths
def _acc(i: int) -> dict[str, str]:
    common_path = (
        "lib/domain/accounting/*; zar_canonical_live_writer.dart; "
        "lib/data/local/zar_accounting_sqlite*.dart; zar_post_accounting_event.dart"
    )
    common_tests = "test/**/accounting*; foundation lab fixtures"
    table = {
        1: ("Single ledger model", "PARTIAL_LAB", "Production flag off; lab-only foundation", "high", "Confirm one ledger for all industries", "E1", "foundation lab gate"),
        2: ("Double-entry journals + lines", "PARTIAL_LAB", "hydrate fails on journal-without-lines; completeness rules", "high", "Post balanced journal; reject incomplete", "E1", "hydrate incomplete journals"),
        3: ("Exact money/quantity (no float)", "PARTIAL", "Full audit of UI path arithmetic", "critical", "Amounts match integer/decimal strings", "E1", "UI parallel calc risk"),
        4: ("Chart of accounts default", "PARTIAL_LAB", "COA completeness vs accountant", "high", "Default COA posts roles", "E1", "accountant sign-off"),
        5: ("Account role map", "PARTIAL_LAB", "Role coverage all industries", "high", "Role resolves to account", "E1", "industry gaps"),
        6: ("Cost basis / COGS engine", "PARTIAL_LAB", "Market valuation policies open", "critical", "COGS matches fixture", "E1", "POLICY_OPEN valuation"),
        7: ("Trade obligations", "PARTIAL_LAB", "Multi-asset settlement completeness", "high", "Obligation open→settled", "E1", "E2 settlement"),
        8: ("Physical movements inventory link", "PARTIAL_LAB", "Stocktake / custody flows", "high", "Movement updates inventory", "E2", "industry inventory"),
        9: ("Customer canonical balance", "PARTIAL_LAB", "Provisional vs confirmed", "high", "Balance = sum obligations", "E1", "confirmed/provisional"),
        10: ("Cash projector canonical", "PARTIAL_LAB", "Multi-cashbox transfer day-1 gaps", "high", "Cash matches append-only", "E1", "transfer later"),
        11: ("Period lock", "STUB", "Accountant period lock not productized", "critical", "Locked period rejects post", "E1", "accountant + implementation"),
        12: ("Reversal semantics", "PARTIAL", "Server hard-delete deny; full UX", "high", "Reversal not delete", "E1", "UX completeness"),
        13: ("Advance/deposit/custody", "PARTIAL_LAB", "Full lifecycle UX+rules", "high", "Custody not revenue", "E1", "policy fixtures"),
        14: ("Confirmed vs provisional", "PARTIAL_LAB", "Conditional gold policies", "critical", "Provisional excluded from P&L", "E1", "POLICY_OPEN"),
        15: ("Idempotent posting receipts", "PARTIAL_LAB", "Cross-device receipt evidence", "high", "Replay no double post", "E3", "multi-device"),
        16: ("Canonical commands bridge", "PARTIAL_LAB", "All UI entries via commands", "high", "UI cannot raw-insert journal", "E1", "UI embed risk"),
        17: ("Quick-add canonical bridge", "PARTIAL_LAB", "Coverage all quick-add types", "med", "Quick-add posts via bridge", "E1", "gap audit"),
        18: ("Feature flag foundation lab", "PARTIAL_LAB", "Not production-enabled", "med", "Lab APK only", "E3", "prod flag policy"),
        19: ("SQLite DDL accounting", "PARTIAL_LAB", "Migration/upgrade paths", "high", "Schema migrate safe", "E3", "upgrade evidence"),
        20: ("Outbox accounting", "PARTIAL", "Cold start completeness", "high", "Outbox drains", "E3", "live drain skip"),
        21: ("Reporting engine P5", "PARTIAL", "GATE-05 / official reports safeguards", "critical", "Trial balance ties", "E1", "GATE-05 open items"),
        22: ("Capital reports", "PARTIAL", "Owner capital policies", "high", "Capital report fixture", "E1", "policy"),
        23: ("Market rate quotes", "PARTIAL", "FX classification/tax open", "critical", "Quote not silently convert inventory", "E2", "POLICY_OPEN FX"),
        24: ("Persistent accounting repository", "PARTIAL_LAB", "PB authoritative parity", "critical", "SQLite↔PB parity fixtures", "E1", "parity gaps"),
    }
    impl, status, missing, fin, scenario, pkg, blocker = table[i]
    return dict(
        impl=impl,
        path=common_path,
        tests=common_tests,
        status=status,
        missing=missing,
        fin=fin,
        sec="med" if fin != "critical" else "high",
        arch="domain/accounting + sqlite adapter; UI must not duplicate",
        scenario=scenario,
        pkg=pkg,
        blocker=blocker,
    )


def _tx(i: int) -> dict[str, str]:
    path = "lib/features/*deals*; settlements; zar_canonical_*; application/*projector*"
    table = {
        1: ("Buy deal create", "PARTIAL", "Canonical posting coverage", "E1"),
        2: ("Sell deal create", "PARTIAL", "Canonical posting coverage", "E1"),
        3: ("Deal status lifecycle", "PARTIAL", "cancelled/completed edge cases", "E1"),
        4: ("Settlement receive/deliver", "PARTIAL", "Multi-asset settlement", "E2"),
        5: ("Settlement status open/completed/cancelled", "PARTIAL", "Naming invariants enforced", "E1"),
        6: ("Allocations replace CAS", "PARTIAL", "Server CAS deployed; client UX", "E1"),
        7: ("Pricing toman wholeTomans", "PARTIAL", "No float pricing paths", "E1"),
        8: ("Gold amount decimal+purity", "PARTIAL", "Industry purity rules", "E2"),
        9: ("Currency minor units", "PARTIAL", "Scale per currency", "E2"),
        10: ("Coin catalog types", "PARTIAL", "Default catalogs", "E2"),
        11: ("Person link on deals", "PARTIAL", "Anonymous/cash customer rules", "E4"),
        12: ("Reminders pending settlements", "PARTIAL", "Notification reliability", "E4"),
        13: ("Bank/POS/check instruments", "STUB", "Must not cash until cleared", "E2"),
        14: ("Partial settlement", "PARTIAL", "Allocation correctness", "E1"),
        15: ("Returns/reversals trade", "PARTIAL", "Inventory + P&L impact", "E1"),
        16: ("Fees/اجرت capture", "PARTIAL", "Fee vs metal separation", "E2"),
        17: ("Delivery vs payment split", "PARTIAL", "Obligation dimensions", "E1"),
        18: ("Mixed-asset basket", "STUB", "No silent conversion", "E2"),
        19: ("Actor stamp create-time", "PARTIAL", "Evidence deployed; UI labels", "E3"),
        20: ("Write CAS upsert receipts", "PARTIAL", "Cloud write path", "E3"),
    }
    impl, status, missing, pkg = table[i]
    return dict(
        impl=impl,
        path=path,
        tests="domain + pocketbase CAS tests; flutter deal widgets",
        status=status,
        missing=missing,
        fin="high" if status != "STUB" else "critical",
        sec="med",
        arch="legacy domain + canonical bridge dual-path risk",
        scenario=f"Execute TX-{i:02d} with independent expected amounts",
        pkg=pkg,
        blocker=missing,
    )


def _ind(prefix: str, i: int, name: str) -> dict[str, str]:
    return dict(
        impl=f"{name}: lab profile defaults + partial domain types",
        path=f"lib/features/industry; domain asset types; inventory projectors",
        tests="p6_i1 industry walk (defaults only); domain unit where exist",
        status="PARTIAL_LAB",
        missing=f"Full {name} market lifecycle, valuation, inventory, settlement fixtures",
        fin="critical",
        sec="med",
        arch="must use single ledger; no per-industry engine fork",
        scenario=f"{name} buy/sell/settle/inventory walkthrough with fixtures",
        pkg="E2",
        blocker="industry engine incomplete; not production-ready",
    )


def _rpt(i: int) -> dict[str, str]:
    path = "lib/domain/accounting/reporting/*; zar_accounting_reports.dart; application/zar_financial_report_export.dart; csv exporters"
    return dict(
        impl=f"P5 reporting surface RPT-{i:02d} (engine/export partial)",
        path=path,
        tests="reporting unit tests; export widgets partial",
        status="PARTIAL",
        missing="Official report acceptance + accountant sign-off; GATE-05",
        fin="critical",
        sec="med",
        arch="reporting must read ledger only",
        scenario="Report matches independent fixture TB/P&L/BS",
        pkg="E1",
        blocker="GATE-05 / safeguards",
    )


def _ux(i: int) -> dict[str, str]:
    special = {
        1: ("P6.2 visuals REJECTED; Emerald/Champagne direction only", "DESIGN_OPEN", "Professional redesign after E5", "D", "UX-01 REJECTED; GATE-06"),
        16: ("Biometric lease v2 + unlock host (unit/widget)", "BLOCKED", "Real disposable PB biometric E2E", "E3", "cloud workspace 404 + no disposable PB lab"),
        22: ("ECC workflow documented; pilot pending evidence", "PARTIAL", "ECC pilot evidence", "E0", "pilot in progress"),
    }
    if i in special:
        impl, status, missing, pkg, blocker = special[i]
        return dict(impl=impl, path="lib/features/*; DESIGN.md; docs/product", tests="p6_i1_*", status=status, missing=missing, fin="low", sec="med" if i == 16 else "low", arch="presentation", scenario=f"UX-{i:02d} acceptance scenario", pkg=pkg, blocker=blocker)
    return dict(
        impl=f"UX-{i:02d} partial Atelier/lab UI (not final design)",
        path="lib/features/theme; home widgets; login_screen; DESIGN.md",
        tests="p6_i1 widget/device shots (non-acceptance)",
        status="PARTIAL_LAB" if i <= 15 else "PARTIAL",
        missing="Final visual/usability acceptance",
        fin="low",
        sec="low",
        arch="presentation only; no financial calc in UI",
        scenario=f"UX-{i:02d} usability with real workflows",
        pkg="D" if i < 16 else "E4",
        blocker="GATE-06 OPEN; P6-I1 NOT ACCEPTED",
    )


def _sys(i: int) -> dict[str, str]:
    table = {
        1: ("PocketBase authz workspace scope", "PARTIAL", "server/tests/pocketbase_authz_test.py", "E3"),
        2: ("Hard-delete deny domain", "PARTIAL", "pocketbase_domain_hard_delete_test.py", "E3"),
        3: ("Transactional restore CAS", "PARTIAL", "pocketbase_transactional_restore_test.py", "E3"),
        4: ("Cloud write CAS upsert", "PARTIAL", "pocketbase_cloud_write_cas_test.py", "E3"),
        5: ("Local DB encryption Option A", "PARTIAL", "ADR accepted; device QA notes", "E3"),
        6: ("Backup codec / versions", "PARTIAL", "zar_domain_backup_codec; restore reauth", "E3"),
        7: ("Multi-device soak technical", "PARTIAL", "public advertise waits", "R"),
        8: ("OTP auth server tests", "PARTIAL", "pocketbase_otp_auth_test.py", "E3"),
        9: ("Signup policy / abuse", "PARTIAL", "signup tests", "E3"),
        10: ("Secrets scan CI", "PARTIAL", "gitleaks + GitGuardian", "E3"),
        11: ("Dependency SBOM", "PARTIAL", "supply_chain.yml", "E3"),
        12: ("Migration lineage forward-only", "PARTIAL", "pocketbase_migration_lineage_test.py", "E3"),
        13: ("Session / unlock security", "BLOCKED", "biometric E2E + lease", "E3"),
        14: ("Permission model membership", "PARTIAL", "admin revoke; invite later", "E3"),
        15: ("CI required checks", "BLOCKED", "stacked PR trigger defect under fix", "E0"),
        16: ("Sensitive re-auth", "BLOCKED", "depends biometric/workspace", "E3"),
        17: ("Lab package segregation .p6lab", "PARTIAL_LAB", "hydration isolation documented", "E3"),
    }
    impl, status, tests, pkg = table[i]
    return dict(
        impl=impl,
        path="server/; .github/workflows/; lib/features/auth",
        tests=tests,
        status=status,
        missing="Runtime evidence on disposable lab where BLOCKED",
        fin="med",
        sec="critical" if i in (1, 2, 3, 5, 10, 13, 16) else "high",
        arch="server authoritative; client adapters",
        scenario=f"SYS-{i:02d} negative+positive security tests",
        pkg=pkg,
        blocker="see status" if status == "BLOCKED" else "ops/evidence gaps",
    )


def _gate(i: int) -> dict[str, str]:
    open_gates = {5: "P5 safeguards/coverage", 6: "Design approval", 7: "Engineering acceptance", 8: "Release readiness"}
    status = "GATE_OPEN" if i >= 5 else "PARTIAL"
    return dict(
        impl=f"GATE-0{i} process gate",
        path="docs/product; docs/stabilization",
        tests="evidence docs",
        status=status,
        missing=open_gates.get(i, "Historical gate evidence review"),
        fin="n/a",
        sec="n/a",
        arch="governance",
        scenario=f"Explicit owner pass of GATE-0{i}",
        pkg="E5" if i == 7 else ("R" if i == 8 else ("D" if i == 6 else "E1")),
        blocker="OPEN",
    )


def _cap(i: int) -> dict[str, str]:
    return dict(
        impl=f"Capital/owner equity CAP-{i:02d} partial reports",
        path="lib/domain/accounting/reporting/zar_capital_reports.dart",
        tests="capital report unit (if present)",
        status="PARTIAL",
        missing="Owner capital policy + fixtures",
        fin="critical",
        sec="med",
        arch="reporting from ledger",
        scenario="Capital movements match fixtures",
        pkg="E1",
        blocker="POLICY_OPEN / accountant",
    )


def _biz(i: int) -> dict[str, str]:
    return dict(
        impl=f"Business/ops BIZ-{i:02d} backlog item",
        path="docs/stabilization/PRODUCT-BACKLOG*; ROADMAP",
        tests="varies",
        status="PARTIAL" if i <= 3 else "MISSING",
        missing="Product backlog post-RC2 items",
        fin="med",
        sec="low",
        arch="product",
        scenario=f"BIZ-{i:02d} owner acceptance",
        pkg="E4",
        blocker="backlog prioritization",
    )


def lookup(rid: str) -> dict[str, str]:
    if rid in AUDIT:
        return AUDIT[rid]
    prefix, _, num_s = rid.partition("-")
    try:
        num = int(num_s)
    except ValueError:
        num = 0
    if prefix == "ACC" and 1 <= num <= 24:
        return _acc(num)
    if prefix == "TX" and 1 <= num <= 20:
        return _tx(num)
    if prefix == "GLD":
        return _ind("GLD", num, "manufactured gold")
    if prefix == "MLT":
        return _ind("MLT", num, "melted gold")
    if prefix == "FX":
        return _ind("FX", num, "FX/currency")
    if prefix == "COIN":
        return _ind("COIN", num, "coin/bar")
    if prefix == "SLV":
        return _ind("SLV", num, "silver")
    if prefix == "JWL":
        return _ind("JWL", num, "jewelry")
    if prefix == "MIX":
        return _ind("MIX", num, "mixed industries")
    if prefix == "RPT" and 1 <= num <= 14:
        return _rpt(num)
    if prefix == "UX" and 1 <= num <= 22:
        return _ux(num)
    if prefix == "SYS" and 1 <= num <= 17:
        return _sys(num)
    if prefix == "GATE" and 1 <= num <= 8:
        return _gate(num)
    if prefix == "CAP" and 1 <= num <= 6:
        return _cap(num)
    if prefix == "BIZ" and 1 <= num <= 6:
        return _biz(num)
    return dict(
        impl="Unmapped — needs deep dive",
        path="TBD",
        tests="TBD",
        status="UNKNOWN",
        missing="Full source trace",
        fin="unknown",
        sec="unknown",
        arch="unknown",
        scenario="Derive from AcceptanceCriteria",
        pkg="E0",
        blocker="unmapped",
    )


def main() -> None:
    rows = list(csv.DictReader(REQ.open(encoding="utf-8-sig")))
    assert len(rows) == 153, len(rows)

    fieldnames = [
        "RequirementID",
        "Category",
        "InitialStatus",
        "ActualImplementation",
        "SourcePathAndFunction",
        "ExistingTestsAndRuntimeEvidence",
        "MissingFunctionality",
        "FinancialCorrectnessRisk",
        "SecurityDataIntegrityRisk",
        "ArchitectureDependencyConcerns",
        "IndependentExpectedAcceptanceScenario",
        "ProposedEngineeringPackage",
        "RemainingBlocker",
        "ActualAuditStatus",
    ]

    out_rows = []
    for r in rows:
        a = lookup(r["ID"])
        out_rows.append(
            {
                "RequirementID": r["ID"],
                "Category": r["Category"],
                "InitialStatus": r["InitialStatus"],
                "ActualImplementation": a["impl"],
                "SourcePathAndFunction": a["path"],
                "ExistingTestsAndRuntimeEvidence": a["tests"],
                "MissingFunctionality": a["missing"],
                "FinancialCorrectnessRisk": a["fin"],
                "SecurityDataIntegrityRisk": a["sec"],
                "ArchitectureDependencyConcerns": a["arch"],
                "IndependentExpectedAcceptanceScenario": a["scenario"]
                + f" | AC: {r['AcceptanceCriteria'][:120]}",
                "ProposedEngineeringPackage": a["pkg"],
                "RemainingBlocker": a["blocker"],
                "ActualAuditStatus": a["status"],
            }
        )

    OUT_CSV.parent.mkdir(parents=True, exist_ok=True)
    with OUT_CSV.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames)
        w.writeheader()
        w.writerows(out_rows)

    # Status counts
    from collections import Counter

    counts = Counter(r["ActualAuditStatus"] for r in out_rows)
    pkg_counts = Counter(r["ProposedEngineeringPackage"] for r in out_rows)

    lines = []
    lines.append("# E0 Engineering Coverage Matrix — Titan Gold")
    lines.append("")
    lines.append("**Date:** 2026-12-10")
    lines.append("**Audit type:** source-to-requirement (Engineering First ADR §5)")
    lines.append("**Scope:** all **153** original Requirement IDs — none deleted or marked ACCEPTED")
    lines.append("**Companion CSV:** `E0-ENGINEERING-COVERAGE-MATRIX-2026-12-10.csv`")
    lines.append("**P6-I1:** OPEN / NOT ACCEPTED")
    lines.append("**Generator:** `tools/e0_generate_coverage_matrix.py` (curated mapping + register)")
    lines.append("")
    lines.append("> این ماتریس وضعیت ممیزی مهندسی است، نه پذیرش محصول. `InitialStatus` رجیستر حفظ شده است.")
    lines.append("")
    lines.append("## Status histogram (audit)")
    lines.append("")
    lines.append("| Audit status | Count |")
    lines.append("| --- | ---: |")
    for k, v in sorted(counts.items()):
        lines.append(f"| `{k}` | {v} |")
    lines.append("")
    lines.append("## Package histogram")
    lines.append("")
    lines.append("| Package | Count |")
    lines.append("| --- | ---: |")
    for k, v in sorted(pkg_counts.items()):
        lines.append(f"| `{k}` | {v} |")
    lines.append("")
    lines.append("## Matrix")
    lines.append("")
    lines.append(
        "| ID | Audit status | Package | Implementation (actual) | Source | Tests/evidence | Missing | Fin risk | Sec risk | Blocker |"
    )
    lines.append("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    for r in out_rows:
        lines.append(
            "| {RequirementID} | `{ActualAuditStatus}` | {ProposedEngineeringPackage} | {ActualImplementation} | {SourcePathAndFunction} | {ExistingTestsAndRuntimeEvidence} | {MissingFunctionality} | {FinancialCorrectnessRisk} | {SecurityDataIntegrityRisk} | {RemainingBlocker} |".format(
                **{k: str(r[k]).replace("|", "/")[:180] for k in r}
            )
        )
    lines.append("")
    lines.append("## Notes")
    lines.append("")
    lines.append("- Industry IDs (GLD/MLT/FX/COIN/SLV/JWL/MIX): lab widget defaults ≠ trade readiness.")
    lines.append("- ACC/RPT/CAP: foundation behind `ZAR_ACCOUNTING_FOUNDATION_LAB`; production flag off.")
    lines.append("- UX-01 REJECTED; GATE-06 OPEN; no final visual acceptance from lab shots.")
    lines.append("- SYS-15 CI stacked-base trigger defect addressed in workflow PR head (verify Actions).")
    lines.append("- Full architectural assessment: see `E0-ENGINEERING-AUDIT-2026-12-10.md`.")
    lines.append("")

    OUT_MD.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {OUT_MD}")
    print(f"Wrote {OUT_CSV}")
    print("status", dict(counts))
    print("packages", dict(pkg_counts))


if __name__ == "__main__":
    main()
