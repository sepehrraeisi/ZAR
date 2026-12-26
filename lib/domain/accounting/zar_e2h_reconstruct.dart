import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_e2h_bank_instruments.dart';

/// Rebuilds the E2-H lifecycle projection from durable events.
/// Financial truth remains journals / obligations / movements.
abstract final class ZarE2hReconstruct {
  static void into(
    ZarAccountingLedgerStore store, {
    required List<({String eventId, String economicType, Map<String, Object?> payload, DateTime effectiveAt})>
    events,
    DateTime? asOf,
  }) {
    store.e2hCatalog.clear();
    for (final event in events) {
      if (asOf != null && event.effectiveAt.isAfter(asOf)) continue;
      _apply(store, event.eventId, event.economicType, event.payload, event.effectiveAt);
    }
  }


  static void _apply(
    ZarAccountingLedgerStore store,
    String eventId,
    String economicType,
    Map<String, Object?> payload,
    DateTime effectiveAt,
  ) {
    final cat = store.e2hCatalog;
    switch (economicType) {
      case 'bankAccountRegister':
        final id = '${payload['bankAccountId'] ?? ''}'.trim();
        if (id.isEmpty) return;
        cat.banks[id] = ZarE2hBankAccountRecord(
          workspaceId: store.workspaceId,
          bankAccountId: id,
          displayName: '${payload['displayName'] ?? id}',
        );
      case 'bankTransferInitiate':
        final id = '${payload['transferId'] ?? ''}'.trim();
        cat.transfers[id] = ZarE2hTransferRecord(
          workspaceId: store.workspaceId,
          transferId: id,
          sourceKind: '${payload['sourceKind'] ?? ''}',
          sourceId: '${payload['sourceId'] ?? ''}',
          destinationKind: '${payload['destinationKind'] ?? ''}',
          destinationId: '${payload['destinationId'] ?? ''}',
          amountToman: BigInt.parse('${payload['amountToman'] ?? '0'}'),
          businessState: 'pending_settlement',
          initiationEventId: eventId,
          evidenceRef: payload['evidenceRef'] as String?,
          effectiveAt: effectiveAt,
        );
      case 'bankTransferConfirm':
        final id = '${payload['transferId'] ?? ''}'.trim();
        final prior = cat.transfers[id];
        if (prior != null) {
          cat.transfers[id] = prior.copyWith(
            businessState: 'confirmed_settlement',
            settlementEventId: eventId,
            evidenceRef: '${payload['evidenceRef'] ?? ''}',
            settledAt: effectiveAt,
          );
        }
      case 'bankTransferReturn':
        final id = '${payload['transferId'] ?? ''}'.trim();
        final prior = cat.transfers[id];
        if (prior != null) {
          cat.transfers[id] = prior.copyWith(
            businessState: 'reversed',
            reversalEventId: eventId,
            evidenceRef: '${payload['evidenceRef'] ?? ''}',
            reversedAt: effectiveAt,
          );
        }
      case 'posCapture':
        final id = '${payload['captureId'] ?? ''}'.trim();
        final gross = BigInt.parse(
          '${payload['grossToman'] ?? payload['amountToman'] ?? '0'}',
        );
        final fee = BigInt.parse('${payload['feeToman'] ?? '0'}');
        final net = payload['netToman'] == null
            ? gross - fee
            : BigInt.parse('${payload['netToman']}');
        cat.captures[id] = ZarE2hPosCaptureRecord(
          workspaceId: store.workspaceId,
          captureId: id,
          personId: '${payload['personId'] ?? ''}',
          obligationId: '${payload['obligationId'] ?? ''}',
          bankAccountId: '${payload['bankAccountId'] ?? ''}',
          grossToman: gross,
          feeToman: fee,
          netToman: net,
          lifecycle: 'accepted',
          captureEventId: eventId,
          capturedAt: effectiveAt,
        );
      case 'posSettlement':
        final id = '${payload['captureId'] ?? ''}'.trim();
        final prior = cat.captures[id];
        if (prior != null) {
          cat.captures[id] = prior.copyWith(
            lifecycle: 'settled',
            settlementEventId: eventId,
            closedAt: effectiveAt,
          );
        }
      case 'posCancel':
        final id = '${payload['captureId'] ?? ''}'.trim();
        final prior = cat.captures[id];
        if (prior != null) {
          cat.captures[id] = prior.copyWith(
            lifecycle: 'cancelled',
            closedAt: effectiveAt,
          );
        }
      case 'checkReceive':
      case 'checkIssue':
        final id = '${payload['checkId'] ?? ''}'.trim();
        final physical = ZarE2hInstrumentCatalog.physicalIdentity(
          issuer: '${payload['issuerId'] ?? ''}',
          bank: '${payload['drawerBank'] ?? ''}',
          series: '${payload['series'] ?? ''}',
          number: '${payload['number'] ?? ''}',
        );
        cat.checks[id] = ZarE2hCheckRecord(
          workspaceId: store.workspaceId,
          checkId: id,
          physicalIdentity: physical,
          direction: economicType == 'checkReceive' ? 'receivable' : 'payable',
          personId: '${payload['personId'] ?? ''}',
          obligationId: '${payload['obligationId'] ?? ''}',
          bankAccountId: '${payload['bankAccountId'] ?? ''}',
          amountToman: BigInt.parse('${payload['amountToman'] ?? '0'}'),
          lifecycle: economicType == 'checkReceive' ? 'received' : 'issued',
          originEventId: eventId,
          dueDate: payload['dueDate'] as String?,
          originAt: effectiveAt,
        );
        cat.physicalChecks[physical] = id;
      case 'checkPresent':
        final id = '${payload['checkId'] ?? ''}'.trim();
        final prior = cat.checks[id];
        if (prior != null) {
          cat.checks[id] = prior.copyWith(lifecycle: 'presented', presented: true);
        }
      case 'checkCollect':
        final id = '${payload['checkId'] ?? ''}'.trim();
        final prior = cat.checks[id];
        if (prior != null) {
          cat.checks[id] = prior.copyWith(
            lifecycle: 'collected',
            clearanceEventId: eventId,
            closingEventId: eventId,
            closedAt: effectiveAt,
          );
        }
      case 'checkPay':
        final id = '${payload['checkId'] ?? ''}'.trim();
        final prior = cat.checks[id];
        if (prior != null) {
          cat.checks[id] = prior.copyWith(
            lifecycle: 'paid',
            clearanceEventId: eventId,
            closingEventId: eventId,
            closedAt: effectiveAt,
          );
        }
      case 'checkCancel':
        final id = '${payload['checkId'] ?? ''}'.trim();
        final prior = cat.checks[id];
        if (prior != null) {
          cat.checks[id] = prior.copyWith(
            lifecycle: 'cancelled',
            closingEventId: eventId,
            closedAt: effectiveAt,
          );
          cat.physicalChecks.remove(prior.physicalIdentity);
        }
      case 'checkReturn':
        final id = '${payload['checkId'] ?? ''}'.trim();
        final prior = cat.checks[id];
        if (prior != null) {
          cat.checks[id] = prior.copyWith(
            lifecycle: 'returned',
            closingEventId: eventId,
            closedAt: effectiveAt,
          );
          cat.physicalChecks.remove(prior.physicalIdentity);
        }
    }
  }

  static void assertCarryingMatchesGl(
    ZarAccountingLedgerStore store, {
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    BigInt gl(String? role) {
      if (role == null) return BigInt.zero;
      final account = store.findRole(role);
      if (account == null) return BigInt.zero;
      var debit = BigInt.zero;
      var credit = BigInt.zero;
      for (final j in store.journals.values) {
        if (j.status != ZarJournalStatus.posted) continue;
        if (!store.includesEvent(j.eventId, scope)) continue;
        for (final line in j.lines) {
          if (line.accountId != account.accountId) continue;
          debit += line.debitToman;
          credit += line.creditToman;
        }
      }
      return account.normalBalance.name == 'debit'
          ? debit - credit
          : credit - debit;
    }

    if (!store.accounts.values.any(
      (a) => a.systemRole == ZarAccountSystemRole.bankControl,
    )) {
      return;
    }
    final transit = gl(ZarAccountSystemRole.fundsInTransit);
    final pos = gl(ZarAccountSystemRole.posClearing);
    final nr = gl(ZarAccountSystemRole.notesReceivable);
    final np = gl(ZarAccountSystemRole.notesPayable);
    if (transit != store.e2hCatalog.outstandingTransit() ||
        pos != store.e2hCatalog.outstandingPos() ||
        nr != store.e2hCatalog.outstandingNotesReceivable() ||
        np != store.e2hCatalog.outstandingNotesPayable()) {
      throw const FormatException(
        'شاهد ابزار بانک/POS/چک با مانده دفتر سازگار نیست؛ فریز شد.',
      );
    }
  }

  /// Per-bank replay from durable events. Aggregate bank totals are not enough.
  static void assertBankBalancesMatchReplay(
    ZarAccountingLedgerStore store, {
    required List<
      ({
        String eventId,
        String economicType,
        Map<String, Object?> payload,
        DateTime effectiveAt,
      })
    >
    events,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    if (!store.accounts.values.any(
      (a) => a.systemRole == ZarAccountSystemRole.bankControl,
    )) {
      return;
    }
    final expected = <String, BigInt>{};
    final captures = <String, Map<String, Object?>>{};
    final checks = <String, Map<String, Object?>>{};
    final transfers = <String, Map<String, Object?>>{};
    BigInt n(Object? raw) => BigInt.parse('${raw ?? '0'}');
    void add(String bankId, BigInt delta) {
      expected[bankId] = (expected[bankId] ?? BigInt.zero) + delta;
    }

    for (final event in events) {
      final p = event.payload;
      switch (event.economicType) {
        case 'bankAccountRegister':
          expected.putIfAbsent('${p['bankAccountId'] ?? ''}', () => BigInt.zero);
        case 'bankOpening':
          add('${p['bankAccountId'] ?? ''}', n(p['amountToman']));
        case 'bankTransferInitiate':
          final id = '${p['transferId'] ?? ''}';
          transfers[id] = Map<String, Object?>.from(p);
          if ('${p['sourceKind']}' == 'bank') {
            add('${p['sourceId'] ?? ''}', -n(p['amountToman']));
          }
        case 'bankTransferConfirm':
          final prior = transfers['${p['transferId'] ?? ''}'];
          if (prior != null && '${prior['destinationKind']}' == 'bank') {
            add('${prior['destinationId'] ?? ''}', n(prior['amountToman']));
          }
        case 'bankTransferReturn':
          final prior = transfers['${p['transferId'] ?? ''}'];
          if (prior == null) break;
          final amount = n(prior['amountToman']);
          final confirmed = prior['_confirmed'] == true;
          if (confirmed) {
            if ('${prior['destinationKind']}' == 'bank') {
              add('${prior['destinationId'] ?? ''}', -amount);
            }
            if ('${prior['sourceKind']}' == 'bank') {
              add('${prior['sourceId'] ?? ''}', amount);
            }
          } else if ('${prior['sourceKind']}' == 'bank') {
            add('${prior['sourceId'] ?? ''}', amount);
          }
        case 'posCapture':
          captures['${p['captureId'] ?? ''}'] = Map<String, Object?>.from(p);
        case 'posSettlement':
          final cap = captures['${p['captureId'] ?? ''}'];
          if (cap != null) {
            final gross = n(cap['grossToman'] ?? cap['amountToman']);
            final fee = n(cap['feeToman'] ?? '0');
            final net = cap['netToman'] == null ? gross - fee : n(cap['netToman']);
            add('${cap['bankAccountId'] ?? ''}', net);
          }
        case 'checkReceive':
        case 'checkIssue':
          checks['${p['checkId'] ?? ''}'] = Map<String, Object?>.from(p)
            ..['direction'] = event.economicType == 'checkReceive'
                ? 'receivable'
                : 'payable';
        case 'checkCollect':
          final chk = checks['${p['checkId'] ?? ''}'];
          if (chk != null) add('${chk['bankAccountId'] ?? ''}', n(chk['amountToman']));
        case 'checkPay':
          final chk = checks['${p['checkId'] ?? ''}'];
          if (chk != null) {
            add('${chk['bankAccountId'] ?? ''}', -n(chk['amountToman']));
          }
        case 'checkReturn':
          final chk = checks['${p['checkId'] ?? ''}'];
          if (chk != null && chk['_cleared'] == true) {
            final amount = n(chk['amountToman']);
            if (chk['direction'] == 'receivable') {
              add('${chk['bankAccountId'] ?? ''}', -amount);
            } else {
              add('${chk['bankAccountId'] ?? ''}', amount);
            }
          }
      }
      if (event.economicType == 'bankTransferConfirm') {
        final prior = transfers['${p['transferId'] ?? ''}'];
        if (prior != null) prior['_confirmed'] = true;
      }
      if (event.economicType == 'checkCollect' ||
          event.economicType == 'checkPay') {
        final chk = checks['${p['checkId'] ?? ''}'];
        if (chk != null) chk['_cleared'] = true;
      }
    }

    for (final entry in expected.entries) {
      if (entry.key.isEmpty) continue;
      final account = store.findRole(ZarAccountSystemRole.bank(entry.key));
      if (account == null) {
        throw const FormatException(
          'هویت حساب بانکی با دفتر سازگار نیست؛ فریز شد.',
        );
      }
      var debit = BigInt.zero;
      var credit = BigInt.zero;
      for (final j in store.journals.values) {
        if (j.status != ZarJournalStatus.posted) continue;
        if (!store.includesEvent(j.eventId, scope)) continue;
        for (final line in j.lines) {
          if (line.accountId != account.accountId) continue;
          debit += line.debitToman;
          credit += line.creditToman;
        }
      }
      if (debit - credit != entry.value) {
        throw const FormatException(
          'مانده هر بانک با بازپخش رویداد سازگار نیست؛ فریز شد.',
        );
      }
    }
  }

  static void assertInstrumentLineage(
    ZarAccountingLedgerStore store, {
    required List<
      ({
        String eventId,
        String economicType,
        Map<String, Object?> payload,
        DateTime effectiveAt,
      })
    >
    events,
  }) {
    if (!store.accounts.values.any(
      (a) => a.systemRole == ZarAccountSystemRole.bankControl,
    )) {
      return;
    }
    final journalsByEvent = <String, List<dynamic>>{};
    for (final j in store.journals.values) {
      journalsByEvent.putIfAbsent(j.eventId, () => []).add(j);
    }
    BigInt lineAmt(dynamic journal, String accountId, {required bool debit}) {
      var total = BigInt.zero;
      for (final line in journal.lines) {
        if (line.accountId != accountId) continue;
        total += debit ? line.debitToman as BigInt : line.creditToman as BigInt;
      }
      return total;
    }

    String? personOn(dynamic journal, String accountId) {
      for (final line in journal.lines) {
        if (line.accountId == accountId) return line.personId as String?;
      }
      return null;
    }

    final seen = <String>{};
    for (final event in events) {
      final p = event.payload;
      final js = journalsByEvent[event.eventId] ?? const [];
      switch (event.economicType) {
        case 'checkReceive':
        case 'checkIssue':
          final id = '${p['checkId'] ?? ''}';
          if (!seen.add('open:$id')) {
            throw const FormatException(
              'اثر مالی تکراری ابزار یافت شد؛ فریز شد.',
            );
          }
          final amount = BigInt.parse('${p['amountToman'] ?? '0'}');
          final notesId = event.economicType == 'checkReceive'
              ? 'acct-1510'
              : 'acct-2400';
          final controlId = event.economicType == 'checkReceive'
              ? 'acct-1500'
              : 'acct-2100';
          if (js.isEmpty) {
            throw const FormatException(
              'شاهد ژورنال ابزار ناقص است؛ فریز شد.',
            );
          }
          final j = js.first;
          final notesDebit = event.economicType == 'checkReceive';
          if (lineAmt(j, notesId, debit: notesDebit) != amount ||
              lineAmt(j, controlId, debit: !notesDebit) != amount ||
              personOn(j, notesId) != '${p['personId'] ?? ''}') {
            throw const FormatException(
              'تخصیص ابزار با ژورنال اصلی هم‌خوان نیست؛ فریز شد.',
            );
          }
        case 'posCapture':
          final id = '${p['captureId'] ?? ''}';
          if (!seen.add('pos:$id')) {
            throw const FormatException(
              'اثر مالی تکراری ابزار یافت شد؛ فریز شد.',
            );
          }
          final gross = BigInt.parse(
            '${p['grossToman'] ?? p['amountToman'] ?? '0'}',
          );
          if (js.isEmpty) {
            throw const FormatException(
              'شاهد ژورنال ابزار ناقص است؛ فریز شد.',
            );
          }
          final j = js.first;
          if (lineAmt(j, 'acct-1260', debit: true) != gross ||
              lineAmt(j, 'acct-1500', debit: false) != gross ||
              personOn(j, 'acct-1500') != '${p['personId'] ?? ''}') {
            throw const FormatException(
              'تخصیص کارتخوان با ژورنال اصلی هم‌خوان نیست؛ فریز شد.',
            );
          }
        case 'bankTransferInitiate':
          final id = '${p['transferId'] ?? ''}';
          if (!seen.add('xfer:$id')) {
            throw const FormatException(
              'اثر مالی تکراری ابزار یافت شد؛ فریز شد.',
            );
          }
          final amount = BigInt.parse('${p['amountToman'] ?? '0'}');
          if (js.isEmpty ||
              lineAmt(js.first, 'acct-1250', debit: true) != amount) {
            throw const FormatException(
              'تخصیص انتقال با ژورنال اصلی هم‌خوان نیست؛ فریز شد.',
            );
          }
      }
    }
    for (final bank in store.e2hCatalog.banks.values) {
      ZarE2hCoaLookup.child(store, bank.bankAccountId);
    }
  }
}

class ZarE2hCoaLookup {
  static void child(ZarAccountingLedgerStore store, String bankAccountId) {
    final account = store.accounts['acct-bank-$bankAccountId'];
    if (account == null ||
        account.systemRole != 'bank:$bankAccountId' ||
        account.parentAccountId != 'acct-1200' ||
        !account.postingAllowed ||
        account.controlAccount) {
      throw const FormatException(
        'هویت حساب بانکی با دفتر سازگار نیست؛ فریز شد.',
      );
    }
  }
}
