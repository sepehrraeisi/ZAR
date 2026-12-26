import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_financial_permission_gate.dart';

class ZarE2hConsumerSnapshot {
  const ZarE2hConsumerSnapshot({
    required this.homeFa,
    required this.cashboxFa,
    required this.personFa,
    required this.reportsFa,
    required this.structured,
    required this.sensitiveHidden,
  });

  final String homeFa;
  final String cashboxFa;
  final String personFa;
  final String reportsFa;
  final Map<String, Object?> structured;
  final bool sensitiveHidden;
}

/// Canonical E2-H consumer projections from one reporting engine + ledger.
class ZarE2hBankPosCheckQueries {
  const ZarE2hBankPosCheckQueries();

  ZarE2hConsumerSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    String? personId,
    String? bankAccountId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    ZarE2hReconEvidence? statement,
  }) {
    final access = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo.workspaceId,
    );
    if (!access.allowed) {
      return const ZarE2hConsumerSnapshot(
        homeFa: 'ناموجود',
        cashboxFa: 'ناموجود',
        personFa: 'ناموجود',
        reportsFa: 'ناموجود',
        structured: {},
        sensitiveHidden: true,
      );
    }
    if (!accountingRepo.isReady) {
      return const ZarE2hConsumerSnapshot(
        homeFa: 'ناموجود',
        cashboxFa: 'ناموجود',
        personFa: 'ناموجود',
        reportsFa: 'ناموجود',
        structured: {},
        sensitiveHidden: true,
      );
    }
    final store = accountingRepo.memoryStore;
    final engine = ZarReportingEngine(store, scope: scope);
    final hide = !permissions.canViewSensitiveFinancial;
    String money(BigInt? v) {
      if (hide) return 'مخفی';
      if (v == null) return 'نامشخص';
      return v.toString();
    }

    final cash = engine.cashOnHandToman(asOf: asOf);
    BigInt? bankBal(String id) {
      final acct = store.findRole(ZarAccountSystemRole.bank(id));
      if (acct == null) return null;
      return _signed(store, acct.accountId, scope: scope, asOf: asOf);
    }

    final banks = store.e2hCatalog.banks.keys.toList()..sort();
    final selectedBank = (bankAccountId ?? '').trim();
    final confirmedBank = selectedBank.isEmpty
        ? banks.fold<BigInt>(BigInt.zero, (s, id) => s + (bankBal(id) ?? BigInt.zero))
        : bankBal(selectedBank);
    final transit = _signed(
      store,
      store.findRole(ZarAccountSystemRole.fundsInTransit)?.accountId,
      scope: scope,
      asOf: asOf,
    );
    final pos = _signed(
      store,
      store.findRole(ZarAccountSystemRole.posClearing)?.accountId,
      scope: scope,
      asOf: asOf,
    );
    final nr = _signed(
      store,
      store.findRole(ZarAccountSystemRole.notesReceivable)?.accountId,
      scope: scope,
      asOf: asOf,
    );
    final np = _signed(
      store,
      store.findRole(ZarAccountSystemRole.notesPayable)?.accountId,
      scope: scope,
      asOf: asOf,
    );
    final fee = _signed(
      store,
      store.findRole(ZarAccountSystemRole.merchantFeeExpense)?.accountId,
      scope: scope,
      asOf: asOf,
    );
    final ar = personId == null
        ? store.obligations.values
              .where((o) => o.isRecognizedReceivable)
              .fold<BigInt>(
                BigInt.zero,
                (s, o) => s + BigInt.parse(o.remainingQuantity),
              )
        : store.personReceivableToman(personId);
    final ap = personId == null
        ? store.obligations.values
              .where((o) => o.isRecognizedPayable)
              .fold<BigInt>(
                BigInt.zero,
                (s, o) => s + BigInt.parse(o.remainingQuantity),
              )
        : store.personPayableToman(personId);
    final recvExposure = personId == null
        ? store.e2hCatalog.outstandingNotesReceivable(asOf: asOf)
        : store.e2hCatalog.personCheckExposure(
            personId,
            direction: 'receivable',
            asOf: asOf,
          );
    final payExposure = personId == null
        ? store.e2hCatalog.outstandingNotesPayable(asOf: asOf)
        : store.e2hCatalog.personCheckExposure(
            personId,
            direction: 'payable',
            asOf: asOf,
          );

    final recon = _recon(
      store: store,
      engine: engine,
      bankAccountId: selectedBank.isEmpty ? (banks.isEmpty ? '' : banks.first) : selectedBank,
      statement: statement,
      asOf: asOf,
      hide: hide,
    );

    final structured = <String, Object?>{
      'scope': scope.name,
      'cashToman': hide ? null : cash?.toString(),
      'confirmedBankToman': hide ? null : confirmedBank?.toString(),
      'transitToman': hide ? null : transit?.toString(),
      'posClearingToman': hide ? null : pos?.toString(),
      'notesReceivableToman': hide ? null : nr?.toString(),
      'notesPayableToman': hide ? null : np?.toString(),
      'recognizedArToman': hide ? null : ar.toString(),
      'recognizedApToman': hide ? null : ap.toString(),
      'receivedCheckExposureToman': hide ? null : recvExposure.toString(),
      'issuedCheckExposureToman': hide ? null : payExposure.toString(),
      'merchantFeeToman': hide ? null : fee?.toString(),
      'selectedCashboxId': cashboxId,
      'selectedBankAccountId': selectedBank.isEmpty ? null : selectedBank,
      'workspaceBankIsNotSelectedBank': selectedBank.isEmpty,
      'recon': recon,
    };

    final home =
        'نقد فیزیکی ${money(cash)} · بانک تأییدشده ${money(confirmedBank)} · در راه ${money(transit)} · کارتخوان تسویه‌نشده ${money(pos)} · چک دریافتی باز ${money(nr)} · چک پرداختی باز ${money(np)}';
    final cashbox =
        'صندوق ${cashboxId ?? '—'} نقد ${money(cashboxId == null ? cash : _cashbox(store, cashboxId, scope, asOf))} · بانک/درراه/کارتخوان از مانده صندوق جدا است';
    final person =
        'طلب شناسایی‌شده ${money(ar)} · بدهی شناسایی‌شده ${money(ap)} · تعهد چک دریافتی ${money(recvExposure)} · تعهد چک پرداختی ${money(payExposure)}';
    final reports =
        '$home · کارمزد ${money(fee)} · تطبیق ${recon['status']} · اختلاف ${hide ? 'مخفی' : recon['differenceToman'] ?? 'نامشخص'}';
    return ZarE2hConsumerSnapshot(
      homeFa: home,
      cashboxFa: cashbox,
      personFa: person,
      reportsFa: reports,
      structured: structured,
      sensitiveHidden: hide,
    );
  }

  Map<String, Object?> _recon({
    required ZarAccountingLedgerStore store,
    required ZarReportingEngine engine,
    required String bankAccountId,
    required ZarE2hReconEvidence? statement,
    required DateTime? asOf,
    required bool hide,
  }) {
    if (bankAccountId.isEmpty) {
      return {
        'status': 'incomplete',
        'differenceToman': null,
        'noteFa': 'هویت بانک برای تطبیق مشخص نیست.',
      };
    }
    final acct = store.findRole(ZarAccountSystemRole.bank(bankAccountId));
    final book = acct == null
        ? null
        : _signed(store, acct.accountId, scope: engine.scope, asOf: asOf);
    if (statement == null || statement.statementToman == null) {
      return {
        'status': 'incomplete',
        'bookToman': hide ? null : book?.toString(),
        'statementToman': null,
        'differenceToman': null,
        'itemMismatch': false,
        'noteFa': 'شاهد صورتحساب موجود نیست؛ صفر فرض نشد.',
      };
    }
    if (asOf != null && statement.asOf != null && statement.asOf!.isAfter(asOf)) {
      return {
        'status': 'incomplete',
        'bookToman': hide ? null : book?.toString(),
        'statementToman': null,
        'differenceToman': null,
        'noteFa': 'شاهد پس از مقطع تاریخی در این نما اعمال نشد.',
      };
    }
    final bookItems = <BigInt>[];
    if (acct != null) {
      for (final j in store.journals.values) {
        if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
        if (!store.includesEvent(j.eventId, engine.scope)) continue;
        for (final line in j.lines) {
          if (line.accountId != acct.accountId) continue;
          if (line.debitToman > BigInt.zero) bookItems.add(line.debitToman);
          if (line.creditToman > BigInt.zero) bookItems.add(line.creditToman);
        }
      }
    }
    bookItems.sort();
    final stmtItems = [...statement.items]..sort();
    final itemMismatch = stmtItems.isNotEmpty &&
        (bookItems.length != stmtItems.length ||
            !_sameItems(bookItems, stmtItems));
    final diff = book == null ? null : book - statement.statementToman!;
    final status = book == null
        ? 'incomplete'
        : (diff == BigInt.zero && !itemMismatch ? 'matched' : 'discrepancy');
    return {
      'status': status,
      'bookToman': hide ? null : book?.toString(),
      'statementToman': hide ? null : statement.statementToman.toString(),
      'differenceToman': hide ? null : diff?.abs().toString(),
      'itemMismatch': itemMismatch,
      'noteFa': itemMismatch
          ? 'عدم تطبیق ردیفی حتی اگر جمع برابر باشد.'
          : (diff == BigInt.zero ? null : 'اختلاف تطبیق ثبت مالی خودکار نیست.'),
    };
  }

  bool _sameItems(List<BigInt> a, List<BigInt> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  BigInt? _signed(
    ZarAccountingLedgerStore store,
    String? accountId, {
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    if (accountId == null) return null;
    final account = store.accounts[accountId];
    if (account == null) return null;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in store.journals.values) {
      if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      for (final line in j.lines) {
        if (line.accountId != accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return account.normalBalance.name == 'debit'
        ? debit - credit
        : credit - debit;
  }

  BigInt? _cashbox(
    ZarAccountingLedgerStore store,
    String cashboxId,
    ZarAccountingEffectScope scope,
    DateTime? asOf,
  ) {
    final qty = store.cashboxQuantity(
      cashboxId: cashboxId,
      identity: ZarAssetIdentity.currency('TOMAN'),
      ownershipFilter: ZarOwnershipKind.owned,
      asOf: asOf,
      scope: scope,
    );
    return BigInt.tryParse(qty);
  }
}

class ZarE2hProductionConsumers {
  static ZarE2hConsumerSnapshot home({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
  }) => const ZarE2hBankPosCheckQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    cashboxId: cashboxId,
  );

  static ZarE2hConsumerSnapshot cashbox({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String cashboxId,
  }) => const ZarE2hBankPosCheckQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    cashboxId: cashboxId,
  );

  static ZarE2hConsumerSnapshot person({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String personId,
  }) => const ZarE2hBankPosCheckQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    personId: personId,
  );

  static ZarE2hConsumerSnapshot reports({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    DateTime? asOf,
    String? bankAccountId,
    ZarE2hReconEvidence? statement,
  }) => const ZarE2hBankPosCheckQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    scope: scope,
    asOf: asOf,
    bankAccountId: bankAccountId,
    statement: statement,
  );
}
