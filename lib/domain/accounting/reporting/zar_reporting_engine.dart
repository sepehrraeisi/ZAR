import '../../zar_domain_models.dart';
import '../zar_account.dart';
import '../zar_accounting_ledger_store.dart';
import '../zar_accounting_types.dart';
import '../zar_asset_identity.dart';
import '../zar_inventory_accounting.dart';
import '../zar_journal.dart';
import '../zar_cost_layer_reconciliation.dart';
import '../zar_obligation_scope.dart';
import '../zar_trade_obligation.dart';
import 'zar_report_models.dart';
import 'zar_report_period.dart';

/// Canonical financial report builders over [ZarAccountingLedgerStore].
///
/// Default [scope] is [ZarAccountingEffectScope.confirmed] (acknowledged only).
/// Provisional packs must be requested explicitly and are never labeled complete.
class ZarReportingEngine {
  ZarReportingEngine(
    this.store, {
    this.scope = ZarAccountingEffectScope.confirmed,
  });

  final ZarAccountingLedgerStore store;
  final ZarAccountingEffectScope scope;

  ZarReportCompleteness get _ledgerCompleteness {
    if (scope == ZarAccountingEffectScope.confirmed) {
      if (store.hasProvisionalEvents ||
          store.hasUnconfirmedOrDegradedEvents ||
          store.hasMissingSyncStatusEvents) {
        return ZarReportCompleteness.incomplete;
      }
      return ZarReportCompleteness.complete;
    }
    // Explicit provisional pack: always incomplete by definition.
    return ZarReportCompleteness.incomplete;
  }

  Iterable<ZarJournalEntry> _postedJournals({
    DateTime? asOf,
    ZarReportPeriod? period,
    DateTime? beforeExclusive,
  }) sync* {
    for (final j in store.journals.values) {
      if (j.workspaceId != store.workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
      if (beforeExclusive != null && !j.effectiveAt.isBefore(beforeExclusive)) {
        continue;
      }
      if (period != null && !period.contains(j.effectiveAt)) continue;
      yield j;
    }
  }

  ZarAccount? _account(String id) => store.accounts[id];

  bool _isCashboxAccount(ZarAccount a) =>
      (a.systemRole ?? '').startsWith(ZarAccountSystemRole.cashboxPrefix);

  /// Signed normal-balance amount for an account over selected journals.
  BigInt _signedBalance(
    String accountId, {
    DateTime? asOf,
    ZarReportPeriod? period,
    DateTime? beforeExclusive,
  }) {
    final account = _account(accountId);
    if (account == null) return BigInt.zero;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in _postedJournals(
      asOf: asOf,
      period: period,
      beforeExclusive: beforeExclusive,
    )) {
      for (final line in j.lines) {
        if (line.accountId != accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return account.normalBalance == ZarNormalBalance.debit
        ? debit - credit
        : credit - debit;
  }

  ({BigInt debit, BigInt credit}) _rawDc(
    String accountId, {
    DateTime? asOf,
    ZarReportPeriod? period,
    DateTime? beforeExclusive,
  }) {
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in _postedJournals(
      asOf: asOf,
      period: period,
      beforeExclusive: beforeExclusive,
    )) {
      for (final line in j.lines) {
        if (line.accountId != accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return (debit: debit, credit: credit);
  }

  ZarProfitAndLossReport profitAndLoss({
    ZarReportPeriod? period,
    DateTime? asOf,
  }) {
    var revenueCredit = BigInt.zero;
    var revenueDebit = BigInt.zero;
    var cogs = BigInt.zero;
    var opex = BigInt.zero;
    var other = BigInt.zero;

    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      final raw = _rawDc(a.accountId, asOf: asOf, period: period);
      switch (a.accountType) {
        case ZarAccountType.revenue:
          revenueCredit += raw.credit;
          revenueDebit += raw.debit;
        case ZarAccountType.cogs:
          cogs += raw.debit - raw.credit;
        case ZarAccountType.expense:
          opex += raw.debit - raw.credit;
        case ZarAccountType.otherGainLoss:
          other += _signedBalance(a.accountId, asOf: asOf, period: period);
        default:
          break;
      }
    }

    final revenue = revenueCredit;
    final returns = revenueDebit;
    final netSales = revenue - returns;
    final gross = netSales - cogs;
    final net = gross - opex + other;
    final cogsSales = _cogsCompletenessPerSale(period: period, asOf: asOf);
    final missing = cogsSales.any((s) => s.status == ZarCogsSaleStatus.missing);
    final complete = !missing &&
        _ledgerCompleteness == ZarReportCompleteness.complete;

    double? margin;
    if (netSales > BigInt.zero) {
      margin = gross.toDouble() / netSales.toDouble() * 100.0;
    }

    return ZarProfitAndLossReport(
      revenue: revenue,
      returns: returns,
      netSales: netSales,
      cogs: cogs,
      grossProfit: gross,
      grossMarginPercent: missing ? null : margin,
      operatingExpenses: opex,
      otherIncomeExpense: other,
      netProfit: net,
      cogsSales: cogsSales,
      completeness: complete
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: missing
          ? 'بهای تمام‌شده برای حداقل یک فروش شناسایی‌شده ناقص است؛ سود قطعی ارائه نمی‌شود.'
          : _ledgerCompleteness == ZarReportCompleteness.incomplete
              ? 'آثار موقت/ردشده/ناقص از گزارش قطعی جدا شده‌اند.'
              : null,
    );
  }

  List<ZarCogsSaleLine> _cogsCompletenessPerSale({
    ZarReportPeriod? period,
    DateTime? asOf,
  }) {
    final out = <ZarCogsSaleLine>[];
    final revenueIds = store.accounts.values
        .where((a) => a.accountType == ZarAccountType.revenue && a.postingAllowed)
        .map((a) => a.accountId)
        .toSet();
    final cogsIds = store.accounts.values
        .where((a) => a.accountType == ZarAccountType.cogs && a.postingAllowed)
        .map((a) => a.accountId)
        .toSet();

    final byEvent = <String, ({BigInt rev, BigInt cogs})>{};
    for (final j in _postedJournals(asOf: asOf, period: period)) {
      final ev = store.events[j.eventId];
      if (ev == null || ev.economicType != ZarSettlementEconomicType.delivery) {
        continue;
      }
      var rev = BigInt.zero;
      var cg = BigInt.zero;
      for (final line in j.lines) {
        if (revenueIds.contains(line.accountId)) {
          rev += line.creditToman - line.debitToman;
        }
        if (cogsIds.contains(line.accountId)) {
          cg += line.debitToman - line.creditToman;
        }
      }
      final prev = byEvent[j.eventId];
      if (prev == null) {
        byEvent[j.eventId] = (rev: rev, cogs: cg);
      } else {
        byEvent[j.eventId] = (rev: prev.rev + rev, cogs: prev.cogs + cg);
      }
    }

    for (final e in byEvent.entries) {
      if (e.value.rev <= BigInt.zero) continue;
      var invCredit = BigInt.zero;
      var stampedValidZero = false;
      for (final j in _postedJournals(asOf: asOf, period: period)) {
        if (j.eventId != e.key) continue;
        if ((j.memo ?? '').contains('cogs:validZero')) {
          stampedValidZero = true;
        }
        for (final line in j.lines) {
          final acct = _account(line.accountId);
          if (acct == null) continue;
          if (acct.accountType == ZarAccountType.asset &&
              (acct.systemRole == ZarAccountSystemRole.inventoryGold ||
                  acct.systemRole == ZarAccountSystemRole.inventoryFx ||
                  acct.systemRole == ZarAccountSystemRole.inventoryCoin ||
                  acct.systemRole == ZarAccountSystemRole.inventorySilver ||
                  acct.code.startsWith('14') ||
                  acct.code == '1300')) {
            invCredit += line.creditToman;
          }
        }
      }
      for (final a in store.audits) {
        if (a.eventId == e.key &&
            (a.detail ?? '').contains('cogs:validZero')) {
          stampedValidZero = true;
        }
      }
      final ZarCogsSaleStatus resolved;
      if (e.value.cogs > BigInt.zero &&
          invCredit > BigInt.zero &&
          e.value.cogs == invCredit) {
        resolved = ZarCogsSaleStatus.matched;
      } else if (e.value.cogs == BigInt.zero &&
          invCredit == BigInt.zero &&
          stampedValidZero) {
        // Affirmative engine stamp required — silence is not valid zero.
        resolved = ZarCogsSaleStatus.validZero;
      } else if (e.value.cogs > BigInt.zero &&
          invCredit > BigInt.zero &&
          e.value.cogs != invCredit) {
        // Both sides present but amounts disagree — not definitive.
        resolved = ZarCogsSaleStatus.missing;
      } else {
        resolved = ZarCogsSaleStatus.missing;
      }
      out.add(
        ZarCogsSaleLine(
          eventId: e.key,
          revenueToman: e.value.rev,
          cogsToman: e.value.cogs,
          status: resolved,
        ),
      );
    }
    return out;
  }

  ZarBalanceSheetReport balanceSheet({DateTime? asOf}) {
    final assets = <ZarBalanceSheetSectionRow>[];
    final liabilities = <ZarBalanceSheetSectionRow>[];
    final equity = <ZarBalanceSheetSectionRow>[];
    var totalA = BigInt.zero;
    var totalL = BigInt.zero;
    var totalE = BigInt.zero;

    // Unclosed P&L always rolls into equity alongside existing RE/capital.
    // Closing entries that zero revenue/cogs/expense leave pl.netProfit == 0
    // so there is no double-count after period close.
    final pl = profitAndLoss(asOf: asOf);
    final includeOpenPl = pl.netProfit != BigInt.zero;

    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      // Skip P&L accounts on BS face — rolled into equity below.
      if (a.accountType == ZarAccountType.revenue ||
          a.accountType == ZarAccountType.cogs ||
          a.accountType == ZarAccountType.expense ||
          a.accountType == ZarAccountType.otherGainLoss) {
        continue;
      }
      final bal = _signedBalance(a.accountId, asOf: asOf);
      if (bal == BigInt.zero) continue;
      switch (a.accountType) {
        case ZarAccountType.asset:
          assets.add(
            ZarBalanceSheetSectionRow(
              accountId: a.accountId,
              code: a.code,
              name: a.name,
              balanceToman: bal,
            ),
          );
          totalA += bal;
        case ZarAccountType.liability:
          liabilities.add(
            ZarBalanceSheetSectionRow(
              accountId: a.accountId,
              code: a.code,
              name: a.name,
              balanceToman: bal,
            ),
          );
          totalL += bal;
        case ZarAccountType.equity:
          // Present equity on credit convention so drawings reduce total equity.
          final equityCredit = a.normalBalance == ZarNormalBalance.credit
              ? bal
              : -bal;
          equity.add(
            ZarBalanceSheetSectionRow(
              accountId: a.accountId,
              code: a.code,
              name: a.name,
              balanceToman: equityCredit,
            ),
          );
          totalE += equityCredit;
        default:
          break;
      }
    }

    if (includeOpenPl) {
      equity.add(
        ZarBalanceSheetSectionRow(
          accountId: 'synth-period-pl',
          code: 'PL',
          name: 'سود/زیان دوره (بسته نشده)',
          balanceToman: pl.netProfit,
        ),
      );
      totalE += pl.netProfit;
    }

    assets.sort((a, b) => a.code.compareTo(b.code));
    liabilities.sort((a, b) => a.code.compareTo(b.code));
    equity.sort((a, b) => a.code.compareTo(b.code));

    final offSheet = <ZarOffSheetItem>[];
    var obligationIncomplete = false;
    for (final o in store.obligations.values) {
      if (o.workspaceId != store.workspaceId) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      final scopedRem = _scopedObligationRemainingAsOf(o, asOf: asOf);
      if (scopedRem.isUnsafe) obligationIncomplete = true;
      final rem = scopedRem.remainingQuantity;
      if (ZarExactDecimal.parse(rem).unscaled == BigInt.zero) continue;
      if (o.economicKind == ZarObligationEconomicKind.executoryTrade ||
          o.economicKind == ZarObligationEconomicKind.custody) {
        offSheet.add(
          ZarOffSheetItem(
            kind: o.economicKind.name,
            personId: o.personId,
            assetKey: o.assetIdentity.key,
            quantity: rem,
            label: o.economicKind == ZarObligationEconomicKind.custody
                ? 'امانت/کنترل غیرمالکانه'
                : 'تعهد اجرایی (شناسایی‌نشده)',
          ),
        );
      }
    }

    // Custody physical qty — same confirmed/provisional/rejected scope as ledger.
    final custodyKeys = <String>{};
    for (final m in store.movements.values) {
      if (m.ownership != ZarOwnershipKind.consignment) continue;
      if (!store.includesEvent(m.eventId, scope)) continue;
      custodyKeys.add(m.assetIdentity.key);
    }
    for (final key in custodyKeys) {
      var qty = ZarExactDecimal.parse('0');
      for (final m in store.movements.values) {
        if (m.assetIdentity.key != key) continue;
        if (m.ownership != ZarOwnershipKind.consignment) continue;
        if (!store.includesEvent(m.eventId, scope)) continue;
        if (asOf != null && m.effectiveAt.isAfter(asOf)) continue;
        qty = qty.add(ZarExactDecimal.parseSigned(m.quantityDelta));
      }
      if (qty.unscaled == BigInt.zero) continue;
      offSheet.add(
        ZarOffSheetItem(
          kind: 'custodyPhysical',
          personId: '',
          assetKey: key,
          quantity: qty.toString(),
          label: 'موجودی امانی فیزیکی',
        ),
      );
    }

    final diff = totalA - (totalL + totalE);
    final balanced = diff == BigInt.zero;
    final complete = balanced &&
        pl.completeness == ZarReportCompleteness.complete &&
        _ledgerCompleteness == ZarReportCompleteness.complete &&
        !obligationIncomplete;
    return ZarBalanceSheetReport(
      assets: assets,
      liabilities: liabilities,
      equity: equity,
      totalAssets: totalA,
      totalLiabilities: totalL,
      totalEquity: totalE,
      difference: diff,
      offSheet: offSheet,
      completeness: complete
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: !balanced
          ? 'اختلاف ترازنامه — گزارش کامل اعلام نمی‌شود.'
          : (obligationIncomplete
              ? 'بازسازی تعهدات off-sheet ناقص است.'
              : pl.note),
    );
  }

  /// Reconstruct remaining obligation for [scope] from fulfilment history.
  ///
  /// Propagates [ZarScopedObligationQuantity.completeness] to consumers.
  ZarScopedObligationQuantity _scopedObligationRemainingAsOf(
    ZarTradeObligation o, {
    DateTime? asOf,
  }) {
    final scoped = ZarObligationScope.remaining(
      store: store,
      obligation: o,
      scope: scope,
      asOf: asOf,
    );
    // Prefer TOMAN control reconstruction from person journal lines when
    // remainingQuantity reflects present-day state after later settlements and
    // as-of reconstruction without fulfilment history needs account lines.
    if (asOf != null &&
        scoped.completeness == ZarReportCompleteness.incomplete &&
        o.assetIdentity.key == 'currency:TOMAN' &&
        (o.isRecognizedReceivable ||
            o.isRecognizedPayable ||
            o.economicKind == ZarObligationEconomicKind.customerDeposit ||
            o.economicKind == ZarObligationEconomicKind.customerAdvance ||
            o.economicKind == ZarObligationEconomicKind.supplierPrepayment)) {
      final control = _personControlRemainingAsOf(
        personId: o.personId,
        economicKind: o.economicKind,
        asOf: asOf,
        fallback: scoped.remainingQuantity,
        obligation: o,
      );
      // Person-level control journals are not obligation-specific evidence.
      // Differing from the unsafe fallback may recover a quantity for display
      // but must never upgrade incompleteness to COMPLETE.
      if (control != scoped.remainingQuantity) {
        return ZarScopedObligationQuantity(
          remainingQuantity: control,
          completeness: ZarReportCompleteness.incomplete,
          noteFa: scoped.noteFa ??
              'بازسازی کنترلی بدون شواهد کافی برای این تعهد؛ ناقص است.',
        );
      }
      return scoped;
    }
    return scoped;
  }

  String _personControlRemainingAsOf({
    required String personId,
    required ZarObligationEconomicKind economicKind,
    required DateTime asOf,
    required String fallback,
    required ZarTradeObligation obligation,
  }) {
    // Reconstruct from original open amount minus postings through asOf on the
    // matching control account for this person.
    String? role;
    var signFlip = false;
    switch (economicKind) {
      case ZarObligationEconomicKind.recognizedReceivable:
        role = ZarAccountSystemRole.arControl;
      case ZarObligationEconomicKind.recognizedPayable:
        role = ZarAccountSystemRole.apControl;
        signFlip = true;
      case ZarObligationEconomicKind.customerDeposit:
        role = ZarAccountSystemRole.customerDeposits;
        signFlip = true;
      case ZarObligationEconomicKind.customerAdvance:
        role = ZarAccountSystemRole.customerAdvances;
        signFlip = true;
      case ZarObligationEconomicKind.supplierPrepayment:
        role = ZarAccountSystemRole.supplierAdvances;
      default:
        return fallback;
    }
    final acct = store.findRole(role);
    if (acct == null) return fallback;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in _postedJournals(asOf: asOf)) {
      for (final line in j.lines) {
        if (line.accountId != acct.accountId) continue;
        if (line.personId != personId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    final opened = BigInt.tryParse(obligation.originalQuantity) ?? BigInt.zero;
    final siblings = store.obligations.values.where(
      (x) =>
          x.personId == personId &&
          x.economicKind == economicKind &&
          x.assetIdentity.key == 'currency:TOMAN' &&
          !x.openedAt.isAfter(asOf),
    );
    if (siblings.length > 1) {
      if (obligation.closedAt != null && obligation.closedAt!.isAfter(asOf)) {
        return obligation.originalQuantity;
      }
      return fallback;
    }
    if (signFlip) {
      final liabilityRem = credit - debit;
      return (liabilityRem < BigInt.zero ? BigInt.zero : liabilityRem).toString();
    }
    if (debit == BigInt.zero && credit == BigInt.zero) {
      return opened.toString();
    }
    final rem = debit - credit;
    return (rem < BigInt.zero ? BigInt.zero : rem).toString();
  }

  ZarTrialBalanceSixColumnReport trialBalanceSixColumn({
    required ZarReportPeriod period,
  }) {
    final rows = <ZarTrialBalanceSixColumnRow>[];
    var tOd = BigInt.zero,
        tOc = BigInt.zero,
        tPd = BigInt.zero,
        tPc = BigInt.zero,
        tCd = BigInt.zero,
        tCc = BigInt.zero;

    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      final open = _rawDc(a.accountId, beforeExclusive: period.fromInclusive);
      final per = _rawDc(a.accountId, period: period);
      final close = _rawDc(a.accountId, asOf: period.toInclusive);
      if (open.debit == BigInt.zero &&
          open.credit == BigInt.zero &&
          per.debit == BigInt.zero &&
          per.credit == BigInt.zero &&
          close.debit == BigInt.zero &&
          close.credit == BigInt.zero) {
        continue;
      }

      final signedClose = a.normalBalance == ZarNormalBalance.debit
          ? close.debit - close.credit
          : close.credit - close.debit;
      final unusual = signedClose < BigInt.zero;

      // Present closing as single-sided columns (debit or credit side).
      final closeDebit = a.normalBalance == ZarNormalBalance.debit
          ? (signedClose >= BigInt.zero ? signedClose : BigInt.zero)
          : (signedClose < BigInt.zero ? -signedClose : BigInt.zero);
      final closeCredit = a.normalBalance == ZarNormalBalance.credit
          ? (signedClose >= BigInt.zero ? signedClose : BigInt.zero)
          : (signedClose < BigInt.zero ? -signedClose : BigInt.zero);

      final openSigned = a.normalBalance == ZarNormalBalance.debit
          ? open.debit - open.credit
          : open.credit - open.debit;
      final openDebit = a.normalBalance == ZarNormalBalance.debit
          ? (openSigned >= BigInt.zero ? openSigned : BigInt.zero)
          : (openSigned < BigInt.zero ? -openSigned : BigInt.zero);
      final openCredit = a.normalBalance == ZarNormalBalance.credit
          ? (openSigned >= BigInt.zero ? openSigned : BigInt.zero)
          : (openSigned < BigInt.zero ? -openSigned : BigInt.zero);

      rows.add(
        ZarTrialBalanceSixColumnRow(
          accountId: a.accountId,
          code: a.code,
          name: a.name,
          openingDebit: openDebit,
          openingCredit: openCredit,
          periodDebit: per.debit,
          periodCredit: per.credit,
          closingDebit: closeDebit,
          closingCredit: closeCredit,
          unusualBalance: unusual,
        ),
      );
      tOd += openDebit;
      tOc += openCredit;
      tPd += per.debit;
      tPc += per.credit;
      tCd += closeDebit;
      tCc += closeCredit;
    }
    rows.sort((a, b) => a.code.compareTo(b.code));
    return ZarTrialBalanceSixColumnReport(
      rows: rows,
      totalOpeningDebit: tOd,
      totalOpeningCredit: tOc,
      totalPeriodDebit: tPd,
      totalPeriodCredit: tPc,
      totalClosingDebit: tCd,
      totalClosingCredit: tCc,
      completeness: _ledgerCompleteness,
    );
  }

  ZarGeneralJournalReport generalJournal({ZarReportPeriod? period}) {
    final lines = <ZarGeneralJournalLine>[];
    final journals = _postedJournals(period: period).toList()
      ..sort((a, b) => a.effectiveAt.compareTo(b.effectiveAt));
    for (final j in journals) {
      for (final line in j.lines) {
        final a = _account(line.accountId);
        lines.add(
          ZarGeneralJournalLine(
            journalId: j.journalId,
            documentNumber: j.documentNumber,
            eventId: j.eventId,
            effectiveAt: j.effectiveAt,
            accountId: line.accountId,
            accountCode: a?.code ?? '',
            accountName: a?.name ?? '',
            debitToman: line.debitToman,
            creditToman: line.creditToman,
            memo: line.memo ?? j.memo,
            createdAt: j.createdAt,
            actorId: j.actorId,
            personId: line.personId,
            reversesJournalId: j.reversesJournalId,
          ),
        );
      }
    }
    return ZarGeneralJournalReport(
      lines: lines,
      completeness: _ledgerCompleteness,
    );
  }

  ZarGeneralLedgerReport generalLedger({ZarReportPeriod? period}) {
    final accounts = <ZarGeneralLedgerAccount>[];
    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      final journals = _postedJournals(period: period).toList()
        ..sort((a, b) => a.effectiveAt.compareTo(b.effectiveAt));
      final lines = <ZarGeneralLedgerLine>[];
      var running = BigInt.zero;
      // Opening running balance before period.
      if (period != null) {
        running = _signedBalance(
          a.accountId,
          beforeExclusive: period.fromInclusive,
        );
      }
      for (final j in journals) {
        for (final line in j.lines) {
          if (line.accountId != a.accountId) continue;
          if (a.normalBalance == ZarNormalBalance.debit) {
            running += line.debitToman - line.creditToman;
          } else {
            running += line.creditToman - line.debitToman;
          }
          lines.add(
            ZarGeneralLedgerLine(
              journalId: j.journalId,
              documentNumber: j.documentNumber,
              eventId: j.eventId,
              effectiveAt: j.effectiveAt,
              debitToman: line.debitToman,
              creditToman: line.creditToman,
              runningBalanceToman: running,
              memo: line.memo ?? j.memo,
            ),
          );
        }
      }
      if (lines.isEmpty && running == BigInt.zero) continue;
      accounts.add(
        ZarGeneralLedgerAccount(
          accountId: a.accountId,
          code: a.code,
          name: a.name,
          lines: lines,
          closingBalanceToman: running,
        ),
      );
    }
    accounts.addAll(_parentRollups(accounts));
    accounts.sort((a, b) => a.code.compareTo(b.code));
    return ZarGeneralLedgerReport(
      accounts: accounts,
      completeness: _ledgerCompleteness,
    );
  }

  ZarSubsidiaryLedgerReport subsidiaryLedger({DateTime? asOf}) {
    final lines = <ZarSubsidiaryLedgerLine>[];
    var subAr = BigInt.zero;
    var subAp = BigInt.zero;
    var obligationIncomplete = false;
    for (final o in store.obligations.values) {
      if (o.workspaceId != store.workspaceId) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      final scopedRem = _scopedObligationRemainingAsOf(o, asOf: asOf);
      if (scopedRem.isUnsafe) obligationIncomplete = true;
      final rem = scopedRem.remainingQuantity;
      if (ZarExactDecimal.parse(rem).unscaled == BigInt.zero) continue;
      if (o.economicKind != ZarObligationEconomicKind.recognizedReceivable &&
          o.economicKind != ZarObligationEconomicKind.recognizedPayable &&
          o.economicKind != ZarObligationEconomicKind.customerDeposit &&
          o.economicKind != ZarObligationEconomicKind.customerAdvance &&
          o.economicKind != ZarObligationEconomicKind.supplierPrepayment) {
        continue;
      }
      lines.add(
        ZarSubsidiaryLedgerLine(
          personId: o.personId,
          assetKey: o.assetIdentity.key,
          direction: o.direction.name,
          economicKind: o.economicKind.name,
          quantity: rem,
          obligationId: o.obligationId,
        ),
      );
      if (o.economicKind == ZarObligationEconomicKind.recognizedReceivable &&
          o.assetIdentity.key == 'currency:TOMAN') {
        subAr += BigInt.parse(rem);
      }
      if (o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
          o.assetIdentity.key == 'currency:TOMAN') {
        subAp += BigInt.parse(rem);
      }
    }
    final ar =
        store.findRole(ZarAccountSystemRole.arControl)?.accountId;
    final ap =
        store.findRole(ZarAccountSystemRole.apControl)?.accountId;
    final arBal = ar == null ? BigInt.zero : _signedBalance(ar, asOf: asOf);
    final apBal = ap == null ? BigInt.zero : _signedBalance(ap, asOf: asOf);
    final reconciled = arBal == subAr && apBal == subAp;
    final base = reconciled
        ? _ledgerCompleteness
        : ZarReportCompleteness.incomplete;
    return ZarSubsidiaryLedgerReport(
      lines: lines,
      arControlToman: arBal,
      apControlToman: apBal,
      subsidiaryArToman: subAr,
      subsidiaryApToman: subAp,
      reconciled: reconciled,
      completeness: obligationIncomplete
          ? ZarReportCompleteness.incomplete
          : base,
    );
  }

  ZarCashFlowSection? _classifyCashFlow(
    ZarSettlementEconomicType t, {
    String? eventId,
  }) {
    // Reversals follow the original economic event when linked.
    if (eventId != null) {
      for (final j in store.journals.values) {
        if (j.eventId != eventId) continue;
        final reversed = j.reversesJournalId;
        if (reversed == null) continue;
        final orig = store.journals[reversed];
        if (orig == null) continue;
        final origEv = store.events[orig.eventId];
        if (origEv != null) {
          return _classifyCashFlow(origEv.economicType);
        }
      }
    }
    switch (t) {
      case ZarSettlementEconomicType.transfer:
        return ZarCashFlowSection.eliminatedTransfer;
      case ZarSettlementEconomicType.contribution:
      case ZarSettlementEconomicType.withdrawal:
        return ZarCashFlowSection.financing;
      case ZarSettlementEconomicType.opening:
      case ZarSettlementEconomicType.openingInventory:
      case ZarSettlementEconomicType.openingReceivable:
      case ZarSettlementEconomicType.openingPayable:
        // Opening balances belong in the opening position, not period flow.
        return ZarCashFlowSection.openingBalance;
      case ZarSettlementEconomicType.collection:
      case ZarSettlementEconomicType.deposit:
      case ZarSettlementEconomicType.depositRefund:
      case ZarSettlementEconomicType.expense:
      case ZarSettlementEconomicType.payablePayment:
      case ZarSettlementEconomicType.supplierPrepayment:
      case ZarSettlementEconomicType.customerAdvance:
      case ZarSettlementEconomicType.delivery:
      case ZarSettlementEconomicType.saleReturn:
      case ZarSettlementEconomicType.purchaseReturn:
        return ZarCashFlowSection.operating;
      case ZarSettlementEconomicType.manualJournal:
      case ZarSettlementEconomicType.agreementCancellation:
      case ZarSettlementEconomicType.tradeAgreement:
      case ZarSettlementEconomicType.adjustment:
      case ZarSettlementEconomicType.other:
      case ZarSettlementEconomicType.physicalTransformation:
      case ZarSettlementEconomicType.physicalTransformationReversal:
        return ZarCashFlowSection.operating;
      case ZarSettlementEconomicType.bankAccountRegister:
      case ZarSettlementEconomicType.checkPresent:
        return ZarCashFlowSection.operating;
      case ZarSettlementEconomicType.bankOpening:
        return ZarCashFlowSection.openingBalance;
      case ZarSettlementEconomicType.bankTransferInitiate:
      case ZarSettlementEconomicType.bankTransferConfirm:
      case ZarSettlementEconomicType.bankTransferReturn:
        return ZarCashFlowSection.eliminatedTransfer;
      case ZarSettlementEconomicType.posCapture:
      case ZarSettlementEconomicType.posSettlement:
      case ZarSettlementEconomicType.posCancel:
      case ZarSettlementEconomicType.checkReceive:
      case ZarSettlementEconomicType.checkIssue:
      case ZarSettlementEconomicType.checkCollect:
      case ZarSettlementEconomicType.checkPay:
      case ZarSettlementEconomicType.checkCancel:
      case ZarSettlementEconomicType.checkReturn:
        return ZarCashFlowSection.operating;
      case ZarSettlementEconomicType.fxArConversionAgreement:
        return ZarCashFlowSection.operating;
      case ZarSettlementEconomicType.fxArConversionReceipt:
      case ZarSettlementEconomicType.fxArConversionReceiptReversal:
        return ZarCashFlowSection.operating;
    }
  }

  /// Net TOMAN cash movement for an event (cashbox debit − credit).
  BigInt _eventCashDelta(String eventId) {
    var delta = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.eventId != eventId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      for (final line in j.lines) {
        final a = _account(line.accountId);
        if (a == null || !_isCashboxAccount(a)) continue;
        delta += line.debitToman - line.creditToman;
      }
    }
    return delta;
  }

  /// Gross TOMAN moved across cashboxes (for transfer elimination evidence).
  BigInt _eventCashGross(String eventId) {
    var gross = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.eventId != eventId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      for (final line in j.lines) {
        final a = _account(line.accountId);
        if (a == null || !_isCashboxAccount(a)) continue;
        gross += line.debitToman; // each TOMAN moved hits one cashbox debit
      }
    }
    return gross;
  }

  BigInt _totalCashToman({DateTime? asOf, DateTime? beforeExclusive}) {
    var total = BigInt.zero;
    for (final a in store.accounts.values) {
      if (!_isCashboxAccount(a)) continue;
      total += _signedBalance(
        a.accountId,
        asOf: asOf,
        beforeExclusive: beforeExclusive,
      );
    }
    return total;
  }

  ZarCashFlowReport cashFlow({required ZarReportPeriod period}) {
    final lines = <ZarCashFlowLine>[];
    var operating = BigInt.zero;
    var investing = BigInt.zero;
    var financing = BigInt.zero;
    var eliminated = BigInt.zero;
    var openingFromEvents = BigInt.zero;

    final seen = <String>{};
    for (final j in _postedJournals(period: period)) {
      if (!seen.add(j.eventId)) continue;
      final ev = store.events[j.eventId];
      if (ev == null) continue;
      final section = _classifyCashFlow(ev.economicType, eventId: j.eventId);
      if (section == null) continue;
      final delta = _eventCashDelta(j.eventId);
      final gross = _eventCashGross(j.eventId);
      if (section == ZarCashFlowSection.openingBalance) {
        // Period-window opening posts belong in opening cash, not financing.
        openingFromEvents += delta;
        lines.add(
          ZarCashFlowLine(
            eventId: j.eventId,
            economicType: ev.economicType,
            section: section,
            amountToman: delta,
            label: 'opening balance (excluded from net movement)',
          ),
        );
        continue;
      }
      if (section == ZarCashFlowSection.eliminatedTransfer) {
        if (gross == BigInt.zero) continue;
        lines.add(
          ZarCashFlowLine(
            eventId: j.eventId,
            economicType: ev.economicType,
            section: section,
            amountToman: BigInt.zero,
            label: 'transfer eliminated ($gross)',
          ),
        );
        eliminated += gross;
        continue;
      }
      if (delta == BigInt.zero) continue;
      lines.add(
        ZarCashFlowLine(
          eventId: j.eventId,
          economicType: ev.economicType,
          section: section,
          amountToman: delta,
          label: ev.economicType.name,
        ),
      );
      switch (section) {
        case ZarCashFlowSection.operating:
          operating += delta;
        case ZarCashFlowSection.investing:
          investing += delta;
        case ZarCashFlowSection.financing:
          financing += delta;
        case ZarCashFlowSection.eliminatedTransfer:
          eliminated += gross;
        case ZarCashFlowSection.openingBalance:
          break;
      }
    }

    // Opening cash = balance before period start. If the only opening seed is
    // dated exactly at fromInclusive, fold those event deltas into opening.
    var opening = _totalCashToman(beforeExclusive: period.fromInclusive);
    if (opening == BigInt.zero && openingFromEvents != BigInt.zero) {
      opening = openingFromEvents;
    }
    final closing = _totalCashToman(asOf: period.toInclusive);
    final net = operating + investing + financing;
    final identityHolds = opening + net == closing;
    final complete = _ledgerCompleteness == ZarReportCompleteness.complete &&
        identityHolds;

    return ZarCashFlowReport(
      operating: operating,
      investing: investing,
      financing: financing,
      netMovement: net,
      openingCash: opening,
      closingCash: closing,
      transferEliminated: eliminated,
      lines: lines,
      completeness: complete
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: !identityHolds
          ? 'opening + net ≠ closing — گزارش جریان نقد کامل اعلام نمی‌شود.'
          : 'طبق سیاست پذیرش P5: ودیعه مشتری در جریان عملیاتی طبقه‌بندی می‌شود؛ انتقال داخلی حذف می‌شود؛ افتتاحیه تأمین مالی نیست.',
    );
  }

  ZarInventoryValuationReport inventoryValuation({
    DateTime? asOf,
    Map<String, BigInt>? marketUnitPriceByAssetKey,
  }) {
    final rows = <ZarInventoryValuationRow>[];
    var incomplete = store.hasProvisionalEvents;
    final keys = <String>{};
    for (final layer in store.costLayers.values) {
      keys.add(layer.assetIdentityKey);
    }
    for (final m in store.movements.values) {
      keys.add(m.assetIdentity.key);
    }

    for (final key in keys) {
      ZarAssetIdentity? identity;
      for (final m in store.movements.values) {
        if (m.assetIdentity.key == key) {
          identity = m.assetIdentity;
          break;
        }
      }
      identity ??= ZarAssetIdentity.parse(key);
      if (identity.key == 'currency:TOMAN') continue;

      var owned = ZarExactDecimal.parse('0');
      var custody = ZarExactDecimal.parse('0');
      final cashboxes = <String>{};
      for (final m in store.movements.values) {
        if (m.assetIdentity.key != key) continue;
        cashboxes.add(m.cashboxId);
      }
      for (final box in cashboxes) {
        final o = store.cashboxQuantity(
          cashboxId: box,
          identity: identity,
          ownershipFilter: ZarOwnershipKind.owned,
          asOf: asOf,
          scope: scope,
        );
        final c = store.cashboxQuantity(
          cashboxId: box,
          identity: identity,
          ownershipFilter: ZarOwnershipKind.consignment,
          asOf: asOf,
          scope: scope,
        );
        owned = owned.add(ZarExactDecimal.parseSigned(o));
        custody = custody.add(ZarExactDecimal.parseSigned(c));
      }

      // Current carrying comes only from cost-layer reconciliation.
      // Historical carrying uses the inventory GL as-of only when that account
      // belongs to a single asset. Current WAC is never written into an as-of
      // report, and a shared account is left unavailable.
      final layer = store.costLayerForAsset(key);
      var carryingAvailable = true;
      var carrying = BigInt.zero;
      BigInt? wac;
      if (identity.assetType == ZarAssetType.coin &&
          store.historicalCoinCarryingOnGoldUnproven()) {
        carryingAvailable = false;
        incomplete = true;
      } else if (identity.assetType == ZarAssetType.silver &&
          store.historicalSilverCarryingOnGoldUnproven()) {
        // Identity carrying from layers stays disclosed for the historical C4
        // current witness; as-of isolation remains unproven. GL isolation is
        // unproven until 1410 mapping.
        incomplete = true;
        if (asOf != null) {
          carryingAvailable = false;
        } else {
          final reconciled = ZarCostLayerReconciliation.reconcile(
            store: store,
            asset: identity,
            scope: scope,
          );
          final disclose = reconciled.carryingCostToman != null &&
              reconciled.quantityMatched &&
              !reconciled.contaminated;
          if (disclose) {
            carrying = reconciled.carryingCostToman!;
            if (owned.unscaled != BigInt.zero) {
              wac = layer?.unitCostToman;
            }
          } else if (owned.unscaled != BigInt.zero ||
              custody.unscaled != BigInt.zero ||
              reconciled.contaminated) {
            carryingAvailable = false;
          }
        }
      } else if (asOf != null && layer != null && layer.effectiveAt.isAfter(asOf)) {
        carryingAvailable = false;
        incomplete = true;
      } else if (asOf != null && _sharesInventoryAccount(key, keys)) {
        carryingAvailable = false;
        incomplete = true;
      } else if (asOf != null) {
        final hist = _inventoryCarryingAsOf(key, asOf: asOf);
        if (hist == null) {
          carryingAvailable = false;
          incomplete = true;
        } else {
          carrying = hist;
        }
      } else {
        final reconciled = ZarCostLayerReconciliation.reconcile(
          store: store,
          asset: identity,
          scope: scope,
        );
        final disclose = reconciled.carryingCostToman != null &&
            reconciled.quantityMatched &&
            !reconciled.contaminated;
        if (disclose) {
          carrying = reconciled.carryingCostToman!;
          if (owned.unscaled != BigInt.zero) {
            wac = layer?.unitCostToman;
          }
        } else if (owned.unscaled != BigInt.zero ||
            custody.unscaled != BigInt.zero ||
            reconciled.contaminated) {
          carryingAvailable = false;
          incomplete = true;
        }
      }

      final mkt = marketUnitPriceByAssetKey?[key];
      BigInt? marketValue;
      BigInt? unrealized;
      if (mkt != null && owned.unscaled != BigInt.zero) {
        final qty = ZarExactDecimal.parse(owned.toString());
        final price = ZarExactDecimal.parse(mkt.toString());
        final mv = qty.multiply(price);
        marketValue = BigInt.parse(mv.floorToIntString());
        if (carryingAvailable) {
          unrealized = marketValue - carrying;
        }
      } else if (marketUnitPriceByAssetKey != null &&
          key != 'currency:TOMAN' &&
          !marketUnitPriceByAssetKey.containsKey(key) &&
          owned.unscaled != BigInt.zero) {
        incomplete = true;
      }

      if (owned.unscaled == BigInt.zero &&
          custody.unscaled == BigInt.zero &&
          carrying == BigInt.zero &&
          carryingAvailable) {
        continue;
      }

      rows.add(
        ZarInventoryValuationRow(
          asset: identity,
          ownedQuantity: owned.toString(),
          custodyQuantity: custody.toString(),
          carryingCostToman: carrying,
          carryingAvailable: carryingAvailable,
          weightedAverageUnitCost: wac,
          marketUnitPriceToman: mkt,
          marketValueToman: marketValue,
          unrealizedDifferenceToman: unrealized,
        ),
      );
    }

    if (_ledgerCompleteness != ZarReportCompleteness.complete) {
      incomplete = true;
    }

    return ZarInventoryValuationReport(
      rows: rows,
      completeness: incomplete
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete,
      note: incomplete
          ? 'نرخ بازار یا لایه بهای تاریخی ناقص — عدد صفر فرض نشده است.'
          : null,
    );
  }

  BigInt? cashOnHandToman({DateTime? asOf}) {
    final boxes = store.accounts.values.where(_isCashboxAccount);
    if (boxes.isEmpty) return null;
    var total = BigInt.zero;
    for (final account in boxes) {
      total += _signedBalance(account.accountId, asOf: asOf);
    }
    return total;
  }

  List<ZarGeneralLedgerAccount> _parentRollups(
    List<ZarGeneralLedgerAccount> posting,
  ) {
    final rollups = <ZarGeneralLedgerAccount>[];
    for (final parent in store.accounts.values) {
      if (parent.postingAllowed) continue;
      final children = posting.where(
        (row) => !row.isRollup && _isDescendant(row.accountId, parent.accountId),
      );
      if (children.isEmpty) continue;
      final total = children.fold(
        BigInt.zero,
        (sum, row) => sum + row.closingBalanceToman,
      );
      rollups.add(
        ZarGeneralLedgerAccount(
          accountId: parent.accountId,
          code: parent.code,
          name: parent.name,
          lines: const [],
          closingBalanceToman: total,
          isRollup: true,
        ),
      );
    }
    return rollups;
  }

  bool _isDescendant(String accountId, String parentId) {
    var current = store.accounts[accountId];
    final seen = <String>{};
    while (current != null && seen.add(current.accountId)) {
      final parent = current.parentAccountId;
      if (parent == null) return false;
      if (parent == parentId) return true;
      current = store.accounts[parent];
    }
    return false;
  }

  /// Actual inventory-account id used by posting. Prefix families are not
  /// a substitute. Historical silver journals on 1400 stay attributed to 1400.
  String? _inventoryAccountId(String assetKey) {
    if (assetKey == 'currency:TOMAN') return null;
    final identity = ZarAssetIdentity.parse(assetKey);
    if (identity.assetType == ZarAssetType.silver &&
        store.historicalSilverCarryingOnGoldUnproven()) {
      return store.findRole(ZarAccountSystemRole.inventoryGold)?.accountId;
    }
    final role = ZarInventoryAccounting.inventoryRoleForAsset(identity);
    return store.findRole(role)?.accountId;
  }

  bool _sharesInventoryAccount(String assetKey, Set<String> keys) {
    final accountId = _inventoryAccountId(assetKey);
    if (accountId == null) return true;
    var count = 0;
    for (final key in keys) {
      if (key == 'currency:TOMAN') continue;
      if (_inventoryAccountId(key) == accountId) count++;
    }
    return count > 1;
  }

  Set<String> _inventoryAssetKeys() => {
        for (final layer in store.costLayers.values) layer.assetIdentityKey,
        for (final movement in store.movements.values)
          if (movement.assetIdentity.key != 'currency:TOMAN')
            movement.assetIdentity.key,
      };

  bool _historicalCarryingComparable(
    String accountId,
    List<String> assetKeys,
    DateTime asOf,
  ) {
    for (final key in assetKeys) {
      final layer = store.costLayerForAsset(key);
      if (layer != null && layer.effectiveAt.isAfter(asOf)) return false;
      for (final movement in store.movements.values) {
        if (movement.workspaceId != store.workspaceId) continue;
        if (movement.assetIdentity.key != key) continue;
        if (!store.includesEvent(movement.eventId, scope)) continue;
        if (movement.effectiveAt.isAfter(asOf)) return false;
      }
    }
    for (final journal in _postedJournals()) {
      if (!journal.effectiveAt.isAfter(asOf)) continue;
      if (journal.lines.any((line) => line.accountId == accountId)) {
        return false;
      }
    }
    return true;
  }

  String _ownedQuantityAsOf(ZarAssetIdentity identity, DateTime? asOf) {
    final boxes = <String>{};
    for (final movement in store.movements.values) {
      if (movement.assetIdentity.key == identity.key &&
          movement.cashboxId.isNotEmpty) {
        boxes.add(movement.cashboxId);
      }
    }
    var owned = ZarExactDecimal.parse('0');
    for (final box in boxes) {
      owned = owned.add(
        ZarExactDecimal.parseSigned(
          store.cashboxQuantity(
            cashboxId: box,
            identity: identity,
            ownershipFilter: ZarOwnershipKind.owned,
            asOf: asOf,
            scope: scope,
          ),
        ),
      );
    }
    return owned.toString();
  }

  ZarControlReconciliationReport controlReconciliation({DateTime? asOf}) {
    final pairs = <ZarControlReconciliationPair>[
      ..._cashPairs(asOf: asOf),
      ..._obligationFamily(
        name: 'recognized_ar',
        kind: ZarObligationEconomicKind.recognizedReceivable,
        role: ZarAccountSystemRole.arControl,
        asOf: asOf,
      ),
      ..._obligationFamily(
        name: 'recognized_ap',
        kind: ZarObligationEconomicKind.recognizedPayable,
        role: ZarAccountSystemRole.apControl,
        asOf: asOf,
      ),
      ..._obligationFamily(
        name: 'customer_deposits',
        kind: ZarObligationEconomicKind.customerDeposit,
        role: ZarAccountSystemRole.customerDeposits,
        asOf: asOf,
      ),
      ..._obligationFamily(
        name: 'customer_advances',
        kind: ZarObligationEconomicKind.customerAdvance,
        role: ZarAccountSystemRole.customerAdvances,
        asOf: asOf,
      ),
      ..._obligationFamily(
        name: 'supplier_advances',
        kind: ZarObligationEconomicKind.supplierPrepayment,
        role: ZarAccountSystemRole.supplierAdvances,
        asOf: asOf,
      ),
      ..._inventoryControlPairs(asOf: asOf),
    ];
    final inventory = _inventoryReconciliationRows(asOf: asOf);
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final journal in _postedJournals(asOf: asOf)) {
      for (final line in journal.lines) {
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    final trialBalanced = debit == credit;
    final inventoryOk = inventory.every(
      (row) =>
          !row.contaminated &&
          row.quantityMatched &&
          (row.carryingAvailable ||
              ZarExactDecimal.parse(row.ownedQuantity).unscaled == BigInt.zero),
    );
    final pairsOk = pairs.every((pair) => pair.available && pair.matched);
    final subledgers = pairsOk && inventoryOk;
    final complete = subledgers &&
        trialBalanced &&
        _ledgerCompleteness == ZarReportCompleteness.complete;
    return ZarControlReconciliationReport(
      pairs: pairs,
      inventory: inventory,
      trialBalanceBalanced: trialBalanced,
      subledgersReconciled: subledgers,
      completeness: complete
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: trialBalanced && !subledgers
          ? 'تراز آزمایشی متوازن است ولی معین یا لایه بها با دفتر کل سازگار نیست.'
          : null,
    );
  }

  List<ZarControlReconciliationPair> _cashPairs({DateTime? asOf}) {
    final boxes = <String>{};
    for (final account in store.accounts.values) {
      final role = account.systemRole;
      if (role != null && role.startsWith(ZarAccountSystemRole.cashboxPrefix)) {
        boxes.add(role.substring(ZarAccountSystemRole.cashboxPrefix.length));
      }
    }
    for (final movement in store.movements.values) {
      if (movement.cashboxId.isNotEmpty) boxes.add(movement.cashboxId);
    }
    final perBox = <ZarControlReconciliationPair>[];
    var glTotal = BigInt.zero;
    var physicalTotal = BigInt.zero;
    var allAvailable = boxes.isNotEmpty;
    for (final box in boxes) {
      final account = store.findRole(ZarAccountSystemRole.cashbox(box));
      final gl = account == null
          ? null
          : _signedBalance(account.accountId, asOf: asOf);
      final qty = store.cashboxQuantity(
        cashboxId: box,
        identity: ZarAssetIdentity.currency('TOMAN'),
        ownershipFilter: ZarOwnershipKind.owned,
        asOf: asOf,
        scope: scope,
      );
      final physical = BigInt.tryParse(qty);
      final available = gl != null && physical != null;
      if (!available) allAvailable = false;
      if (gl != null) glTotal += gl;
      if (physical != null) physicalTotal += physical;
      final difference = available ? gl - physical : null;
      perBox.add(
        ZarControlReconciliationPair(
          name: 'cash:$box',
          generalLedgerToman: gl,
          subledgerToman: physical,
          matched: available && difference == BigInt.zero,
          available: available,
          differenceToman: difference,
          noteFa: account == null ? 'حساب این صندوق برای تطبیق موجود نیست.' : null,
        ),
      );
    }
    final boxesOk = perBox.every((pair) => pair.available && pair.matched);
    final totalsEqual = allAvailable && glTotal == physicalTotal;
    final matched = totalsEqual && boxesOk;
    return [
      ZarControlReconciliationPair(
        name: 'cash',
        generalLedgerToman: allAvailable ? glTotal : null,
        subledgerToman: allAvailable ? physicalTotal : null,
        matched: matched,
        available: allAvailable,
        differenceToman: allAvailable ? glTotal - physicalTotal : null,
        noteFa: !allAvailable
            ? 'حساب صندوق برای تطبیق موجود نیست.'
            : (!boxesOk && totalsEqual
                ? 'اختلاف صندوق‌ها در جمع کل یکدیگر را خنثی می‌کند.'
                : null),
      ),
      ...perBox,
    ];
  }

  List<ZarControlReconciliationPair> _obligationFamily({
    required String name,
    required ZarObligationEconomicKind kind,
    required String role,
    DateTime? asOf,
  }) {
    final control = _obligationPair(
      name: name,
      kind: kind,
      role: role,
      asOf: asOf,
    );
    return [
      control,
      ..._personObligationPairs(
        name: name,
        kind: kind,
        role: role,
        asOf: asOf,
      ),
    ];
  }

  List<ZarControlReconciliationPair> _personObligationPairs({
    required String name,
    required ZarObligationEconomicKind kind,
    required String role,
    DateTime? asOf,
  }) {
    final account = store.findRole(role);
    if (account == null) return const [];
    final byPerson = <String, BigInt>{};
    var unattributed = BigInt.zero;
    for (final journal in _postedJournals(asOf: asOf)) {
      for (final line in journal.lines) {
        if (line.accountId != account.accountId) continue;
        final signed = account.normalBalance == ZarNormalBalance.debit
            ? line.debitToman - line.creditToman
            : line.creditToman - line.debitToman;
        final person = line.personId?.trim();
        if (person == null || person.isEmpty) {
          unattributed += signed;
        } else {
          byPerson[person] = (byPerson[person] ?? BigInt.zero) + signed;
        }
      }
    }
    final obligationByPerson = <String, BigInt>{};
    final unsafe = <String>{};
    for (final obligation in store.obligations.values) {
      if (obligation.workspaceId != store.workspaceId) continue;
      if (obligation.economicKind != kind) continue;
      if (obligation.assetIdentity.key != 'currency:TOMAN') continue;
      if (!store.includesEvent(obligation.eventId, scope)) continue;
      if (asOf != null && obligation.openedAt.isAfter(asOf)) continue;
      final person = obligation.personId.trim();
      final scoped = _scopedObligationRemainingAsOf(obligation, asOf: asOf);
      if (scoped.isUnsafe) {
        unsafe.add(person);
        continue;
      }
      obligationByPerson[person] =
          (obligationByPerson[person] ?? BigInt.zero) +
          BigInt.parse(scoped.remainingQuantity);
    }
    final people = {...byPerson.keys, ...obligationByPerson.keys, ...unsafe};
    final pairs = <ZarControlReconciliationPair>[];
    if (unattributed != BigInt.zero) {
      pairs.add(
        ZarControlReconciliationPair(
          name: 'person:$name:unattributed',
          generalLedgerToman: unattributed,
          subledgerToman: null,
          matched: false,
          available: false,
          noteFa: 'بخشی از حساب کنترل به شخص منتسب نیست.',
        ),
      );
    }
    for (final person in people) {
      final gl = byPerson[person] ?? BigInt.zero;
      final sub = obligationByPerson[person];
      if (unsafe.contains(person)) {
        pairs.add(
          ZarControlReconciliationPair(
            name: 'person:$name:$person',
            generalLedgerToman: gl,
            subledgerToman: null,
            matched: false,
            available: false,
            noteFa: 'تاریخچه تعهد این شخص برای تطبیق کامل نیست.',
          ),
        );
        continue;
      }
      final remaining = sub ?? BigInt.zero;
      if (gl == BigInt.zero && remaining == BigInt.zero) continue;
      final difference = gl - remaining;
      pairs.add(
        ZarControlReconciliationPair(
          name: 'person:$name:$person',
          generalLedgerToman: gl,
          subledgerToman: remaining,
          matched: difference == BigInt.zero,
          available: true,
          differenceToman: difference,
        ),
      );
    }
    return pairs;
  }

  List<ZarControlReconciliationPair> _inventoryControlPairs({DateTime? asOf}) {
    final groups = <String, List<String>>{};
    final unmapped = <String>[];
    for (final key in _inventoryAssetKeys()) {
      final accountId = _inventoryAccountId(key);
      if (accountId == null) {
        unmapped.add(key);
      } else {
        groups.putIfAbsent(accountId, () => []).add(key);
      }
    }
    final pairs = <ZarControlReconciliationPair>[];
    if (unmapped.isNotEmpty) {
      pairs.add(
        const ZarControlReconciliationPair(
          name: 'inventory:unattributed',
          generalLedgerToman: null,
          subledgerToman: null,
          matched: false,
          available: false,
          noteFa: 'انتساب دارایی به حساب موجودی ممکن نیست.',
        ),
      );
    }
    for (final entry in groups.entries) {
      final accountId = entry.key;
      final assetKeys = entry.value;
      if (asOf != null &&
          !_historicalCarryingComparable(accountId, assetKeys, asOf)) {
        pairs.add(
          ZarControlReconciliationPair(
            name: 'inventory:$accountId',
            generalLedgerToman: _signedBalance(accountId, asOf: asOf),
            subledgerToman: null,
            matched: false,
            available: false,
            noteFa: 'مقایسه بهای تاریخی در این مقطع در دسترس نیست.',
          ),
        );
        continue;
      }
      var carrying = BigInt.zero;
      var available = true;
      String? note;
      for (final key in assetKeys) {
        final reconciled = ZarCostLayerReconciliation.reconcile(
          store: store,
          asset: ZarAssetIdentity.parse(key),
          scope: scope,
        );
        final owned = ZarExactDecimal.parse(reconciled.scopedQuantity).unscaled;
        final disclosed = reconciled.carryingCostToman != null &&
            reconciled.quantityMatched &&
            !reconciled.contaminated;
        if (!disclosed &&
            (owned != BigInt.zero ||
                reconciled.contaminated ||
                !reconciled.quantityMatched)) {
          available = false;
          note = 'بهای موجودی برای تطبیق با حساب کنترل در دسترس نیست.';
          break;
        }
        carrying += reconciled.carryingCostToman ?? BigInt.zero;
      }
      final gl = _signedBalance(accountId, asOf: asOf);
      final difference = available ? gl - carrying : null;
      pairs.add(
        ZarControlReconciliationPair(
          name: 'inventory:$accountId',
          generalLedgerToman: gl,
          subledgerToman: available ? carrying : null,
          matched: available && difference == BigInt.zero,
          available: available,
          differenceToman: difference,
          noteFa: note,
        ),
      );
    }
    for (final account in store.accounts.values) {
      final role = account.systemRole;
      if (role != ZarAccountSystemRole.inventoryGold &&
          role != ZarAccountSystemRole.inventoryFx &&
          role != ZarAccountSystemRole.inventoryCoin &&
          role != ZarAccountSystemRole.inventorySilver) {
        continue;
      }
      if (groups.containsKey(account.accountId)) continue;
      final gl = _signedBalance(account.accountId, asOf: asOf);
      if (gl == BigInt.zero) continue;
      pairs.add(
        ZarControlReconciliationPair(
          name: 'inventory:${account.accountId}',
          generalLedgerToman: gl,
          subledgerToman: null,
          matched: false,
          available: false,
          noteFa: 'حساب موجودی مانده دارد ولی شاهد حرکت یا لایه بها نیست.',
        ),
      );
    }
    return pairs;
  }

  ZarControlReconciliationPair _obligationPair({
    required String name,
    required ZarObligationEconomicKind kind,
    required String role,
    DateTime? asOf,
  }) {
    final account = store.findRole(role);
    var sub = BigInt.zero;
    var unsafe = false;
    for (final obligation in store.obligations.values) {
      if (obligation.workspaceId != store.workspaceId) continue;
      if (obligation.economicKind != kind) continue;
      if (obligation.assetIdentity.key != 'currency:TOMAN') continue;
      if (!store.includesEvent(obligation.eventId, scope)) continue;
      if (asOf != null && obligation.openedAt.isAfter(asOf)) continue;
      final scoped = _scopedObligationRemainingAsOf(obligation, asOf: asOf);
      if (scoped.isUnsafe) {
        unsafe = true;
        continue;
      }
      sub += BigInt.parse(scoped.remainingQuantity);
    }
    if (account == null) {
      return ZarControlReconciliationPair(
        name: name,
        generalLedgerToman: null,
        subledgerToman: unsafe ? null : sub,
        matched: false,
        available: false,
        noteFa: 'حساب کنترلی برای این طبقه موجود نیست.',
      );
    }
    final gl = _signedBalance(account.accountId, asOf: asOf);
    final difference = unsafe ? null : gl - sub;
    return ZarControlReconciliationPair(
      name: name,
      generalLedgerToman: gl,
      subledgerToman: unsafe ? null : sub,
      matched: !unsafe && difference == BigInt.zero,
      available: !unsafe,
      differenceToman: difference,
      noteFa: unsafe ? 'تاریخچه تعهد برای تطبیق کامل نیست.' : null,
    );
  }

  List<ZarInventoryReconciliationRow> _inventoryReconciliationRows({
    DateTime? asOf,
  }) {
    final rows = <ZarInventoryReconciliationRow>[];
    for (final key in _inventoryAssetKeys()) {
      final identity = ZarAssetIdentity.parse(key);
      final accountId = _inventoryAccountId(key);
      final historicalBlocked = asOf != null &&
          accountId != null &&
          !_historicalCarryingComparable(accountId, [key], asOf);
      if (historicalBlocked) {
        final owned = _ownedQuantityAsOf(identity, asOf);
        if (ZarExactDecimal.parse(owned).unscaled == BigInt.zero) continue;
        rows.add(
          ZarInventoryReconciliationRow(
            assetKey: key,
            ownedQuantity: owned,
            quantityMatched: false,
            carryingAvailable: false,
            contaminated: false,
          ),
        );
        continue;
      }
      final reconciled = ZarCostLayerReconciliation.reconcile(
        store: store,
        asset: identity,
        scope: scope,
      );
      if (ZarExactDecimal.parse(reconciled.scopedQuantity).unscaled ==
              BigInt.zero &&
          reconciled.quantityMatched &&
          !reconciled.contaminated) {
        continue;
      }
      rows.add(
        ZarInventoryReconciliationRow(
          assetKey: key,
          ownedQuantity: reconciled.scopedQuantity,
          quantityMatched: reconciled.quantityMatched,
          carryingAvailable: reconciled.carryingCostToman != null,
          contaminated: reconciled.contaminated,
        ),
      );
    }
    return rows;
  }

  /// Inventory carrying from the asset's own GL account as-of.
  /// Caller must already have rejected a shared account.
  BigInt? _inventoryCarryingAsOf(String assetKey, {DateTime? asOf}) {
    final accountId = _inventoryAccountId(assetKey);
    if (accountId == null) return null;
    return _signedBalance(accountId, asOf: asOf);
  }
}

extension on ZarExactDecimal {
  String floorToIntString() {
    final s = toString();
    final i = s.indexOf('.');
    return i < 0 ? s : s.substring(0, i);
  }
}
