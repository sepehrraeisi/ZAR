import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_e2h_bank_instruments.dart';
import 'zar_physical_movement.dart';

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
    for (final event in causalEvents(events)) {
      if (asOf != null && event.effectiveAt.isAfter(asOf)) continue;
      _apply(store, event.eventId, event.economicType, event.payload, event.effectiveAt);
    }
  }

  /// Snapshot lists are not causal authority. Replay by effective time, then
  /// original encounter order so receipt/capture precedes collection/settlement.
  static List<
    ({
      String eventId,
      String economicType,
      Map<String, Object?> payload,
      DateTime effectiveAt,
    })
  >
  causalEvents(
    List<
      ({
        String eventId,
        String economicType,
        Map<String, Object?> payload,
        DateTime effectiveAt,
      })
    >
    events,
  ) {
    final indexed = events.asMap().entries.toList();
    indexed.sort((a, b) {
      final byTime = a.value.effectiveAt.compareTo(b.value.effectiveAt);
      if (byTime != 0) return byTime;
      final byRank = lifecycleRank(a.value.economicType).compareTo(
        lifecycleRank(b.value.economicType),
      );
      if (byRank != 0) return byRank;
      return a.key.compareTo(b.key);
    });
    return [for (final entry in indexed) entry.value];
  }

  /// Equal-time events keep a deterministic causal lifecycle order.
  /// Origin precedes presentation; presentation precedes closure/return.
  static int lifecycleRank(String economicType) {
    switch (economicType) {
      case 'bankAccountRegister':
      case 'bankOpening':
        return 5;
      case 'bankTransferInitiate':
      case 'posCapture':
      case 'checkReceive':
      case 'checkIssue':
        return 10;
      case 'checkPresent':
        return 20;
      case 'bankTransferConfirm':
      case 'posSettlement':
      case 'posCancel':
      case 'checkCollect':
      case 'checkPay':
      case 'checkCancel':
        return 30;
      case 'bankTransferReturn':
      case 'checkReturn':
        return 40;
      default:
        return 50;
    }
  }

  static DateTime _latestPresentation(DateTime? prior, DateTime next) =>
      prior == null || next.isAfter(prior) ? next : prior;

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
          final closed =
              prior.lifecycle == 'collected' ||
              prior.lifecycle == 'paid' ||
              prior.lifecycle == 'cancelled' ||
              prior.lifecycle == 'returned';
          cat.checks[id] = prior.copyWith(
            lifecycle: closed ? prior.lifecycle : 'presented',
            presented: true,
            presentedAt: _latestPresentation(prior.presentedAt, effectiveAt),
          );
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

    for (final event in causalEvents(events)) {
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
    final ordered = causalEvents(events);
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

    void freeze(String message) => throw FormatException(message);

    bool exactLegs(
      dynamic journal,
      List<
        ({
          String accountId,
          BigInt debit,
          BigInt credit,
          String? personId,
        })
      >
      expected,
    ) {
      final lines = [for (final line in journal.lines) line];
      if (lines.length != expected.length) return false;
      final used = <int>{};
      for (final want in expected) {
        var found = false;
        for (var i = 0; i < lines.length; i++) {
          if (used.contains(i)) continue;
          final line = lines[i];
          if ('${line.accountId}' != want.accountId) continue;
          if (line.debitToman != want.debit || line.creditToman != want.credit) {
            continue;
          }
          if (want.personId != null && '${line.personId ?? ''}' != want.personId) {
            continue;
          }
          used.add(i);
          found = true;
          break;
        }
        if (!found) return false;
      }
      return used.length == expected.length;
    }

    bool hasExactJournal(
      List<dynamic> journals,
      List<
        ({
          String accountId,
          BigInt debit,
          BigInt credit,
          String? personId,
        })
      >
      expected,
    ) => journals.any((journal) => exactLegs(journal, expected));

    void assertRestoreObligation({
      required ZarE2hCheckRecord check,
      required String eventId,
      required Map<String, Object?> payload,
    }) {
      final obligation = store.obligations[check.obligationId];
      if (obligation == null || obligation.personId != check.personId) {
        freeze('تعهد اصلی چک موجود نیست یا هویت شخص هم‌خوان نیست؛ فریز شد.');
      }
      final payloadObl = '${payload['obligationId'] ?? ''}'.trim();
      if (payloadObl.isNotEmpty && payloadObl != check.obligationId) {
        freeze('تعهد رویداد با هویت اصلی چک هم‌خوان نیست؛ فریز شد.');
      }
      if ('${payload['originalEventId'] ?? ''}'.trim() != check.originEventId) {
        freeze('پیوند رویداد اصلی چک ناقص است؛ فریز شد.');
      }
      final originFulfillments = [
        for (final row in store.obligationFulfilments)
          if (row.eventId == check.originEventId) row,
      ];
      if (originFulfillments.length != 1 ||
          originFulfillments.single.obligationId != check.obligationId ||
          originFulfillments.single.quantity != check.amountToman.toString()) {
        freeze('ایفای تعهد اصلی چک ناقص یا متناقض است؛ فریز شد.');
      }
      final closingFulfillments = [
        for (final row in store.obligationFulfilments)
          if (row.eventId == eventId && row.obligationId != check.obligationId)
            row,
      ];
      if (closingFulfillments.isNotEmpty) {
        freeze('ایفای تعهد برگشت/لغو به تعهد نامرتبط است؛ فریز شد.');
      }
    }

    List<ZarPhysicalAssetMovement> movementsOf(String eventId) => [
      for (final movement in store.movements.values)
        if (movement.eventId == eventId) movement,
    ];

    bool exactCashMoves(
      String eventId,
      List<({String cashboxId, String quantityDelta})> expected,
    ) {
      final rows = movementsOf(eventId);
      if (rows.length != expected.length) return false;
      final used = <int>{};
      for (final want in expected) {
        var found = false;
        for (var i = 0; i < rows.length; i++) {
          if (used.contains(i)) continue;
          if (rows[i].cashboxId != want.cashboxId) continue;
          if (rows[i].quantityDelta != want.quantityDelta) continue;
          used.add(i);
          found = true;
          break;
        }
        if (!found) return false;
      }
      return used.length == expected.length;
    }

    final seen = <String>{};
    for (final event in ordered) {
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

    for (final event in ordered) {
      final p = event.payload;
      final js = journalsByEvent[event.eventId] ?? const [];
      switch (event.economicType) {
        case 'checkCollect':
          final id = '${p['checkId'] ?? ''}';
          if (!seen.add('collect:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final check = store.e2hCatalog.checks[id];
          if (check == null || check.clearanceEventId != event.eventId) {
            freeze('شاهد وصول چک ناقص یا متناقض است؛ فریز شد.');
          }
          final amount = check!.amountToman;
          final bankId = 'acct-bank-${check.bankAccountId}';
          if (js.isEmpty ||
              lineAmt(js.first, bankId, debit: true) != amount ||
              lineAmt(js.first, 'acct-1510', debit: false) != amount ||
              personOn(js.first, 'acct-1510') != check.personId) {
            freeze('وصول چک با ژورنال و هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
        case 'checkPay':
          final id = '${p['checkId'] ?? ''}';
          if (!seen.add('pay:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final check = store.e2hCatalog.checks[id];
          if (check == null || check.clearanceEventId != event.eventId) {
            freeze('شاهد پرداخت چک ناقص یا متناقض است؛ فریز شد.');
          }
          final amount = check!.amountToman;
          final bankId = 'acct-bank-${check.bankAccountId}';
          if (js.isEmpty ||
              lineAmt(js.first, 'acct-2400', debit: true) != amount ||
              lineAmt(js.first, bankId, debit: false) != amount ||
              personOn(js.first, 'acct-2400') != check.personId) {
            freeze('پرداخت چک با ژورنال و هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
        case 'checkReturn':
          final id = '${p['checkId'] ?? ''}';
          if (!seen.add('return:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final check = store.e2hCatalog.checks[id];
          if (check == null || check.closingEventId != event.eventId) {
            freeze('شاهد برگشت چک ناقص یا متناقض است؛ فریز شد.');
          }
          if (js.isEmpty) {
            freeze('شاهد ژورنال برگشت چک ناقص است؛ فریز شد.');
          }
          final amount = check!.amountToman;
          final restoreLegs = check.direction == 'receivable'
              ? [
                  (
                    accountId: 'acct-1500',
                    debit: amount,
                    credit: BigInt.zero,
                    personId: check.personId,
                  ),
                  (
                    accountId: 'acct-1510',
                    debit: BigInt.zero,
                    credit: amount,
                    personId: check.personId,
                  ),
                ]
              : [
                  (
                    accountId: 'acct-2400',
                    debit: amount,
                    credit: BigInt.zero,
                    personId: check.personId,
                  ),
                  (
                    accountId: 'acct-2100',
                    debit: BigInt.zero,
                    credit: amount,
                    personId: check.personId,
                  ),
                ];
          final cleared = check.clearanceEventId != null;
          final expectedCount = cleared ? 2 : 1;
          if (js.length != expectedCount || !hasExactJournal(js, restoreLegs)) {
            freeze('برگشت چک با ژورنال و تعهد اصلی هم‌خوان نیست؛ فریز شد.');
          }
          if (cleared) {
            final bankId = 'acct-bank-${check.bankAccountId}';
            final reversalLegs = check.direction == 'receivable'
                ? [
                    (
                      accountId: 'acct-1510',
                      debit: amount,
                      credit: BigInt.zero,
                      personId: check.personId,
                    ),
                    (
                      accountId: bankId,
                      debit: BigInt.zero,
                      credit: amount,
                      personId: null,
                    ),
                  ]
                : [
                    (
                      accountId: bankId,
                      debit: amount,
                      credit: BigInt.zero,
                      personId: null,
                    ),
                    (
                      accountId: 'acct-2400',
                      debit: BigInt.zero,
                      credit: amount,
                      personId: check.personId,
                    ),
                  ];
            if (!hasExactJournal(js, reversalLegs)) {
              freeze('برگشت بانکی چک با ژورنال وصول/پرداخت هم‌خوان نیست؛ فریز شد.');
            }
          }
          if (!exactCashMoves(event.eventId, const [])) {
            freeze('حرکت نقد برگشت چک با هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
          assertRestoreObligation(
            check: check,
            eventId: event.eventId,
            payload: p,
          );
        case 'checkCancel':
          final id = '${p['checkId'] ?? ''}';
          if (!seen.add('cancel:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final check = store.e2hCatalog.checks[id];
          if (check == null || check.closingEventId != event.eventId) {
            freeze('شاهد لغو چک ناقص یا متناقض است؛ فریز شد.');
          }
          final amount = check!.amountToman;
          final restoreLegs = check.direction == 'receivable'
              ? [
                  (
                    accountId: 'acct-1500',
                    debit: amount,
                    credit: BigInt.zero,
                    personId: check.personId,
                  ),
                  (
                    accountId: 'acct-1510',
                    debit: BigInt.zero,
                    credit: amount,
                    personId: check.personId,
                  ),
                ]
              : [
                  (
                    accountId: 'acct-2400',
                    debit: amount,
                    credit: BigInt.zero,
                    personId: check.personId,
                  ),
                  (
                    accountId: 'acct-2100',
                    debit: BigInt.zero,
                    credit: amount,
                    personId: check.personId,
                  ),
                ];
          if (js.length != 1 || !exactLegs(js.first, restoreLegs)) {
            freeze('لغو چک با ژورنال و تعهد اصلی هم‌خوان نیست؛ فریز شد.');
          }
          if (!exactCashMoves(event.eventId, const [])) {
            freeze('حرکت نقد لغو چک با هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
          assertRestoreObligation(
            check: check,
            eventId: event.eventId,
            payload: p,
          );
        case 'posSettlement':
          final id = '${p['captureId'] ?? ''}';
          if (!seen.add('pos-set:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final cap = store.e2hCatalog.captures[id];
          if (cap == null || cap.settlementEventId != event.eventId) {
            freeze('شاهد تسویه کارتخوان ناقص یا متناقض است؛ فریز شد.');
          }
          final bankId = 'acct-bank-${cap!.bankAccountId}';
          if (js.isEmpty ||
              (cap.netToman > BigInt.zero &&
                  lineAmt(js.first, bankId, debit: true) != cap.netToman) ||
              (cap.feeToman > BigInt.zero &&
                  lineAmt(js.first, 'acct-6110', debit: true) != cap.feeToman) ||
              lineAmt(js.first, 'acct-1260', debit: false) != cap.grossToman) {
            freeze('تسویه کارتخوان با ژورنال و هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
        case 'posCancel':
          final id = '${p['captureId'] ?? ''}';
          if (!seen.add('pos-x:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final cap = store.e2hCatalog.captures[id];
          if (cap == null) {
            freeze('شاهد لغو کارتخوان ناقص است؛ فریز شد.');
          }
          if (js.isEmpty ||
              lineAmt(js.first, 'acct-1500', debit: true) != cap!.grossToman ||
              lineAmt(js.first, 'acct-1260', debit: false) != cap.grossToman ||
              personOn(js.first, 'acct-1500') != cap.personId) {
            freeze('لغو کارتخوان با ژورنال و هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
        case 'bankTransferConfirm':
          final id = '${p['transferId'] ?? ''}';
          if (!seen.add('xfer-c:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final xfer = store.e2hCatalog.transfers[id];
          if (xfer == null || xfer.settlementEventId != event.eventId) {
            freeze('شاهد تأیید انتقال ناقص یا متناقض است؛ فریز شد.');
          }
          final amount = xfer!.amountToman;
          final destId = xfer.destinationKind == 'bank'
              ? 'acct-bank-${xfer.destinationId}'
              : 'acct-cashbox-${xfer.destinationId}';
          if (js.isEmpty ||
              lineAmt(js.first, destId, debit: true) != amount ||
              lineAmt(js.first, 'acct-1250', debit: false) != amount) {
            freeze('تأیید انتقال با ژورنال و هویت ابزار هم‌خوان نیست؛ فریز شد.');
          }
        case 'bankTransferReturn':
          final id = '${p['transferId'] ?? ''}';
          if (!seen.add('xfer-r:$id')) {
            freeze('اثر مالی تکراری ابزار یافت شد؛ فریز شد.');
          }
          final xfer = store.e2hCatalog.transfers[id];
          if (xfer == null || xfer.reversalEventId != event.eventId) {
            freeze('شاهد برگشت انتقال ناقص یا متناقض است؛ فریز شد.');
          }
          if ('${p['originalEventId'] ?? ''}' != xfer!.initiationEventId) {
            freeze('پیوند رویداد اصلی انتقال در برگشت ناقص است؛ فریز شد.');
          }
          final amount = xfer.amountToman;
          final sourceId = xfer.sourceKind == 'bank'
              ? 'acct-bank-${xfer.sourceId}'
              : 'acct-cashbox-${xfer.sourceId}';
          final destId = xfer.destinationKind == 'bank'
              ? 'acct-bank-${xfer.destinationId}'
              : 'acct-cashbox-${xfer.destinationId}';
          final confirmed = xfer.settlementEventId != null;
          if (!confirmed) {
            final pendingLegs = [
              (
                accountId: sourceId,
                debit: amount,
                credit: BigInt.zero,
                personId: null,
              ),
              (
                accountId: 'acct-1250',
                debit: BigInt.zero,
                credit: amount,
                personId: null,
              ),
            ];
            if (js.length != 1 || !exactLegs(js.first, pendingLegs)) {
              freeze('برگشت انتقال با ژورنال و هویت ابزار هم‌خوان نیست؛ فریز شد.');
            }
            final expectedMoves = xfer.sourceKind == 'cashbox'
                ? [
                    (
                      cashboxId: xfer.sourceId,
                      quantityDelta: amount.toString(),
                    ),
                  ]
                : <({String cashboxId, String quantityDelta})>[];
            if (!exactCashMoves(event.eventId, expectedMoves)) {
              freeze('حرکت نقد برگشت انتقال با هویت ابزار هم‌خوان نیست؛ فریز شد.');
            }
          } else {
            final destLegs = [
              (
                accountId: 'acct-1250',
                debit: amount,
                credit: BigInt.zero,
                personId: null,
              ),
              (
                accountId: destId,
                debit: BigInt.zero,
                credit: amount,
                personId: null,
              ),
            ];
            final sourceLegs = [
              (
                accountId: sourceId,
                debit: amount,
                credit: BigInt.zero,
                personId: null,
              ),
              (
                accountId: 'acct-1250',
                debit: BigInt.zero,
                credit: amount,
                personId: null,
              ),
            ];
            if (js.length != 2 ||
                !hasExactJournal(js, destLegs) ||
                !hasExactJournal(js, sourceLegs)) {
              freeze('برگشت پس از تأیید انتقال با ژورنال هم‌خوان نیست؛ فریز شد.');
            }
            final expectedMoves = <({String cashboxId, String quantityDelta})>[
              if (xfer.destinationKind == 'cashbox')
                (
                  cashboxId: xfer.destinationId,
                  quantityDelta: '-${amount.toString()}',
                ),
              if (xfer.sourceKind == 'cashbox')
                (
                  cashboxId: xfer.sourceId,
                  quantityDelta: amount.toString(),
                ),
            ];
            if (!exactCashMoves(event.eventId, expectedMoves)) {
              freeze('حرکت نقد برگشت انتقال با هویت ابزار هم‌خوان نیست؛ فریز شد.');
            }
          }
      }
    }

    for (final event in ordered) {
      if (event.economicType != 'checkPresent') continue;
      final id = '${event.payload['checkId'] ?? ''}';
      for (final later in ordered) {
        if ('${later.payload['checkId'] ?? ''}' != id) continue;
        if (later.economicType != 'checkCollect' &&
            later.economicType != 'checkPay' &&
            later.economicType != 'checkCancel' &&
            later.economicType != 'checkReturn') {
          continue;
        }
        if (later.effectiveAt.isBefore(event.effectiveAt)) {
          freeze('ترتیب چرخه چک با ارائه هم‌خوان نیست؛ فریز شد.');
        }
      }
    }

    for (final check in store.e2hCatalog.checks.values) {
      if (check.lifecycle == 'collected' || check.lifecycle == 'paid') {
        if (check.clearanceEventId == null ||
            !(journalsByEvent[check.clearanceEventId!] ?? const []).isNotEmpty) {
          freeze('شاهد مالی وصول/پرداخت چک موجود نیست؛ فریز شد.');
        }
      }
    }
    for (final cap in store.e2hCatalog.captures.values) {
      if (cap.lifecycle == 'settled') {
        if (cap.settlementEventId == null ||
            !(journalsByEvent[cap.settlementEventId!] ?? const []).isNotEmpty) {
          freeze('شاهد مالی تسویه کارتخوان موجود نیست؛ فریز شد.');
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
