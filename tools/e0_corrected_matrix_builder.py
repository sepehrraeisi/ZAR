#!/usr/bin/env python3
"""E0 CORRECTED coverage matrix — registry-semantic source audit.

Reads docs/product/TITAN-GOLD-REQUIREMENTS.csv verbatim (never mutates it).
Merges per-ID evidence curated against Requirement + AcceptanceCriteria text.
Prior generator tools/e0_generate_coverage_matrix.py is REJECTED (semantic mis-map).

Statuses: LIVE | LAB_ONLY | PARTIAL | MISSING | BLOCKED | POLICY | UNVERIFIED
Packages: E1-A | E1 | E2 | E3 | E4 | E5 | D | R
"""
from __future__ import annotations

import csv
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REG = ROOT / "docs/product/TITAN-GOLD-REQUIREMENTS.csv"
OUT_CSV = ROOT / "docs/stabilization/E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv"
OUT_MD = ROOT / "docs/stabilization/E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.md"

# Per-ID evidence keyed by exact Requirement ID. Semantics must match REG columns.
# path/symbol/test are best-effort; empty => UNVERIFIED honesty.
E: dict[str, dict[str, str]] = {
    # ——— PRD ———
    "PRD-01": dict(path="lib/features/theme/zar_brand.dart; login/PDF copy", symbol="ZarBrand / display strings", test="UNVERIFIED — no dedicated brand naming suite", runtime="P6-I1 login shots show تایتان گلد (non-acceptance)", status="PARTIAL", missing="Full surface naming audit", scenario="Every user-visible chrome shows تایتان گلد; internal ZAR ids unchanged", fin="low", sec="low", integ="n/a", pkg="E4", blocker="naming sweep incomplete"),
    "PRD-02": dict(path="lib/features/experience/zar_experience_mode_toggle.dart; confirmed_quick_add_sheet.dart; financial_reports_hub_screen.dart", symbol="ZarAccountingUiMode / operational editors", test="test/accounting/zar_accounting_foundation_test.dart :: Simple/Professional mode toggle changes preference only", runtime="lab Simple/Pro toggle", status="PARTIAL", missing="Novice path without accounting jargon; accountant formal ledger path incomplete when foundation off", scenario="Novice records buy/sell/collection without manual JE; Pro reaches formal books", fin="med", sec="low", integ="mode must not mutate JE", pkg="E4", blocker="foundation off + UX incomplete"),
    "PRD-03": dict(path="lib/domain/accounting/zar_canonical_live_writer.dart; zar_post_accounting_event.dart; zar_accounting_feature_flags.dart", symbol="ZarCanonicalLiveWriter / ZarPostAccountingEvent", test="test/accounting/zar_accounting_foundation_test.dart invariants", runtime="foundationEnabled=false default", status="LAB_ONLY", missing="Single ledger live in prod shell; parallel legacy writers still default", scenario="Same event+policy → identical journals across profiles/modes", fin="critical", sec="med", integ="no parallel financial engines", pkg="E1-A", blocker="foundationEnabled=false; dual path"),
    "PRD-04": dict(path="lib/domain/industry/zar_industry_types.dart; zar_lab_industry_profile.dart; zar_adaptive_experience.dart", symbol="ZarBusinessActivity / lab profile picker", test="test/p6_i1_lab_industry_profile_test.dart; test/industry/zar_industry_adaptive_test.dart", runtime="lab industry picker device walk", status="LAB_ONLY", missing="Six industries × five paths each as product workflows", scenario="Select each industry independently + mixed; distinct Home/Cashbox/Buy/Sell/Report", fin="high", sec="low", integ="ledger unchanged by profile", pkg="E2", blocker="industry engines incomplete"),
    "PRD-05": dict(path="lib/features/accounting/zar_accounting_mode_prefs.dart; zar_experience_mode_toggle.dart", symbol="ZarAccountingModePrefs.read/write; ZarAccountingUiMode", test="zar_accounting_foundation_test.dart :: toggle changes preference only", runtime="prefs persist per userId", status="PARTIAL", missing="Prove restart persistence on device; prove zero JE/balance/permission side effects in all shells", scenario="Flip Simple→Pro; restart; mode restored; journal count/balances/permissions identical", fin="med", sec="low", integ="mode ≠ accounting mutation", pkg="E4", blocker="device restart proof incomplete"),
    "PRD-06": dict(path="lib/domain/industry/zar_onboarding_draft.dart; zar_user_experience_preferences.dart", symbol="onboarding draft models", test="UNVERIFIED", runtime="none for full onboarding UX", status="MISSING", missing="Short onboarding: industry, assets, experience, opening cashbox without forcing reset of existing users", scenario="New USD-only shop completes onboarding; existing user not wiped", fin="med", sec="med", integ="no destructive reset", pkg="E4", blocker="UI flow absent"),
    "PRD-07": dict(path="lib/domain/industry/zar_adaptive_experience.dart; zar_home_widget_registry.dart", symbol="ZarAdaptiveExperience / widget registry", test="test/industry/zar_industry_adaptive_test.dart", runtime="lab defaults differ by profile", status="PARTIAL", missing="Full adaptive fields/reports/shortcuts for silver/coin/jewelry", scenario="USD-only hides purity; single-asset shop shows matching dashboard", fin="med", sec="low", integ="n/a", pkg="E4", blocker="specialized fields hidden"),
    "PRD-08": dict(path="lib/domain/industry/zar_business_profile.dart; zar_workspace_capabilities.dart; zar_feature_registry.dart", symbol="ZarBusinessProfile / capabilities / registry", test="test/industry/zar_industry_adaptive_test.dart", runtime="lab", status="PARTIAL", missing="Central type-safe wiring in prod shell for policy/permission/readiness/prefs/assets", scenario="One model drives profile/policy/permission/readiness/preferences/enabled assets", fin="med", sec="med", integ="single source", pkg="E4", blocker="prod wiring incomplete"),
    "PRD-09": dict(path="lib/domain/industry/zar_enabled_trading_assets.dart; zar_workspace_capabilities.dart", symbol="enabled trading assets", test="zar_industry_adaptive_test.dart (partial)", runtime="none for runtime reorder UI", status="MISSING", missing="Runtime add/disable/reorder/full-view without reinstall/new workspace; zero financial effect", scenario="Disable EUR; no new workspace; history intact; zero JE", fin="high", sec="low", integ="zero financial effect", pkg="E4", blocker="runtime UI absent"),
    "PRD-10": dict(path="lib/domain/industry/zar_enabled_trading_assets.dart", symbol="disabled asset retention", test="zar_industry_adaptive_test.dart (partial)", runtime="UNVERIFIED in prod shell", status="PARTIAL", missing="Prove disabled asset remains in cashbox/reports/settlement; Pro reports still show full ledger", scenario="EUR1000 after disable still in cashbox+reports+settlement", fin="high", sec="low", integ="history preserved", pkg="E4", blocker="prod proof missing"),
    "PRD-11": dict(path="lib/domain/industry/zar_feature_registry.dart", symbol="ZarFeatureRegistry readiness maps", test="UNVERIFIED wiring coverage", runtime="lab still surfaces roadmap widgets", status="PARTIAL", missing="Every option bound to registry; non-operational labeled; no ready advertising", scenario="Roadmap capability shows آزمایشی not آماده", fin="low", sec="low", integ="n/a", pkg="E4", blocker="registry not wired everywhere"),
    "PRD-12": dict(path="docs/product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md; DESIGN.md", symbol="market terminology research", test="UNVERIFIED usability study", runtime="none", status="MISSING", missing="Ordinary-user usability test vs legacy UI with Persian market terms", scenario="Novice completes core paths faster with clearer Persian labels; keep useful legacy features", fin="low", sec="low", integ="n/a", pkg="D", blocker="study not run"),
    # ——— ACC ———
    "ACC-01": dict(path="lib/domain/accounting/zar_accounting_event.dart; zar_post_accounting_event.dart; server/pb_hooks/zar_accounting.js", symbol="ZarPostAccountingEvent.post", test="zar_accounting_foundation_test.dart :: balanced journal; zar_accounting_p3c_scenarios_test.dart", runtime="LAB only when foundationEnabled", status="LAB_ONLY", missing="AccountingEvent 0..n JE live in prod path", scenario="Agreement-only event posts 0 JE; fulfilment posts atomic traced JE", fin="critical", sec="high", integ="atomic event→journals", pkg="E1", blocker="foundationEnabled=false"),
    "ACC-02": dict(path="lib/domain/accounting/zar_journal.dart; zar_post_accounting_event.dart", symbol="journal Dr=Cr construction", test="zar_accounting_foundation_test.dart :: unbalanced journal rejected at construction", runtime="LAB", status="LAB_ONLY", missing="Double-entry enforced on all live writers", scenario="Unbalanced JE rejected; person account no sign flip", fin="critical", sec="med", integ="Dr=Cr invariant", pkg="E1", blocker="lab-only"),
    "ACC-03": dict(path="lib/domain/accounting/zar_asset_identity.dart; zar_domain_models.dart amounts", symbol="assetIdentityKey / ZarTomanAmount / currency+gold amounts", test="zar_accounting_foundation_test.dart ExactDecimal; zar_deal_pricing_test.dart", runtime="legacy+engine coexist", status="PARTIAL", missing="Unified money/qty ledger default; no raw summing across asset kinds", scenario="TOMAN+USD+gold+count never raw-summed; native units preserved", fin="critical", sec="med", integ="identity isolation", pkg="E1", blocker="dual amount models"),
    "ACC-04": dict(path="lib/domain/accounting/zar_cashbox.dart; zar_post_accounting_event.dart _transfer", symbol="multi-cashbox transfer", test="test/zar_multi_cashbox_test.dart; zar_accounting_p4_multicashbox_test.dart", runtime="ops multi-till UI partial", status="PARTIAL", missing="Per-branch CoA/report parity as default; commercial position not a second balance", scenario="Tehran vs Shahrekord separate and summable; no competing commercial balance", fin="high", sec="med", integ="branch isolation", pkg="E1", blocker="report parity incomplete"),
    "ACC-05": dict(path="lib/domain/accounting/zar_physical_movement.dart; zar_canonical_cash_projector.dart", symbol="owned vs custody movements", test="zar_accounting_p5_corrections_test.dart :: A2 off-sheet custody", runtime="LAB", status="LAB_ONLY", missing="Physical/owned/custody split in legacy cashbox totals", scenario="100g owned +50g custody =150g physical; owned asset=100g", fin="critical", sec="med", integ="custody off P&L", pkg="E1", blocker="lab-only"),
    "ACC-06": dict(path="lib/domain/accounting/zar_trade_obligation.dart; zar_post_accounting_event.dart _tradeAgreement", symbol="agreement vs execution posting", test="zar_accounting_p3c_scenarios_test.dart; p5_edge_cases", runtime="LAB", status="LAB_ONLY", missing="Agreement-without-execution must not hit revenue/cost/inventory in prod", scenario="T02/T03: unexecuted agreement → obligations only, no inventory/P&L JE", fin="critical", sec="med", integ="executory vs posted", pkg="E1", blocker="lab-only"),
    "ACC-07": dict(path="lib/domain/accounting/zar_post_accounting_event.dart AR/AP/advance; zar_canonical_live_writer.dart", symbol="AR/AP vs advance roles", test="zar_accounting_foundation_test.dart vertical slices; p3c scenarios", runtime="LAB", status="LAB_ONLY", missing="AR/AP separated from obligations/prepayments on live path", scenario="T02 AP100M + exec600M after pay; no double-count; pay-before-delivery=advance", fin="critical", sec="med", integ="no double count", pkg="E1", blocker="lab-only"),
    "ACC-08": dict(path="lib/domain/zar_payment_allocation.dart; zar_post_accounting_event.dart _collection; server/pb_hooks/zar_write.js", symbol="validateZarPaymentAllocations / postCollection", test="foundation vertical slice D collection; pocketbase allocation CAS tests", runtime="legacy allocations live; canonical collection LAB", status="PARTIAL", missing="Legacy allocation ≠ obligation fulfilment ledger parity", scenario="T01 100→40→60; coverage 60 not 20/80; duplicate/over/foreign rejected", fin="critical", sec="high", integ="CAS allocations", pkg="E1", blocker="dual allocation models"),
    "ACC-09": dict(path="lib/domain/accounting/zar_post_accounting_event.dart postJournalReversal; zar_accounting_ledger_store.dart", symbol="postJournalReversal / assertJournalMutable", test="zar_accounting_parity_runner_test.dart; foundation historical reversal; p3b reversal", runtime="engine LAB; ops void UX partial", status="PARTIAL", missing="Immutable posted + full correction UX with actor/reason", scenario="Reversal linked with reason/actor; original circulation not vanished", fin="critical", sec="high", integ="audit trail", pkg="E1", blocker="ops UX incomplete"),
    "ACC-10": dict(path="lib/domain/accounting/zar_default_coa.dart; zar_account_role_map.dart; zar_persistent_accounting_repository.dart", symbol="default CoA bootstrap / role map", test="zar_accounting_persistence_p2_test.dart; foundation invalid account rejected", runtime="LAB SQLite bootstrap", status="LAB_ONLY", missing="Idempotent Persian CoA+roles in prod account management UI", scenario="Bootstrap idempotent; rename/disable keeps history", fin="high", sec="med", integ="role stability", pkg="E1", blocker="lab-only"),
    "ACC-11": dict(path="lib/domain/industry/zar_security_permissions.dart; lib/domain/accounting/zar_post_accounting_event.dart (guards only)", symbol="ZarUserPermissionSnapshot.canPostManualJournal — permission bit, not full manual JE UI", test="zar_accounting_p5_corrections_test.dart :: financial permissions; zar_industry_adaptive_test permissions", runtime="permission bit exists; controlled manual entry UI/audit incomplete", status="PARTIAL", missing="Controlled manual journal/account mgmt: authorized only, balanced, period-checked, audited; no bypass of quantity flows; Pro UI", scenario="Unauthorized manual JE rejected; authorized balanced JE in open period audited", fin="critical", sec="critical", integ="audit+period", pkg="E1-A", blocker="manual entry UI/audit incomplete — NOT period lock (that is ACC-19)"),
    "ACC-12": dict(path="lib/domain/zar_domain_models.dart ZarExactDecimal/ZarTomanAmount; zar_amount_parser.dart; server/pb_hooks/zar_accounting_math.js", symbol="ZarExactDecimal / BigInt lines", test="foundation ExactDecimal money path; persian_numeric_input_formatter_test", runtime="widespread exact types; full parity unverified", status="PARTIAL", missing="Engine↔legacy↔PB exact parity as default; TOMAN/IRR scale proof everywhere", scenario="1,234,567 تومان = 12,345,670 ریال; no float money", fin="critical", sec="med", integ="wire string parity", pkg="E1", blocker="full parity not default"),
    "ACC-13": dict(path="lib/domain/accounting/zar_asset_identity.dart; server zar_domain_validate.js", symbol="asset validation / fineness keys", test="p5 / domain validate suites (partial)", runtime="split domain vs engine validation", status="PARTIAL", missing="Gold740≠750; unknown currency reject; silver separate; coin counts exact — all paths", scenario="Reject Gold740 posted as 750; reject unknown currency", fin="critical", sec="med", integ="validation fail-closed", pkg="E1", blocker="edge parity incomplete"),
    "ACC-14": dict(path="lib/domain/zar_domain_models.dart zarGramsPerMesghal; mesghal↔gram helpers", symbol="zarGramsPerMesghal='4.6083'; weight/fineness conversion", test="zar_deal_pricing_test.dart mesghal cases; persian_numeric_input_formatter_test 4.6083", runtime="conversion helpers live in pricing", status="PARTIAL", missing="Silent-identity guards mainly in engine; prove pure-weight formulas without silent mutation", scenario="1 مثقال=4.6083g; 100g@740 → 74g pure and 98.666…g @750-equivalent; no silent identity change", fin="critical", sec="low", integ="exact conversion", pkg="E1", blocker="NOT confirmed/provisional (that is ACC-23)"),
    "ACC-15": dict(path="lib/domain/accounting/zar_cost_basis.dart; server zar_accounting.js cost_basis", symbol="ZarMovingWeightedAverage", test="zar_accounting_p4_persist_cost_test.dart :: allocateCogs fractional; p5 COGS groups", runtime="LAB pools", status="LAB_ONLY", missing="Homogeneous WAC cost pools live; no day-rate substitute; restart/restore", scenario="T04 residual zero on last sale; WAC survives restart/restore; never use spot rate as cost", fin="critical", sec="med", integ="cost pool integrity", pkg="E1", blocker="LAB — NOT idempotency (SYS-04)"),
    "ACC-16": dict(path="lib/domain/accounting/zar_cost_basis.dart allocateCogs; lib/domain/accounting/reporting/zar_report_models.dart", symbol="ZarCogsSaleStatus={matched,validZero,missing} — no distinct mismatch enum; mismatch folded into missing", test="zar_accounting_p5_corrections_test.dart :: COGS completeness matched/validZero/missing; sales return COGS", runtime="LAB", status="LAB_ONLY", missing="Valid COGS on every sale in live path; explicit mismatch vs missing if required by AC; returns restore original cost", scenario="Sale COGS positive+matched; zero documented; missing/mismatch incomplete/block; return uses original cost", fin="critical", sec="med", integ="COGS completeness flags", pkg="E1", blocker="LAB — NOT canonical bridge (TX-19)"),
    "ACC-17": dict(path="lib/domain/accounting/zar_cost_basis.dart zarProportionalConsideration", symbol="proportional consideration / residual split", test="zar_accounting_p4_persist_cost_test.dart", runtime="LAB", status="LAB_ONLY", missing="Multi-delivery amount allocation with exact residual rule in prod", scenario="100 units three deliveries 33+33+34 per test rule; totals exact; final settlement", fin="critical", sec="low", integ="residual allocation", pkg="E1", blocker="lab-only"),
    "ACC-18": dict(path="lib/domain/accounting/zar_post_accounting_event.dart effectiveAt; reporting asOf", symbol="effectiveAt/createdAt cutoff", test="zar_accounting_p5_corrections_test.dart historical obligations; foundation historical reversal", runtime="engine dates; TZ/backdated WAC policy open", status="PARTIAL", missing="User TZ + backdated WAC policy closed; reports not rewritten by today cutoff", scenario="Backdated posting respects policy; today's report cutoff stable", fin="high", sec="med", integ="temporal integrity", pkg="E1", blocker="policy open"),
    "ACC-19": dict(path="lib/domain/accounting/zar_accounting_ledger_store.dart assertPeriodOpen; lib/domain/zar_period.dart; server zar_period.js; backup_screen lockPeriod", symbol="assertPeriodOpen / ZarPeriod / lockPeriod", test="zar_accounting_foundation_test.dart :: locked period posting rejected; zar_period_lock_conflict_test.dart", runtime="engine rejects locked; dual ops/acct locks incomplete", status="PARTIAL", missing="Locked/uncovered/overlap reject; same replay after lock allowed; dual-lock resolution", scenario="Post into locked period rejected; identical idempotent replay after lock allowed", fin="critical", sec="high", integ="period CAS", pkg="E1", blocker="dual locks / accountant binding — NOT SQLite DDL"),
    "ACC-20": dict(path="lib/domain/accounting/zar_accounting_policy.dart; server policy lookup", symbol="ZarAccountingPolicy (draft)", test="UNVERIFIED binding tests", runtime="policy draft; not binding", status="POLICY", missing="Versioned cost/recognition/valuation policy that affects calculation; specialist approval; no silent historical change", scenario="Policy version V changes new posts only; historical unchanged; accountant signed", fin="critical", sec="med", integ="versioned policy", pkg="R", blocker="accountant sign-off"),
    "ACC-21": dict(path="lib/domain/accounting/zar_accounting_policy.dart fxCashClassification=pending_accountant_signoff", symbol="FX/NRV/inflation placeholders", test="none — DECISION", runtime="pending_accountant_signoff", status="POLICY", missing="FX translation/inflation/NRV/Iran classification before release; no false compliance claim", scenario="Documented accountant decision recorded before any FX official P&L claim", fin="critical", sec="med", integ="policy gate", pkg="R", blocker="accountant+legal"),
    "ACC-22": dict(path="lib/application/zar_cash_projector.dart; zar_canonical_cash_projector.dart; zar_canonical_customer_balance.dart; repository_phase_a2_app_v2.dart dual switch", symbol="legacy vs canonical projectors", test="customer_position_projector_test.dart; p5 corrections", runtime="Home/Cashbox/Person default legacy", status="PARTIAL", missing="Canonical readers equal across Home/Cashbox/Person/report filters; no competing legacy writer", scenario="Same scope filter → identical balances on all surfaces", fin="critical", sec="med", integ="single read authority", pkg="E1-A", blocker="dual projectors live"),
    "ACC-23": dict(path="lib/domain/accounting/zar_accounting_types.dart; zar_accounting_ledger_store.dart includesEvent; reporting engine scope", symbol="ZarAccountingEffectScope={confirmed,operational}; eventSyncStatus provisional/acknowledged/rejected/conflict", test="p5_corrections :: confirmed vs provisional scopes; A1 confirmed AR ignores provisional fulfilments", runtime="LAB engine scopes", status="LAB_ONLY", missing="Full confirmed/provisional/rejected scope on live reports/ops; rejected fail-closed UX", scenario="T07: confirmed 100M with pending collection 40M → operational 60M; custody/cost/obligation scopes correct", fin="critical", sec="med", integ="scope filtering", pkg="E1", blocker="LAB — NOT market quotes (CAP-05)"),
    "ACC-24": dict(path="lib/domain/accounting/reporting/zar_reporting_engine.dart completeness; zar_capital_reports.dart", symbol="ZarReportCompleteness / degraded", test="p5_corrections :: historical obligations; report models ready", runtime="flags in engine; not fail-closed on all surfaces", status="PARTIAL", missing="Historical/snapshot completeness: settle-after-cutoff; cost unavailable without witness; no fake certainty when degraded", scenario="Settlement after cutoff leaves historical receivable open; degraded report not presented as definitive", fin="critical", sec="med", integ="completeness honesty", pkg="E1", blocker="NOT repository persistence (SYS-01)"),
    # ——— TX (abbreviated carefully) ———
    "TX-01": dict(path="zar_post_accounting_event.dart buy+delivery; zar_quick_add_canonical_bridge.dart; ZarDeal buy", symbol="buy cash/credit/agreement", test="zar_accounting_p3c_scenarios_test.dart", runtime="legacy deal save default; canonical LAB", status="PARTIAL", missing="Buy full/partial/none with independent control transfer vs payment on live canonical path", scenario="T02 buy: control transfer and payment independent", fin="critical", sec="med", integ="dual aspects", pkg="E1", blocker="legacy default"),
    "TX-02": dict(path="zar_post_accounting_event sell+COGS; bridge", symbol="sell cash/credit/agreement", test="zar_accounting_p5_acceptance_scenario_test.dart", runtime="LAB COGS/AR/revenue", status="PARTIAL", missing="Sell P&L/AR live canonical; later receipt not double-posted", scenario="T03 sell posts COGS/AR/revenue; later collection no second revenue", fin="critical", sec="med", integ="no double revenue", pkg="E1", blocker="legacy default"),
    "TX-03": dict(path="zar_post_accounting_event _physicalDelivery", symbol="physical receive/deliver", test="zar_accounting_p3c_scenarios_test.dart", runtime="LAB", status="LAB_ONLY", missing="Full/partial physical independent of cash; wrong cashbox reject", scenario="Partial delivery reduces obligation correctly; cash amount independent", fin="critical", sec="med", integ="movement vs cash", pkg="E1", blocker="lab-only"),
    "TX-04": dict(path="postCollection/postPayablePayment; ZarSettlement", symbol="AR collection / AP payment", test="foundation collection slice; p3c", runtime="legacy settlements primary", status="PARTIAL", missing="Collection/payment not revenue/expense; status must not flip direction", scenario="T01/T02 collection not income/expense", fin="critical", sec="med", integ="direction invariant", pkg="E1", blocker="legacy primary"),
    "TX-05": dict(path="supplierPrepayment handlers; bridge", symbol="vendor advance", test="p3c / foundation (partial)", runtime="LAB", status="LAB_ONLY", missing="Vendor advance before delivery; AP0 then apply", scenario="Prepay before delivery=advance; after delivery applied; remainder drops", fin="high", sec="med", integ="advance≠AP", pkg="E1", blocker="lab-only"),
    "TX-06": dict(path="customerAdvance handlers; bridge prepay", symbol="customer prepay liability", test="foundation deposit-related; p3c", runtime="LAB", status="LAB_ONLY", missing="Customer prepay liability not revenue until applied", scenario="Prepay before delivery=liability not revenue; apply/refund correct", fin="high", sec="med", integ="liability≠revenue", pkg="E1", blocker="lab-only"),
    "TX-07": dict(path="_deposit/_depositRefund; postDeposit", symbol="deposit/refund", test="foundation :: deposit creates payable not receivable or revenue", runtime="LAB", status="LAB_ONLY", missing="Deposit liability UX; refund without P&L; overpay explicit", scenario="Deposit liability; refund no P&L", fin="high", sec="med", integ="no P&L on refund", pkg="E1", blocker="lab-only / no ودیعه UI"),
    "TX-08": dict(path="custody economicKind; zar_physical_movement.dart", symbol="custody in/out", test="p5 A2 custody scope", runtime="LAB; home custody widget stub", status="LAB_ONLY", missing="Custody workflow UI; owned/P&L unaffected improperly", scenario="T06 custody physical+liability without unjustified owned/P&L", fin="critical", sec="med", integ="custody off-sheet", pkg="E1", blocker="UI unwired"),
    "TX-09": dict(path="_transfer; cashbox_screen; multi-cashbox", symbol="inter-till transfer", test="zar_accounting_p4_multicashbox_test.dart; zar_multi_cashbox_test.dart", runtime="cash transfer ops partial; gold/FX LAB", status="PARTIAL", missing="Gold/FX inter-branch canonical transfer; entity totals/person/profit stable", scenario="T06 transfer: entity total and person/profit unchanged", fin="high", sec="med", integ="zero-sum transfer", pkg="E1", blocker="cross-asset transfer lab"),
    "TX-10": dict(path="_expense; cashbox expense; ZarCashEntryKind.expense", symbol="expense with category", test="cashbox / foundation expense paths (partial)", runtime="legacy cash expense", status="PARTIAL", missing="GL expense default with correct report dating", scenario="Dr expense Cr cash/payable; appears in reports on correct date", fin="med", sec="low", integ="expense classification", pkg="E1", blocker="legacy vs GL"),
    "TX-11": dict(path="opening/openingInventory; _openingCapital", symbol="opening balances", test="cashbox_test / foundation opening", runtime="cash openings + engine types", status="PARTIAL", missing="Balanced CoA opening UI; incomplete labeled; not revenue/CF", scenario="Opening docs balanced with valid cost; incomplete labeled", fin="high", sec="med", integ="opening ≠ revenue", pkg="E1", blocker="UI incomplete"),
    "TX-12": dict(path="contribution/withdrawal; zar_capital_reports.dart", symbol="owner capital flows", test="zar_accounting_p5_capital_revenue_test.dart; p5 corrections owner capital", runtime="owner cash flows exist; equity GL LAB", status="PARTIAL", missing="Noncash capital + PB parity + real UI", scenario="Contribution Dr asset Cr capital; drawings reduce equity", fin="high", sec="med", integ="capital trace", pkg="E1", blocker="noncash/PB parity"),
    "TX-13": dict(path="postJournalReversal; p5 sales-return inject", symbol="purchase/sale return & void/correct", test="p5_corrections :: sales return reduces revenue; COGS reversal", runtime="test-level returns; no full ops return+physical", status="PARTIAL", missing="Full purchase/sale return ops reversing original cost and AR/AP/cash separately; audit; no fabricated negatives", scenario="Return reverses original cost and AR/AP/cash; physical movement retained; audited", fin="critical", sec="high", integ="return≠delete", pkg="E1", blocker="NOT banking (TX-17)"),
    "TX-14": dict(path="(no dedicated discount/اجرت poster)", symbol="—", test="none", runtime="none", status="MISSING", missing="Discount and labor/side-cost transaction types with tax/cost/price separation; fixtures before enable", scenario="Fixture: discount/اجرت basis, tax separate, cost vs price clear", fin="high", sec="low", integ="fixture-first", pkg="E2", blocker="types absent"),
    "TX-15": dict(path="(no inventory adjust/melt poster)", symbol="—", test="none", runtime="none", status="MISSING", missing="Stock adjust/shortage and purity/melt conversion with reason, purity conservation, cost effect", scenario="Adjust posts movement+reason; melt conserves pure gold unless shortage recorded", fin="critical", sec="med", integ="no silent edit of balances", pkg="E2", blocker="absent"),
    "TX-16": dict(path="(no multi-asset conversion poster)", symbol="—", test="none", runtime="none", status="MISSING", missing="FX/gold conversion and multi-asset settlement with real identities and trade-time rates; no implicit netting", scenario="Two real asset identities + rate at trade; approved policy; no silent net", fin="critical", sec="med", integ="no implicit netting", pkg="E2", blocker="absent"),
    "TX-17": dict(path="(no bank/POS accounts beyond cash)", symbol="—", test="none", runtime="none", status="MISSING", missing="Bank and POS: cash↔bank, bank↔bank, in-transit, reconcile; POS fee path", scenario="Bank transfer in-transit then cleared; POS fee expense; not cash until cleared", fin="critical", sec="high", integ="no premature cash", pkg="E2", blocker="NOT delivery/payment split (TX-01/03/04)"),
    "TX-18": dict(path="(no check lifecycle models)", symbol="—", test="none", runtime="none", status="MISSING", missing="Received/issued check cycle: issue/receive/collect/bounce/endorse/clear + due; bank recon; no cash before clear", scenario="Check received not cash until cleared; bounce reverses properly", fin="critical", sec="high", integ="instrument lifecycle", pkg="E2", blocker="NOT mixed basket (MIX-01)"),
    "TX-19": dict(path="zar_quick_add_canonical_bridge.dart; repository foundation branch", symbol="ZarQuickAddCanonicalBridge.postFromQuickAddDraft", test="zar_accounting_p3c_ui_bridge_test.dart", runtime="bridge exists; foundationEnabled never true in prod; legacy onSave primary", status="PARTIAL", missing="Every Quick Add/person/trade/settlement button → canonical writer; no bypass/double post", scenario="Each UI action hits canonical writer once; no duplicate JE", fin="critical", sec="med", integ="no bypass", pkg="E1-A", blocker="foundation off"),
    "TX-20": dict(path="operational_history_screen.dart; reminders/*", symbol="history/filters/due", test="operational_history_screen_test.dart (if present)", runtime="ops history filters partial", status="PARTIAL", missing="Open document drill; sync/action messages; due-today completeness", scenario="Filter by date/person/cashbox/asset/status; open JE; due today listed", fin="low", sec="low", integ="n/a", pkg="E4", blocker="journal drill incomplete"),
}

# Industry / RPT / CAP / UX / SYS / GATE / BIZ filled below via helper defaults + overrides


def _ind(prefix: str, name: str, extra: dict[str, dict[str, str]]) -> None:
    for i, row in extra.items():
        E[f"{prefix}-{i}"] = row


_ind(
    "GLD",
    "manufactured gold",
    {
        "01": dict(path="zar_feature_registry.dart manufacturedGold; zar_lab_industry_profile.dart", symbol="lab profile / registry undeveloped", test="p6_i1_lab_industry_profile_test.dart", runtime="lab Home default only", status="LAB_ONLY", missing="Independent manufactured-gold Home/Cashbox/Buy/Sell/Report — not melted rename", scenario="Manufactured shop paths distinct from melted", fin="critical", sec="low", integ="single ledger", pkg="E2", blocker="engine paths absent"),
        "02": dict(path="zar_industry_types.dart; zar_adaptive_experience.dart", symbol="piece fields (mostly hidden)", test="zar_industry_adaptive_test.dart", runtime="fields hidden", status="MISSING", missing="Piece identity, gross/net, stone weight, qty/value reconcile", scenario="Piece net metal excludes stone; qty and value reconcile", fin="critical", sec="low", integ="piece identity", pkg="E2", blocker="missing"),
        "03": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Wage/profit/discount ordering; separate cost vs revenue fixtures", scenario="اجرت basis order with tax; cost≠revenue fixtures", fin="high", sec="low", integ="fixture-first", pkg="E2", blocker="missing"),
        "04": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Specific manufactured inventory valuation; sale/stock turnover reports", scenario="Piece/invoice profit and turnover with dates; approved policy", fin="high", sec="low", integ="valuation policy", pkg="E2", blocker="missing"),
    },
)

_ind(
    "MLT",
    "melted",
    {
        "01": dict(path="ZarBusinessProfile.meltedGoldSimple; zar_adaptive_experience melted_gold; home widgets", symbol="melted adaptive defaults", test="p6_i1_lab_industry_profile_test; zar_industry_adaptive_test", runtime="lab defaults", status="PARTIAL", missing="Five full melted market paths + specialized dashboard/report", scenario="Melted dashboard shows purity/quote; no unrelated manufactured widgets", fin="critical", sec="low", integ="single ledger", pkg="E2", blocker="paths incomplete"),
        "02": dict(path="zar_domain_models fineness/mesghal; deal editors", symbol="weight/mesghal/purity/quote", test="zar_deal_pricing_test.dart", runtime="pricing helpers live", status="PARTIAL", missing="Ingot identity/provenance; quote vs weight separation complete", scenario="Quote separate from weight; purity provenance recorded", fin="high", sec="low", integ="identity", pkg="E2", blocker="provenance gaps"),
        "03": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Purity conversion, melt, shortage with pure-gold conservation and cost effect", scenario="Melt conserves pure gold unless shortage posted", fin="critical", sec="med", integ="conservation", pkg="E2", blocker="missing"),
        "04": dict(path="zar_capital_reports goldEquivalent; zar_reporting_engine WAC", symbol="gold-eq capital / WAC", test="zar_accounting_p5_* capital/conversion tests", runtime="engine LAB", status="PARTIAL", missing="Native weight P&L + trade-profit charts", scenario="WAC valid; 750-eq; weight profit with basis; native obligations", fin="critical", sec="low", integ="WAC", pkg="E1", blocker="charts/UI incomplete"),
    },
)

_ind(
    "FX",
    "FX",
    {
        "01": dict(path="ZarBusinessProfile.currencyUsdSimple; currency_catalog_screen; adaptive currency_fx", symbol="FX shop profile", test="zar_industry_adaptive_test", runtime="lab/partial catalog", status="PARTIAL", missing="Five-path FX shop; multi-currency dashboard parity; USD-only without gold fields", scenario="USD-only dashboard hides gold purity; EUR/AED/… supported", fin="critical", sec="low", integ="single ledger", pkg="E2", blocker="parity incomplete"),
        "02": dict(path="zar_asset_identity; currency catalog; backup codec", symbol="per-currency identity/scale", test="domain/backup currency tests (partial)", runtime="partial", status="PARTIAL", missing="Per-currency cost pool isolation fixture-proven in UI", scenario="T05 each currency separate cost pool; missing currency rejected", fin="critical", sec="med", integ="pool isolation", pkg="E2", blocker="fixtures incomplete"),
        "03": dict(path="fxBuyRate/fxSellRate; deal pricing", symbol="two-way rate/spread/fee", test="UNVERIFIED dedicated suite", runtime="rate fields exist", status="PARTIAL", missing="Managerial margin definition; conversion event log; valid conversion", scenario="Spread managerial ≠ official FX P&L; conversion logged", fin="high", sec="med", integ="event log", pkg="E2", blocker="margin definition open"),
        "04": dict(path="zar_accounting_policy DECISION", symbol="official FX policy", test="none", runtime="pending specialist", status="POLICY", missing="IAS21/local FX policy + accountant; managerial margin ≠ official P&L", scenario="Signed FX policy before official translation claims", fin="critical", sec="med", integ="policy", pkg="R", blocker="accountant"),
    },
)

_ind(
    "COIN",
    "coin",
    {
        "01": dict(path="zar_feature_registry coinsBars undeveloped; lab industry; coin inventory widget", symbol="lab coin defaults", test="p6_i1_lab_industry_profile_test", runtime="lab widget", status="LAB_ONLY", missing="Independent five-path coin/bar suite — not roadmap-only", scenario="Coin shop Buy/Sell/Cashbox/Home/Report with type+count", fin="critical", sec="low", integ="ledger", pkg="E2", blocker="undeveloped"),
        "02": dict(path="coin_catalog_screen; dealCoinLines in repository", symbol="coin catalog / lines", test="UNVERIFIED quick-add coin fields", runtime="catalog exists; quick-add fields often hidden", status="PARTIAL", missing="Type/cut/year/count/price; bars valid unit; never default to generic gold", scenario="Coin lines independent types; bar unit valid", fin="high", sec="low", integ="identity", pkg="E2", blocker="fields hidden"),
        "03": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Cost per identity; bubble/market vs profit separation per policy", scenario="WAC/Specific per policy; bubble ≠ trading profit", fin="high", sec="low", integ="policy", pkg="E2", blocker="missing"),
        "04": dict(path="zar_domain_backup_codec dealCoinLines/settlementCoinLines", symbol="coin child lines codec", test="test/zar_backup_coin_lines_roundtrip_test.dart", runtime="backup roundtrip", status="PARTIAL", missing="Real deal/settlement coin path QA beyond backup", scenario="dealCoinLines/settlementCoinLines exact after backup restore", fin="high", sec="med", integ="codec roundtrip", pkg="E2", blocker="live path QA"),
    },
)

_ind(
    "SLV",
    "silver",
    {
        "01": dict(path="zar_feature_registry silver undeveloped; silver inventory", symbol="lab silver", test="p6_i1_lab_industry_profile_test", runtime="lab", status="LAB_ONLY", missing="Five-path silver UX; bullion vs manufactured split", scenario="Silver Home/Cashbox/Buy/Sell/Report weight/purity", fin="critical", sec="low", integ="ledger", pkg="E2", blocker="undeveloped"),
        "02": dict(path="silver asset keys; zarDefaultSilverFineness", symbol="silver identity", test="domain model tests (partial)", runtime="keys exist", status="PARTIAL", missing="Independent silver cost pool + obligation semantics fixtures", scenario="Silver≠gold pools; native obligations correct", fin="critical", sec="med", integ="pool isolation", pkg="E2", blocker="fixtures"),
        "03": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Silver inventory/performance report qty/cost/market/margin", scenario="Silver report independent margins", fin="high", sec="low", integ="reporting", pkg="E2", blocker="missing"),
    },
)

_ind(
    "JWL",
    "jewelry",
    {
        "01": dict(path="zar_feature_registry jewelry roadmap; jewelryCatalog placeholder", symbol="placeholder widget", test="p6_i1_lab_industry_profile_test", runtime="lab stub", status="LAB_ONLY", missing="Piece catalog/inventory beyond stub", scenario="Jewelry 5 paths with piece catalog", fin="critical", sec="low", integ="ledger", pkg="E2", blocker="stub"),
        "02": dict(path="zar_industry_types jewelry; adaptive fields hidden", symbol="piece/stone/carat fields", test="zar_industry_adaptive_test", runtime="hidden", status="MISSING", missing="Stone/carat/net metal, certificate/serial", scenario="Stone weight separate from metal; serial/cert when applicable", fin="critical", sec="low", integ="piece identity", pkg="E2", blocker="missing"),
        "03": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Specific identification cost for jewelry; not fake average", scenario="Piece cost traced through sale/return/custody", fin="critical", sec="med", integ="specific ID", pkg="E2", blocker="missing"),
        "04": dict(path="—", symbol="—", test="none", runtime="none", status="MISSING", missing="Catalog P&L/turnover per piece", scenario="Per-piece purchase/sale/cost allocation reports", fin="high", sec="low", integ="reporting", pkg="E2", blocker="missing"),
    },
)

E["MIX-01"] = dict(
    path="ZarBusinessActivity.mixed; zar_adaptive_experience mixed; p6_i1 lab",
    symbol="mixed profile",
    test="test/p6_i1_lab_industry_profile_test.dart",
    runtime="lab mixed defaults",
    status="PARTIAL",
    missing="Combined dashboard/quick-add for arbitrary multi-industry combos",
    scenario="Melted+USD+coin mix: dashboard/quick-add match combo; ledger unchanged",
    fin="critical",
    sec="low",
    integ="single ledger",
    pkg="E2",
    blocker="combo UX incomplete",
)

# RPT 01-14
for i, (impl, path, test, status, missing, scen, pkg, blk) in {
    1: ("Shared report completeness", "zar_reporting_engine.dart ZarReportCompleteness", "p5_corrections report models; financial_reports_hub_screen_test", "PARTIAL", "Hydrated store status/date/workspace; unknown≠zero; export parity", "Degraded/unknown never shown as zero certainty", "E1", "export parity"),
    2: ("P&L complete", "ZarReportingEngine.profitAndLoss", "p5_corrections; zar_financial_report_export", "PARTIAL", "Full returns/opex/other + T07; GATE-05", "Revenue/returns/COGS/gross/opex/net; closing≠sales return", "E1", "GATE-05"),
    3: ("Balance sheet", "ZarReportingEngine.balanceSheet", "p5_corrections equity 125M counterexample", "PARTIAL", "A=L+E safeguards; off-sheet separate", "capital+RE+open P&L equity ties; no double-count", "E1", "signoff"),
    4: ("General journal", "ZarReportingEngine.generalJournal", "p5 report models", "PARTIAL", "Flutter drill/open document", "JE number/dates/person/event/actor/DrCr/memo/reversal drillable", "E1", "UI deferred"),
    5: ("General ledger", "ZarReportingEngine.generalLedger", "p5 report models", "PARTIAL", "Official GL table UI + disabled history", "opening/turnover/closing/running; parent no double-count", "E1", "UI"),
    6: ("Subsidiary ledger", "ZarReportingEngine.subsidiaryLedger", "p5 AR/AP flags", "PARTIAL", "Advance/deposit/custody/executory dimensions", "Person native opening/closing + AR/AP/advance/deposit/custody", "E1", "dimensions"),
    7: ("Six-column TB", "ZarReportingEngine.trialBalanceSixColumn", "p5 report models", "PARTIAL", "Actual Flutter table + drill", "opening/period/closing Dr/Cr totals; unusual balance", "E1", "UI"),
    8: ("Cash flow", "ZarReportingEngine.cashFlow", "p5_edge_cases; p5 capital cash flow", "PARTIAL", "Classification/reversal edge acceptance", "opening+net=closing; O/I/F; transfers/noncash excluded", "E1", "edges"),
    9: ("Inventory valuation", "ZarReportingEngine.inventoryValuation", "p5 report models", "PARTIAL", "Custody/owned + honest historical unavailability UI", "physical/owned/custody; cost/WAC/quote/gap", "E1", "UI honesty"),
    10: ("Report period filters", "zar_report_period.dart Jalali presets", "UNVERIFIED filter suite", "PARTIAL", "Asset/person/branch filters where attribution exists", "Jalali today/week/month/FY/custom filters work", "E1", "filters"),
    11: ("Simple Q&A vs Pro details", "financial_reports_hub_screen uiMode display-only", "financial_reports_hub_screen_test", "PARTIAL", "Debt/credit clarity; permissions independent", "Mode/profile change does not change numbers", "E4", "copy clarity"),
    12: ("CSV/PDF all completed reports", "zar_financial_report_export.dart; hub P&L only", "hub tests partial", "PARTIAL", "CSV/PDF for all completed reports with RTL metadata", "Export figures == on-screen; completeness labeled", "E1", "coverage"),
    13: ("GL/person/cash/cost/bank reconcile", "subsidiaryLedger reconciled flags", "p5 flags partial", "PARTIAL", "Hard errors on mismatch; advances separate", "Mismatch surfaces as error not silent", "E1", "hard errors"),
    14: ("Pro report pages real data", "financial_reports_hub views deferred", "financial_reports_hub_screen_test", "MISSING", "Full Journal/GL/Subledger/TB6/Inventory Flutter pages with Persian number asserts", "Pages show real JE numbers not empty widgets", "D", "deferred UI"),
}.items():
    E[f"RPT-{i:02d}"] = dict(
        path=path,
        symbol=impl,
        test=test,
        runtime="engine+hub partial; foundation lab for many",
        status=status,
        missing=missing,
        scenario=scen,
        fin="critical",
        sec="med",
        integ="report from ledger only",
        pkg=pkg,
        blocker=blk,
    )

for i, (impl, path, test, status, missing, scen, blk) in {
    1: ("Owner capital statement", "ZarCapitalReporting.ownerCapitalStatement", "p5 acceptance/capital tests", "PARTIAL", "Noncash valuation policy + correction trace", "opening+contribution−drawings with trace", "policy"),
    2: ("Book equity", "ZarCapitalReporting.bookEquity", "p5 BS equity tie", "PARTIAL", "T07 book equity UI", "Assets−liabilities=equity; not market", "UI"),
    3: ("Market net worth managerial", "ZarCapitalReporting.marketNetWorth", "p5 market valuation missing quote", "PARTIAL", "Stale/missing quote UX; no book fallback", "Missing quote → partial/unavailable not zero/book", "honesty"),
    4: ("Gold/FX equivalent capital", "ZarGoldEquivalentCapital", "p5 capital conversion exact arithmetic", "PARTIAL", "Full multi-unit negatives/missing-rate matrix", "120M→10g750/7.5g pure/USD400/IRR1.2B exact", "matrix"),
    5: ("Market rate quotes provenance", "zar_market_rate_quote.dart; hub marketQuotes", "p5 market valuation", "PARTIAL", "Provenance/stale labels; quotes never auto-post JE/COGS", "Quote change does not mutate journals/COGS", "auto-post guard"),
    6: ("Gold performance vs purchasing power", "zar_feature_registry goldTradePerformance undeveloped", "none", "MISSING", "Baseline charts trade profit vs purchasing power", "Real data charts not empty chrome", "undeveloped"),
}.items():
    E[f"CAP-{i:02d}"] = dict(
        path=path,
        symbol=impl,
        test=test,
        runtime="LAB/engine partial" if status != "MISSING" else "none",
        status=status,
        missing=missing,
        scenario=scen,
        fin="critical",
        sec="med",
        integ="quotes≠postings",
        pkg="E1" if status != "MISSING" else "E1",
        blocker=blk,
    )

# UX
ux = {
    "01": ("docs/design/p6/v3/REJECTION-NOTE.md", "P6.2 REJECTED", "P6-I1 evidence non-acceptance", "none acceptance", "BLOCKED", "Owner hero/GATE-06; no Flutter from rejected v2", "Compare old/v2/new with real renders; no implement from v2", "D", "UX-01 REJECTED"),
    "02": ("docs/design/p6/v3/concepts", "3 structural concepts", "design docs", "none", "MISSING", "Owner pick 1 of 3×5 heroes before expand", "Owner selects structural concept", "D", "owner pick"),
    "03": ("zar_appearance.dart Atelier/Pulse; P6-I1", "appearance tokens", "p6_i1_home_appearance_test", "lab shots", "LAB_ONLY", "Sellable contemporary/glass owner-approved look", "Owner accepts contemporary visual quality", "D", "not accepted"),
    "04": ("docs/design/p6/v2/brand; zar_brand.dart", "brand assets", "UNVERIFIED", "none", "MISSING", "Final logo/icon/wordmark/splash selection", "Owner picks from 3 independent marks", "D", "unselected"),
    "05": ("DESIGN.md; zar_theme.dart; zar_appearance.dart", "design tokens", "p6_i1_home_appearance_test", "lab", "PARTIAL", "Full semantic component library", "Tokens drive components/states", "E4", "library incomplete"),
    "06": ("DESIGN.md; zar_theme; persian formatters", "RTL/Jalali/light-dark", "formatter tests; appearance tests", "app RTL live", "PARTIAL", "P6 final copy/theming signed", "Both themes independent; Persian labels; Jalali", "E4", "final signoff"),
    "07": ("P6-D3 Windows docs; Windows debug evidence", "responsive", "Windows build Pass (I1)", "Windows debug", "PARTIAL", "Tablet split / desktop rail", "Mobile safe area; tablet split; desktop rail", "D", "layouts missing"),
    "08": ("ZarGlassTokens; reduceTransparency", "glass fallback", "p6_i1_home_appearance_test", "lab", "PARTIAL", "Weak-device glass fallback proven", "Financial text clear with reduced transparency", "E4", "device proof"),
    "09": ("DESIGN.md accessibility; reduceMotion", "a11y", "UNVERIFIED audit", "none", "PARTIAL", "WCAG 4.5:1 / SR / keyboard / 48dp", "Contrast and focus targets meet criteria", "E4", "audit missing"),
    "10": ("zar_home_widget_dashboard; _buildP6CustomizableHome", "customizable home", "p6_i1 tests; device shots", "lab .p6lab", "LAB_ONLY", "Capital/profit/due widgets in prod with permissions", "Home shows capital/profit/inventory/AR/AP/due with scope", "E4", "lab-only"),
    "11": ("cashbox_screen; zar_cashbox_picker_field", "cashbox UI", "cashbox tests", "legacy UI live", "PARTIAL", "Unified P6 cashbox design; owned/custody/transfer", "Picker filters owned/custody; no rival commercial till", "D", "redesign open"),
    "12": ("operational_people_screen", "people UI", "people_operational_ui_test", "legacy live", "PARTIAL", "P6 person detail/custody redesign", "Search; native balances; custody; drill", "D", "redesign open"),
    "13": ("confirmed_quick_add_sheet", "quick add", "p3c_ui_bridge_test", "live legacy+bridge", "PARTIAL", "P6 preview/confirm redesign without accounting jargon", "One action→form; preview; confirm; cash default", "D", "redesign open"),
    "14": ("confirmed_editors.dart", "ops forms", "editor tests partial", "live", "PARTIAL", "Full P6 form inventory redesign", "Buy/sell/receive/pay/deliver/settle/deposit/advance/custody/expense/capital/transfer forms", "D", "inventory incomplete"),
    "15": ("zar_home_widget_registry; zar_lab_industry_profile", "30 industry paths", "p6_i1_lab_industry_profile_test", "lab defaults", "LAB_ONLY", "6×5 real field/layout differences as product workflows", "Each industry path differs in fields/assets/layout", "E4", "defaults≠workflows"),
    "16": ("login_screen; zar_cloud_shell; zar_biometric_unlock; AUTH modes doc", "auth/onboarding/OTP/workspace", "zar_auth_gate tests; biometric unit/widget", "login live; biometric E2E blocked; workspace 404", "BLOCKED", "Disposable PB biometric E2E; workspace resolve; lab≠prod", "OTP/login errors retry; PIN; six-industry onboarding; opening", "E3", "biometric+workspace"),
    "17": ("backup_screen; zar_appearance_settings; membership", "settings/security/backup", "backup/membership tests partial", "partial device", "PARTIAL", "P6 settings IA; restore re-auth proven", "Profile/assets/mode/theme; restore requires re-auth", "E4", "re-auth proof"),
    "18": ("zar_cloud_shell sync banner; operational_pending_screen", "empty/offline/denied states", "pending screen tests partial", "partial", "PARTIAL", "All empty/offline/denied/degraded recovery paths", "Pending/rejected/degraded shown with recovery", "E4", "coverage gaps"),
    "19": ("financial_reports_hub; capital UI", "reports visual", "hub tests", "partial hub", "PARTIAL", "Full RPT/CAP visual design with real tables/charts", "Completeness/date/unit/drill/export visible", "D", "visual deferred"),
    "20": ("docs/design/p6 SCREEN-INVENTORY; NAVIGATION-MAP", "old→new map", "docs only", "none live matrix tool", "MISSING", "Live capability trace matrix; no silent deletes", "Every legacy capability traced or owner-approved removed", "D", "tooling absent"),
    "21": ("IRAN-MARKET research; requirements", "usability metrics", "none", "none", "MISSING", "Old/new task time/taps; RTL/large text; device jank study", "Measured improvement on Galaxy/moto/Windows", "D", "study absent"),
    "22": ("lib/repository_phase_a2_app_v2.dart home KPI assembly; zar_home_widget_*; financial_reports_hub_screen.dart", "UI must not compute finance — shell still builds ZarHomeWidgetValues / report folds", "p6_i1_home_appearance_test; p5_corrections", "partial asserts", "PARTIAL", "All numbers from canonical projections only; remove shell account-code/net folds as authority", "Widget asserts match canonical forms", "E1-A", "shell still folds some KPIs"),
}
for i, (path, symbol, test, runtime, status, missing, scen, pkg, blk) in ux.items():
    E[f"UX-{i}"] = dict(path=path, symbol=symbol, test=test, runtime=runtime, status=status, missing=missing, scenario=scen, fin="low" if not status.startswith("BLOCK") else "med", sec="high" if i == "16" else "low", integ="UX-22 no UI finance" if i == "22" else "n/a", pkg=pkg, blocker=blk)

# SYS — correct semantics
sys = {
    "01": ("lib/data/local/zar_accounting_sqlite*.dart; zar_persistent_accounting_repository.dart", "SQLite/Drift persistence + runAtomic", "zar_accounting_persistence_p2_test.dart", "LAB/memory paths common", "PARTIAL", "Real fault before/after ops; full rollback; restart not memory-only", "Crash mid-commit rolls back ops+accounting+outbox", "E1", "fault-injection gaps"),
    "02": ("rehydrateFromSqlite; zar_accounting_sqlite_io.dart", "hydration including cost", "persistence_p2; hydrate journal-without-lines fail-closed evidence", "fail-closed incomplete journals", "PARTIAL", "Full reopen: events/journals/lines/receipts/audit/period/roles/fulfilments/cost", "Reopen file restores complete state; incomplete journals fail loud", "E1", "device soak"),
    "03": ("server PB accounting hooks; pocketbase_accounting_* tests", "PB authoritative; client journals rejected", "server/tests/pocketbase_accounting_*; fixtures/accounting_parity_fixtures.json", "PB suites CI; flutter sync skip without snapshot", "PARTIAL", "HTTP real + shared Dart/JS fixtures exact values", "Client JE rejected; fixture parity exact", "E1", "snapshot skip"),
    "04": ("idempotency keys; fingerprint persistence", "SHA256 canonical idempotency", "foundation duplicate key replay; pocketbase_cloud_write_cas_test", "engine+CAS", "PARTIAL", "Crash/ack-lost replay; concurrent same-key", "Same key+payload → same receipt; different payload conflict", "E3", "device crash replay"),
    "05": ("domain validate; pocketbase_domain_write_invariants_test", "validation/FK/truncation", "pocketbase_domain_write_invariants_test.py", "CI PB", "PARTIAL", "Full FK catalog; fail-closed truncation", "Missing FK/workspace/person/asset rejected", "E1", "edge catalog"),
    "06": ("zar_restore*.js; transactional restore tests", "atomic restore + fulfilment history", "pocketbase_transactional_restore_test.py", "CI + prod evidence docs", "PARTIAL", "Cross-version fulfilment soak; invalid snapshot reject", "Restore atomic; dangling FK impossible; invalid backup rejected", "E3", "soak partial"),
    "07": ("zar_sync_outbox / zar_accounting_outbox", "outbox same-commit enqueue", "pocketbase_accounting_outbox_e2e_test.py; OFFLINE evidence", "partial; live drain skip without creds", "PARTIAL", "Offline/force-stop/reconnect drain HTTP; ack once", "Enqueue in same commit; drain once after reconnect", "E3", "cold-start open"),
    "08": ("snapshot consistency tests", "strict snapshot + ack validation", "pocketbase_snapshot_consistency_test.py; zar_accounting_sync_acceptance_test (skip without file)", "CI PB; flutter skip", "PARTIAL", "Provide snapshot artifact in CI; atomic apply/re-eval pending", "Workspace/key/fingerprint/effects validated; zero-JE ack ok", "E3", "flutter skip"),
    "09": ("ZarCloudSyncStatus.degraded; operational_pending_screen", "reject/conflict parks all effects", "pending screen tests partial", "partial UI", "PARTIAL", "Park journals/movements/cost/obligations; no silent sync", "Rejected effect excluded; UI pending clear", "E1", "UI gaps"),
    "10": ("multi-device soak evidence", "Android/Windows independent devices", "pocketbase_multi_device_cas_soak_test.py; MULTI-DEVICE evidence", "technical soak Pass historically", "PARTIAL", "Windows second-device continuous parity", "Two devices equal balances/COGS/person/receipts via real PB", "E3", "Windows continuity"),
    "11": ("backup_file_service; zar_domain_backup_codec; v11 tests", "JSON v11 complete / v10 limited", "zar_domain_backup_v11_accounting_test; zar_backup_v11_live_drain_test", "partial", "PARTIAL", "Full roundtrip prefs/cost/coin/receipts/audit/pending; secret scrub", "v11 roundtrip complete; secrets scrubbed", "E3", "scrub audit"),
    "12": ("zar_restore_routes; backup_screen", "restore owner reauth + drain once", "zar_backup_v11_live_drain_test", "partial", "PARTIAL", "Live 0→1→1 independent backup; owner reauth even v11", "Restore requires owner password; drain once", "E3", "live drain gate"),
    "13": ("pocketbase_authz_test; zar_workspace_membership", "workspace isolation + roles", "pocketbase_authz_test.py", "CI", "PARTIAL", "Full role matrix refresh/revoke device cases", "Unauth/revoked/cross-workspace denied; sensitive export gated", "E3", "device matrix"),
    "14": ("zar_local_db_encryption_*; LOCAL-DB-ENCRYPTION evidence", "encryption + lab segregation", "zar_local_db_encryption_test.dart", "Option A accepted historically", "PARTIAL", "Release no insecure memory fallback; .p6lab segregation; no secrets in git", "Release build refuses insecure fallback", "E3", "release proof"),
    "15": ("server/pb_migrations; pocketbase_migration_lineage_test.py", "migration/cutover/rollback", "pocketbase_migration_lineage_test.py", "CI lineage", "PARTIAL", "Real cutover/rollback reconciliation; no fabricated history; events preserved", "Ambiguous data quarantined; rollback keeps events; no prod migration without discipline", "E3", "NOT CI checks (GATE-02) — cutover evidence incomplete"),
    "16": ("pocketbase_otp_auth_test; zar_pocketbase_auth_service", "OTP/login production path", "pocketbase_otp_auth_test.py", "OTP stub in CI", "PARTIAL", "Real SMS/login before release; lab login segregated; clear retry errors", "Lab OTP ≠ prod SMS; retry message clear", "E3", "real SMS pending"),
    "17": ("zar_security_permissions.dart ZarUserPermissionSnapshot", "permission matrix profit/capital/reports/manual", "p5_corrections :: financial permissions owner/restricted/revoked", "permission model partial", "PARTIAL", "Owner DECISION matrix for profit/capital/manual; sensitive≠professional; refresh", "Owner/member/restricted/revoked scopes; canPostManualJournal gated", "R", "NOT lab package segregation (SYS-14) — owner decision open"),
}
for i, (path, symbol, test, runtime, status, missing, scen, pkg, blk) in sys.items():
    E[f"SYS-{i}"] = dict(path=path, symbol=symbol, test=test, runtime=runtime, status=status, missing=missing, scenario=scen, fin="high", sec="critical" if i in ("04", "13", "14", "17") else "high", integ="persistence/auth", pkg=pkg, blocker=blk)

gate = {
    "01": ("AGENTS.md; ENGINEERING-FIRST-ADR; stacked branches", "GitHub SoT process", "process", "PARTIAL", "Stacked PRs unmerged; no force/prod", "Feature branches stacked; history preserved", "E5", "unmerged"),
    "02": (".github/workflows phase_a2_ci + supply_chain", "CI cleanliness/secrets/SBOM/PB/Flutter", "Actions on PR #189", "PARTIAL", "Local green≠ship; keep skips explained", "No APK/DB/secrets in git; five checks green with reasons for skips", "E5", "ship discipline"),
    "03": ("docs/stabilization/*EVIDENCE*", "real evidence discipline", "evidence docs", "PARTIAL", "Every ID needs independent expected/actual", "Failed/skipped/not-run stated honestly", "E5", "matrix depth"),
    "04": ("TITAN-GOLD-REQUIREMENTS.csv; this corrected matrix", "stable register + coverage", "this builder", "PARTIAL", "PR ID discipline continuous", "IDs cited; no silent scope drift", "E5", "discipline"),
    "05": ("zar_accounting_p5_corrections_test; P5-CORRECTIONS evidence", "P5 safeguards", "p5_corrections groups A1–A3", "PARTIAL", "Re-verify on current HEAD; custody/pending UI", "Confirmed fulfilment; custody; no book substitution for market", "E1", "re-verify HEAD"),
    "06": ("P6 implementation gate docs", "design approval before Flutter", "GATE-06 OPEN", "BLOCKED", "Owner hero then all six industries/pages", "No design acceptance; I1 exception only", "D", "OPEN"),
    "07": ("INDUSTRIES.md; requirements GATE-07", "industry+bank/check completion", "none UAT", "MISSING", "Each industry workflow/financial parity/UAT", "No roadmap-only in full release", "E2", "not started"),
    "08": ("GATE-08; soak/release evidence", "commercial readiness", "RC2 soak docs", "MISSING", "QA+accountant+security+restore+owner signoff", "CI≠release", "R", "open"),
}
for i, (path, symbol, runtime, status, missing, scen, pkg, blk) in gate.items():
    E[f"GATE-{i}"] = dict(path=path, symbol=symbol, test="governance/evidence", runtime=runtime, status=status, missing=missing, scenario=scen, fin="n/a", sec="n/a", integ="governance", pkg=pkg, blocker=blk)

biz = {
    "01": ("MASTER-HANDOFF; p6-i1 shots", "sellable product quality", "MISSING", "Honest demo ≠ market-ready", "Usability/visual quality real; no false success claim", "R", "not ready"),
    "02": ("BIZ-02 DECISION", "subscription/trial", "MISSING", "Pricing/plans/gateway/entitlement by owner; no financial data delete", "Trial cannot wipe ledgers", "R", "undecided"),
    "03": ("IRAN-MARKET research", "Persian guide/support", "MISSING", "Newbie per-industry guide; synthetic demo data; support path", "Fresh user completes each industry with guide", "R", "absent"),
    "04": ("RELEASE-SIGNING; OFFSITE-BACKUP evidence", "privacy/release controls", "PARTIAL", "Retention/delete policy; error scrub; signing/rollback; OTP lab", "Scrubbed crash reports; signed release rollback path", "R", "P8 incomplete"),
    "05": ("flutter android/windows only", "platform scope", "MISSING", "Android/Windows current; iOS inspiration≠commitment; web/iOS owner decision", "No silent iOS/web commitment", "R", "owner"),
    "06": ("BIZ-06 DECISION", "Iran legal/tax compliance", "POLICY", "Accountant/legal invoice/tax/FX/inflation/currency approval; no unaudited IFRS claim", "Signed compliance note before commercial claims", "R", "legal+accountant"),
}
for i, (path, symbol, status, missing, scen, pkg, blk) in biz.items():
    E[f"BIZ-{i}"] = dict(path=path, symbol=symbol, test="product/governance", runtime="n/a", status=status, missing=missing, scenario=scen, fin="med", sec="med", integ="commercial", pkg=pkg, blocker=blk)


def main() -> None:
    rows = list(csv.DictReader(REG.open(encoding="utf-8-sig")))
    assert len(rows) == 153, len(rows)
    missing_ids = [r["ID"] for r in rows if r["ID"] not in E]
    if missing_ids:
        raise SystemExit(f"Evidence gaps for IDs: {missing_ids}")

    fields = [
        "RequirementID",
        "OriginalRequirement",
        "OriginalAcceptanceCriteria",
        "Category",
        "InitialStatus",
        "SourcePathAndSymbol",
        "ExactTestFileAndName",
        "RuntimeEvidence",
        "LifecycleStatus",
        "MissingBehavior",
        "IndependentExpectedScenario",
        "FinancialRisk",
        "SecurityRisk",
        "IntegrityRisk",
        "EngineeringPackage",
        "RemainingBlocker",
    ]
    out = []
    for r in rows:
        e = E[r["ID"]]
        out.append(
            {
                "RequirementID": r["ID"],
                "OriginalRequirement": r["Requirement"],
                "OriginalAcceptanceCriteria": r["AcceptanceCriteria"],
                "Category": r["Category"],
                "InitialStatus": r["InitialStatus"],
                "SourcePathAndSymbol": f"{e['path']} :: {e['symbol']}",
                "ExactTestFileAndName": e["test"],
                "RuntimeEvidence": e["runtime"],
                "LifecycleStatus": e["status"],
                "MissingBehavior": e["missing"],
                "IndependentExpectedScenario": e["scenario"],
                "FinancialRisk": e["fin"],
                "SecurityRisk": e["sec"],
                "IntegrityRisk": e["integ"],
                "EngineeringPackage": e["pkg"],
                "RemainingBlocker": e["blocker"],
            }
        )

    OUT_CSV.parent.mkdir(parents=True, exist_ok=True)
    with OUT_CSV.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(out)

    counts = Counter(r["LifecycleStatus"] for r in out)
    pkgs = Counter(r["EngineeringPackage"] for r in out)

    md = []
    md.append("# E0 CORRECTED Engineering Coverage Matrix")
    md.append("")
    md.append("**Status:** CORRECTED audit for independent review — **E0 NOT ACCEPTED**")
    md.append("**Supersedes:** `docs/stabilization/superseded/E0-REJECTED-semantic-misMap-2026-12-10/`")
    md.append("**Defect:** prior generator assigned unrelated semantics to Requirement IDs.")
    md.append("**Rule:** OriginalRequirement / OriginalAcceptanceCriteria copied verbatim from `TITAN-GOLD-REQUIREMENTS.csv` (registry untouched).")
    md.append("**Builder:** `tools/e0_corrected_matrix_builder.py`")
    md.append("")
    md.append("## Lifecycle histogram")
    md.append("")
    md.append("| Status | Count |")
    md.append("| --- | ---: |")
    for k, v in sorted(counts.items()):
        md.append(f"| `{k}` | {v} |")
    md.append("")
    md.append("## Package histogram")
    md.append("")
    md.append("| Package | Count |")
    md.append("| --- | ---: |")
    for k, v in sorted(pkgs.items()):
        md.append(f"| `{k}` | {v} |")
    md.append("")
    md.append("## Corrected critical examples (was wrong → now)")
    md.append("")
    md.append("| ID | Correct meaning (from register) |")
    md.append("| --- | --- |")
    for rid in ["PRD-05", "ACC-11", "ACC-14", "ACC-15", "ACC-16", "ACC-19", "ACC-23", "ACC-24", "TX-13", "TX-17", "TX-18", "SYS-15", "SYS-17"]:
        row = next(x for x in out if x["RequirementID"] == rid)
        md.append(f"| {rid} | {row['OriginalRequirement']} → status `{row['LifecycleStatus']}` / pkg `{row['EngineeringPackage']}` |")
    md.append("")
    md.append("## Full matrix")
    md.append("")
    md.append("| ID | Status | Pkg | Path/symbol | Test | Missing | Scenario | Blocker |")
    md.append("| --- | --- | --- | --- | --- | --- | --- | --- |")
    for r in out:
        def clip(s: str, n: int = 100) -> str:
            s = s.replace("|", "/").replace("\n", " ")
            return s if len(s) <= n else s[: n - 1] + "…"

        md.append(
            f"| {r['RequirementID']} | `{r['LifecycleStatus']}` | {r['EngineeringPackage']} | {clip(r['SourcePathAndSymbol'])} | {clip(r['ExactTestFileAndName'], 80)} | {clip(r['MissingBehavior'], 80)} | {clip(r['IndependentExpectedScenario'], 80)} | {clip(r['RemainingBlocker'], 60)} |"
        )
    md.append("")
    md.append("CSV companion has full Requirement + AcceptanceCriteria columns.")
    OUT_MD.write_text("\n".join(md) + "\n", encoding="utf-8")
    print("Wrote", OUT_CSV)
    print("Wrote", OUT_MD)
    print("status", dict(counts))
    print("packages", dict(pkgs))
    # sanity: known corrections
    assert "period" not in E["ACC-11"]["missing"].lower() or "NOT period" in E["ACC-11"]["blocker"]
    assert "Simple" in rows[4]["Requirement"] or rows[4]["ID"] == "PRD-05"
    print("sanity OK")


if __name__ == "__main__":
    main()
