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
    if (!ZarAccountingFeatureFlags.bankPosCheckFinancialPostingEnabled ||
        !ZarE2hCoa.isBankReady(accountingRepo.memoryStore)) {
      return const ZarE2hConsumerSnapshot(
        homeFa: 'ناموجود',
        cashboxFa: 'ناموجود',
        personFa: 'ناموجود',
        reportsFa: 'ناموجود',
        structured: {'available': false},
        sensitiveHidden: true,
      );
    }
    final store = accountingRepo.memoryStore;
    final engine = ZarReportingEngine(store, scope: scope);
    final confirmedEngine = ZarReportingEngine(
      store,
      scope: ZarAccountingEffectScope.confirmed,
    );
    final hide = !permissions.canViewSensitiveFinancial;
    String money(BigInt? v) {
      if (hide) return 'مخفی';
      if (v == null) return 'نامشخص';
      return v.toString();
    }

    final cash = engine.cashOnHandToman(asOf: asOf);
    BigInt? bankBal(String id, ZarAccountingEffectScope useScope) {
      final acct = store.findRole(ZarAccountSystemRole.bank(id));
      if (acct == null) return null;
      return store.accountBalanceToman(
        acct.accountId,
        asOf: asOf,
        scope: useScope,
      );
    }

    final banks = store.e2hCatalog.banks.keys.toList()..sort();
    final selectedBank = (bankAccountId ?? '').trim();
    BigInt sumBanks(ZarAccountingEffectScope useScope) => selectedBank.isEmpty
        ? banks.fold<BigInt>(
            BigInt.zero,
            (s, id) => s + (bankBal(id, useScope) ?? BigInt.zero),
          )
        : (bankBal(selectedBank, useScope) ?? BigInt.zero);
    final confirmedBank = sumBanks(ZarAccountingEffectScope.confirmed);
    final operationalBank = sumBanks(ZarAccountingEffectScope.operational);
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
    final ar = _recognized(
      store,
      kind: ZarObligationEconomicKind.recognizedReceivable,
      personId: personId,
      scope: scope,
      asOf: asOf,
    );
    final ap = _recognized(
      store,
      kind: ZarObligationEconomicKind.recognizedPayable,
      personId: personId,
      scope: scope,
      asOf: asOf,
    );
    final recvExposure = personId == null
        ? store.e2hCatalog.outstandingNotesReceivableScoped(
            includesEvent: (id) => store.includesEvent(id, scope),
            asOf: asOf,
          )
        : store.e2hCatalog.personCheckExposureScoped(
            personId,
            direction: 'receivable',
            includesEvent: (id) => store.includesEvent(id, scope),
            asOf: asOf,
          );
    final payExposure = personId == null
        ? store.e2hCatalog.outstandingNotesPayableScoped(
            includesEvent: (id) => store.includesEvent(id, scope),
            asOf: asOf,
          )
        : store.e2hCatalog.personCheckExposureScoped(
            personId,
            direction: 'payable',
            includesEvent: (id) => store.includesEvent(id, scope),
            asOf: asOf,
          );

    final recon = _recon(
      store: store,
      engine: confirmedEngine,
      bankAccountId: selectedBank.isEmpty
          ? (banks.isEmpty ? '' : banks.first)
          : selectedBank,
      statement: statement,
      asOf: asOf,
      hide: hide,
    );

    final structured = <String, Object?>{
      'scope': scope.name,
      'available': true,
      'cashToman': hide ? null : cash?.toString(),
      'confirmedBankToman': hide ? null : confirmedBank.toString(),
      'operationalBankToman': hide ? null : operationalBank.toString(),
      'transitToman': hide ? null : transit?.toString(),
      'posClearingToman': hide ? null : pos?.toString(),
      'notesReceivableToman': hide ? null : nr?.toString(),
      'notesPayableToman': hide ? null : np?.toString(),
      'recognizedArToman': hide ? null : ar?.toString(),
      'recognizedApToman': hide ? null : ap?.toString(),
      'receivedCheckExposureToman': hide ? null : recvExposure.toString(),
      'issuedCheckExposureToman': hide ? null : payExposure.toString(),
      'merchantFeeToman': hide ? null : fee?.toString(),
      'selectedCashboxId': cashboxId,
      'selectedBankAccountId': selectedBank.isEmpty ? null : selectedBank,
      'workspaceBankIsNotSelectedBank': selectedBank.isEmpty,
      'recon': recon,
    };

    final home =
        'نقد فیزیکی ${money(cash)} · بانک تأییدشده ${money(confirmedBank)} · بانک عملیاتی ${money(operationalBank)} · در راه ${money(transit)} · کارتخوان تسویه‌نشده ${money(pos)} · چک دریافتی باز ${money(nr)} · چک پرداختی باز ${money(np)}';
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

  BigInt? _recognized(
    ZarAccountingLedgerStore store, {
    required ZarObligationEconomicKind kind,
    required String? personId,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    var total = BigInt.zero;
    for (final o in store.obligations.values) {
      if (o.workspaceId != store.workspaceId) continue;
      if (o.economicKind != kind) continue;
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (personId != null && o.personId != personId) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (scoped.isUnsafe) return null;
      total += scoped.remainingUnscaled;
    }
    return total;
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
    final bookCutoff = statement?.asOf ?? asOf;
    final book = acct == null
        ? null
        : store.accountBalanceToman(
            acct.accountId,
            asOf: bookCutoff,
            scope: ZarAccountingEffectScope.confirmed,
          );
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
    if (statement.bankAccountId.trim() != bankAccountId) {
      return {
        'status': 'discrepancy',
        'bookToman': hide ? null : book?.toString(),
        'statementToman': hide ? null : statement.statementToman.toString(),
        'differenceToman': null,
        'itemMismatch': true,
        'noteFa': 'شاهد صورتحساب متعلق به بانک دیگری است.',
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
    if (asOf != null &&
        statement.asOf != null &&
        asOf.toUtc() != statement.asOf!.toUtc()) {
      return {
        'status': 'discrepancy',
        'bookToman': hide ? null : book?.toString(),
        'statementToman': hide ? null : statement.statementToman.toString(),
        'differenceToman': null,
        'itemMismatch': true,
        'noteFa': 'مقطع گزارش و صورتحساب ناسازگار است؛ تطبیق موفق اعلام نشد.',
      };
    }
    if (statement.asOf == null || statement.signedItems.isEmpty) {
      return {
        'status': 'incomplete',
        'bookToman': hide ? null : book?.toString(),
        'statementToman': hide ? null : statement.statementToman.toString(),
        'differenceToman': null,
        'itemMismatch': false,
        'noteFa': 'اقلام یا مقطع صورتحساب ناقص است؛ تطبیق موفق اعلام نشد.',
      };
    }
    final itemCutoff = statement.asOf;
    final bookItems = <String>[];
    if (acct != null) {
      for (final j in store.journals.values) {
        if (itemCutoff != null && j.effectiveAt.isAfter(itemCutoff)) continue;
        if (!store.includesEvent(j.eventId, engine.scope)) continue;
        for (final line in j.lines) {
          if (line.accountId != acct.accountId) continue;
          if (line.debitToman > BigInt.zero) {
            bookItems.add('debit:${line.debitToman}');
          }
          if (line.creditToman > BigInt.zero) {
            bookItems.add('credit:${line.creditToman}');
          }
        }
      }
    }
    bookItems.sort();
    final stmtItems = [
      for (final item in statement.signedItems)
        '${item.direction}:${item.amountToman}',
    ]..sort();
    if (stmtItems.any((s) => !s.startsWith('debit:') && !s.startsWith('credit:'))) {
      return {
        'status': 'incomplete',
        'bookToman': hide ? null : book?.toString(),
        'statementToman': hide ? null : statement.statementToman.toString(),
        'differenceToman': null,
        'noteFa': 'جهت بدهکار/بستانکار اقلام صورتحساب ناقص است.',
      };
    }
    final itemMismatch =
        bookItems.length != stmtItems.length || !_sameItems(bookItems, stmtItems);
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

  bool _sameItems(List<String> a, List<String> b) {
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
    return store.accountBalanceToman(accountId, asOf: asOf, scope: scope);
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
