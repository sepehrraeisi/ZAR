import '../../zar_domain_models.dart';
import '../zar_account.dart';
import '../zar_accounting_ledger_store.dart';
import '../zar_accounting_types.dart';
import '../zar_asset_identity.dart';
import '../zar_journal.dart';
import 'zar_report_models.dart';
import 'zar_report_period.dart';

/// Canonical financial report builders over [ZarAccountingLedgerStore].
///
/// Definitive packs use only posted journals whose events pass
/// [ZarAccountingLedgerStore.isDefinitiveEvent]. Incomplete sync never claims
/// completeness.
class ZarReportingEngine {
  ZarReportingEngine(this.store);

  final ZarAccountingLedgerStore store;

  ZarReportCompleteness get _ledgerCompleteness => store.hasProvisionalEvents
      ? ZarReportCompleteness.incomplete
      : ZarReportCompleteness.complete;

  Iterable<ZarJournalEntry> _postedJournals({
    DateTime? asOf,
    ZarReportPeriod? period,
    DateTime? beforeExclusive,
  }) sync* {
    for (final j in store.journals.values) {
      if (j.workspaceId != store.workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.isDefinitiveEvent(j.eventId)) continue;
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
    var revenue = BigInt.zero;
    var returns = BigInt.zero;
    var cogs = BigInt.zero;
    var opex = BigInt.zero;
    var other = BigInt.zero;

    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      final bal = _signedBalance(a.accountId, asOf: asOf, period: period);
      switch (a.accountType) {
        case ZarAccountType.revenue:
          revenue += bal;
        case ZarAccountType.cogs:
          cogs += bal;
        case ZarAccountType.expense:
          opex += bal;
        case ZarAccountType.otherGainLoss:
          other += bal;
        default:
          break;
      }
    }

    final netSales = revenue - returns;
    final gross = netSales - cogs;
    final net = gross - opex + other;
    final cogsSales = _cogsCompletenessPerSale(period: period, asOf: asOf);
    final missing = cogsSales.any((s) => s.status == ZarCogsSaleStatus.missing);
    final complete = !missing &&
        _ledgerCompleteness == ZarReportCompleteness.complete &&
        (!store.hasProvisionalEvents);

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
      grossMarginPercent: margin,
      operatingExpenses: opex,
      otherIncomeExpense: other,
      netProfit: net,
      cogsSales: cogsSales,
      completeness: complete
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: missing
          ? 'بهای تمام‌شده برای حداقل یک فروش شناسایی‌شده ناقص است.'
          : store.hasProvisionalEvents
              ? 'آثار موقت همگام‌نشده از گزارش قطعی جدا شده‌اند.'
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
      // Missing: revenue with inventory credit (cost relief) but no COGS debit.
      var invCredit = BigInt.zero;
      for (final j in _postedJournals(asOf: asOf, period: period)) {
        if (j.eventId != e.key) continue;
        for (final line in j.lines) {
          final acct = _account(line.accountId);
          if (acct == null) continue;
          if (acct.accountType == ZarAccountType.asset &&
              (acct.systemRole == ZarAccountSystemRole.inventoryGold ||
                  acct.systemRole == ZarAccountSystemRole.inventoryFx ||
                  acct.code.startsWith('14') ||
                  acct.code == '1300')) {
            invCredit += line.creditToman;
          }
        }
      }
      final ZarCogsSaleStatus resolved;
      if (e.value.cogs > BigInt.zero) {
        resolved = ZarCogsSaleStatus.matched;
      } else if (invCredit > BigInt.zero) {
        resolved = ZarCogsSaleStatus.missing;
      } else {
        resolved = ZarCogsSaleStatus.validZero;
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

    // Period P&L into equity when no closing entries exist for RE.
    final pl = profitAndLoss(asOf: asOf);
    final re = store.findRole(ZarAccountSystemRole.retainedEarnings);
    final reBal =
        re == null ? BigInt.zero : _signedBalance(re.accountId, asOf: asOf);
    final includeOpenPl = reBal == BigInt.zero && pl.netProfit != BigInt.zero;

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
    for (final o in store.obligations.values) {
      if (o.workspaceId != store.workspaceId) continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      final rem = o.remainingQuantity;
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

    // Custody physical qty (owned filter inverse).
    final custodyKeys = <String>{};
    for (final m in store.movements.values) {
      if (m.ownership == ZarOwnershipKind.consignment) {
        custodyKeys.add(m.assetIdentity.key);
      }
    }
    for (final key in custodyKeys) {
      // Aggregate remaining custody via movements — informational off-sheet.
      var qty = ZarExactDecimal.parse('0');
      for (final m in store.movements.values) {
        if (m.assetIdentity.key != key) continue;
        if (m.ownership != ZarOwnershipKind.consignment) continue;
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
    return ZarBalanceSheetReport(
      assets: assets,
      liabilities: liabilities,
      equity: equity,
      totalAssets: totalA,
      totalLiabilities: totalL,
      totalEquity: totalE,
      difference: diff,
      offSheet: offSheet,
      completeness: pl.completeness,
      note: diff == BigInt.zero ? null : 'اختلاف ترازنامه — بررسی بستن دوره لازم است.',
    );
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
    for (final o in store.obligations.values) {
      if (o.workspaceId != store.workspaceId) continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      final rem = o.remainingQuantity;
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
    return ZarSubsidiaryLedgerReport(
      lines: lines,
      arControlToman: arBal,
      apControlToman: apBal,
      subsidiaryArToman: subAr,
      subsidiaryApToman: subAp,
      reconciled: reconciled,
      completeness: reconciled
          ? _ledgerCompleteness
          : ZarReportCompleteness.incomplete,
    );
  }

  ZarCashFlowSection _classifyCashFlow(ZarSettlementEconomicType t) {
    switch (t) {
      case ZarSettlementEconomicType.transfer:
        return ZarCashFlowSection.eliminatedTransfer;
      case ZarSettlementEconomicType.contribution:
      case ZarSettlementEconomicType.withdrawal:
      case ZarSettlementEconomicType.opening:
        return ZarCashFlowSection.financing;
      case ZarSettlementEconomicType.openingInventory:
        return ZarCashFlowSection.investing;
      case ZarSettlementEconomicType.collection:
      case ZarSettlementEconomicType.deposit:
      case ZarSettlementEconomicType.depositRefund:
      case ZarSettlementEconomicType.expense:
      case ZarSettlementEconomicType.payablePayment:
      case ZarSettlementEconomicType.supplierPrepayment:
      case ZarSettlementEconomicType.customerAdvance:
      case ZarSettlementEconomicType.delivery:
        return ZarCashFlowSection.operating;
      default:
        return ZarCashFlowSection.operating;
    }
  }

  /// Net TOMAN cash movement for an event (cashbox debit − credit).
  BigInt _eventCashDelta(String eventId) {
    var delta = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.eventId != eventId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.isDefinitiveEvent(j.eventId)) continue;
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
      if (!store.isDefinitiveEvent(j.eventId)) continue;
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

    final seen = <String>{};
    for (final j in _postedJournals(period: period)) {
      if (!seen.add(j.eventId)) continue;
      final ev = store.events[j.eventId];
      if (ev == null) continue;
      // Opening seed often sits at period start — still classify if in window.
      final section = _classifyCashFlow(ev.economicType);
      final delta = _eventCashDelta(j.eventId);
      final gross = _eventCashGross(j.eventId);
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
      }
    }

    final opening = _totalCashToman(beforeExclusive: period.fromInclusive);
    final closing = _totalCashToman(asOf: period.toInclusive);
    final net = operating + investing + financing;

    return ZarCashFlowReport(
      operating: operating,
      investing: investing,
      financing: financing,
      netMovement: net,
      openingCash: opening,
      closingCash: closing,
      transferEliminated: eliminated,
      lines: lines,
      completeness: _ledgerCompleteness,
      note:
          'طبق سیاست پذیرش P5: ودیعه مشتری در جریان عملیاتی طبقه‌بندی می‌شود؛ انتقال داخلی حذف می‌شود.',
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
        );
        final c = store.cashboxQuantity(
          cashboxId: box,
          identity: identity,
          ownershipFilter: ZarOwnershipKind.consignment,
          asOf: asOf,
        );
        owned = owned.add(ZarExactDecimal.parseSigned(o));
        custody = custody.add(ZarExactDecimal.parseSigned(c));
      }

      final layer = store.costLayerForAsset(key);
      final carrying = layer?.carryingCostToman ?? BigInt.zero;
      if (asOf != null && layer != null && layer.effectiveAt.isAfter(asOf)) {
        incomplete = true;
      }
      BigInt? wac;
      if (layer != null && owned.unscaled != BigInt.zero) {
        wac = layer.unitCostToman;
      }

      final mkt = marketUnitPriceByAssetKey?[key];
      BigInt? marketValue;
      BigInt? unrealized;
      if (mkt != null && owned.unscaled != BigInt.zero) {
        final qty = ZarExactDecimal.parse(owned.toString());
        final price = ZarExactDecimal.parse(mkt.toString());
        final mv = qty.multiply(price);
        marketValue = BigInt.parse(mv.floorToIntString());
        unrealized = marketValue - carrying;
      } else if (marketUnitPriceByAssetKey != null &&
          !marketUnitPriceByAssetKey.containsKey(key) &&
          owned.unscaled != BigInt.zero) {
        incomplete = true;
      }

      if (owned.unscaled == BigInt.zero &&
          custody.unscaled == BigInt.zero &&
          carrying == BigInt.zero) {
        continue;
      }

      rows.add(
        ZarInventoryValuationRow(
          asset: identity,
          ownedQuantity: owned.toString(),
          custodyQuantity: custody.toString(),
          carryingCostToman: carrying,
          weightedAverageUnitCost: wac,
          marketUnitPriceToman: mkt,
          marketValueToman: marketValue,
          unrealizedDifferenceToman: unrealized,
        ),
      );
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
}

extension on ZarExactDecimal {
  String floorToIntString() {
    final s = toString();
    final i = s.indexOf('.');
    return i < 0 ? s : s.substring(0, i);
  }
}
