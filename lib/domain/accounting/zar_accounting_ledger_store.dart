import '../zar_domain_models.dart';
import 'zar_account.dart';
import 'zar_c4_noloss_policy.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_policy.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_asset_posting_validation.dart';
import 'zar_cost_basis.dart';
import 'zar_default_coa.dart';
import 'zar_e2h_bank_instruments.dart';
import 'zar_e2h_coa.dart';
import 'zar_journal.dart';
import 'zar_jewelry_piece.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_manufactured_purchase_authority.dart';
import 'zar_physical_movement.dart';
import 'zar_posting_receipt.dart';
import 'zar_trade_obligation.dart';
import '../industry/zar_security_permissions.dart';

class ZarAccountingOpenPeriod {
  ZarAccountingOpenPeriod({
    required this.periodId,
    required this.workspaceId,
    required this.label,
    required this.startsAt,
    required this.endsAt,
    this.locked = false,
  });

  final String periodId;
  final String workspaceId;
  final String label;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool locked;

  bool covers(DateTime instant) {
    final ms = instant.toUtc().millisecondsSinceEpoch;
    return ms >= startsAt.toUtc().millisecondsSinceEpoch &&
        ms <= endsAt.toUtc().millisecondsSinceEpoch;
  }
}

/// In-memory canonical ledger for P1 vertical slice (serializable maps ready).
class ZarAccountingLedgerStore {
  ZarAccountingLedgerStore({
    required this.workspaceId,
    ZarAccountingPolicy? policy,
  }) : policy = policy ?? ZarAccountingPolicy.bootstrapV1;

  final String workspaceId;
  ZarAccountingPolicy policy;

  /// Bound for E2-B3 manufactured purchase — resolves durable catalog/snapshots.
  ZarManufacturedPurchaseAuthority? manufacturedPurchaseAuthority;

  /// Session permissions for authoritative manufactured catalog/pricing reads.
  ZarUserPermissionSnapshot? manufacturedAuthSession;

  /// Workspace-scoped unique jewelry piece catalog.
  final ZarJewelryCatalog jewelryCatalog = ZarJewelryCatalog();

  /// E2-H instrument lifecycle projection. Not a second financial ledger.
  final ZarE2hInstrumentCatalog e2hCatalog = ZarE2hInstrumentCatalog();

  /// Durable C4 lab authorization hydrated from SQLite. Default fail-closed.
  bool c4LabAuthorized = false;
  String? c4LabWorkspaceId;
  String? c4PolicyId;
  String? c4PolicyVersion;
  final Map<String, ZarC4PolicyProvenanceRecord> c4Provenance = {};

  final Map<String, ZarAccount> accounts = {};
  final Map<String, ZarAccountingEvent> events = {};
  final Map<String, ZarJournalEntry> journals = {};
  final Map<String, ZarPhysicalAssetMovement> movements = {};
  final Map<String, ZarTradeObligation> obligations = {};

  /// Historical obligation reductions (memory + hydrate) for as-of reconstruction.
  final List<ZarObligationFulfilment> obligationFulfilments = [];

  /// Durable TX-14 booking lineage keyed by event id. Not a journal memo.
  final Map<String, Map<String, Object?>> eventTx14Bookings = {};

  /// Structured original-event linkage keyed by correction event id.
  final Map<String, String> eventOriginalEventIds = {};

  /// Authoritative command payloads keyed by event id (hydrate + post).
  final Map<String, Map<String, Object?>> eventCommandPayloads = {};

  void rememberEventPayloadAuthority(
    String eventId,
    Map<String, Object?> payload,
  ) {
    eventCommandPayloads[eventId] = Map<String, Object?>.from(payload);
    final original = '${payload['originalEventId'] ?? ''}'.trim();
    if (original.isNotEmpty) {
      eventOriginalEventIds[eventId] = original;
    }
    final booking = payload['tx14Booking'];
    if (booking is Map) {
      eventTx14Bookings[eventId] = Map<String, Object?>.from(booking);
    }
  }

  /// MWA / identity cost layers keyed by layerId.
  final Map<String, ZarCostBasisLayer> costLayers = {};
  final List<ZarAuditEvent> audits = [];
  final Map<String, String> idempotencyToEventId = {};
  final Map<String, String> idempotencyFingerprint = {};

  /// Per-event sync status (`provisional` / `acknowledged` / `rejected` / `conflict`).
  final Map<String, String> eventSyncStatus = {};
  final Set<String> memberUserIds = {};

  /// Explicit financial posting authority — membership alone is insufficient.
  final Set<String> financialPosterIds = {};

  /// Receipt payloads keyed by idempotency key (cache only; SQLite is SoT).
  final Map<String, Map<String, Object?>> receiptByIdempotencyKey = {};

  /// Built-in currency identities plus codes loaded from the workspace catalog.
  /// Posting never widens this set from a command payload.
  final Set<String> trustedCurrencyCodes = {
    ...ZarAssetPostingValidation.builtInCurrencyCodes,
  };

  void trustConfiguredCurrencies(Iterable<String> codes) {
    for (final code in codes) {
      final normalized = code.trim().toUpperCase();
      if (normalized.isNotEmpty) trustedCurrencyCodes.add(normalized);
    }
  }

  ZarAccountingOpenPeriod? openPeriod;

  /// All known periods for overlap / coverage checks (SQLite hydrate).
  final List<ZarAccountingOpenPeriod> periods = [];

  static const syncAcknowledged = 'acknowledged';
  static const syncProvisional = 'provisional';
  static const syncRejected = 'rejected';
  static const syncConflict = 'conflict';

  /// Confirmed / definitive financial effects — acknowledged only.
  /// Missing sync status does **not** silently authorize unverified effects.
  bool isConfirmedEvent(String eventId) =>
      eventSyncStatus[eventId] == syncAcknowledged;

  /// Operational offline balances — acknowledged + provisional.
  /// Rejected, conflict, and missing status stay out.
  bool isOperationalEvent(String eventId) {
    final status = eventSyncStatus[eventId];
    return status == syncAcknowledged || status == syncProvisional;
  }

  /// Report/filter helper for [ZarAccountingEffectScope].
  bool includesEvent(String eventId, ZarAccountingEffectScope scope) {
    switch (scope) {
      case ZarAccountingEffectScope.confirmed:
        return isConfirmedEvent(eventId);
      case ZarAccountingEffectScope.operational:
        return isOperationalEvent(eventId);
    }
  }

  /// Backward-compatible alias: definitive == confirmed (provisional excluded).
  bool isDefinitiveEvent(String eventId) => isConfirmedEvent(eventId);

  bool get hasProvisionalEvents =>
      eventSyncStatus.values.any((s) => s == syncProvisional);

  bool get hasUnconfirmedOrDegradedEvents => eventSyncStatus.values.any(
    (s) => s == syncProvisional || s == syncRejected || s == syncConflict,
  );

  /// Events present in the ledger without an explicit sync status.
  bool get hasMissingSyncStatusEvents =>
      events.keys.any((id) => !eventSyncStatus.containsKey(id));

  ZarCostBasisLayer? costLayerForAsset(String assetIdentityKey) {
    for (final layer in costLayers.values) {
      if (layer.assetIdentityKey == assetIdentityKey &&
          ZarExactDecimal.parse(layer.remainingQuantity).unscaled >
              BigInt.zero) {
        return layer;
      }
    }
    return null;
  }

  bool get isBootstrapped => accounts.isNotEmpty;

  /// Assigns inventory_coin on existing 1420 rows that predate the role.
  /// Does not rewrite journals or move historical 1400 balances.
  bool ensureInventoryCoinRole() {
    ZarAccount? coin;
    for (final a in accounts.values) {
      if (a.workspaceId == workspaceId && a.code == '1420') {
        coin = a;
        break;
      }
    }
    if (coin == null) return false;
    if ((coin.systemRole ?? '').trim() == ZarAccountSystemRole.inventoryCoin) {
      return false;
    }
    if ((coin.systemRole ?? '').trim().isNotEmpty) return false;
    accounts[coin.accountId] = ZarAccount(
      accountId: coin.accountId,
      workspaceId: coin.workspaceId,
      code: coin.code,
      name: coin.name,
      accountType: coin.accountType,
      normalBalance: coin.normalBalance,
      parentAccountId: coin.parentAccountId,
      controlAccount: coin.controlAccount,
      systemRole: ZarAccountSystemRole.inventoryCoin,
      postingAllowed: coin.postingAllowed,
      active: coin.active,
    );
    return true;
  }

  /// Assigns inventory_silver on existing 1410 rows that predate the role.
  /// Does not rewrite journals or move historical 1400 balances.
  bool ensureInventorySilverRole() {
    ZarAccount? silver;
    for (final a in accounts.values) {
      if (a.workspaceId == workspaceId && a.code == '1410') {
        silver = a;
        break;
      }
    }
    if (silver == null) return false;
    if ((silver.systemRole ?? '').trim() ==
        ZarAccountSystemRole.inventorySilver) {
      return false;
    }
    if ((silver.systemRole ?? '').trim().isNotEmpty) return false;
    accounts[silver.accountId] = ZarAccount(
      accountId: silver.accountId,
      workspaceId: silver.workspaceId,
      code: silver.code,
      name: silver.name,
      accountType: silver.accountType,
      normalBalance: silver.normalBalance,
      parentAccountId: silver.parentAccountId,
      controlAccount: silver.controlAccount,
      systemRole: ZarAccountSystemRole.inventorySilver,
      postingAllowed: silver.postingAllowed,
      active: silver.active,
    );
    return true;
  }

  void _assertUniqueJewelryAccountBinding({
    required String code,
    required String role,
    required String expectedAccountId,
  }) {
    final byCode = <ZarAccount>[];
    final byRole = <ZarAccount>[];
    final byId = <ZarAccount>[];
    for (final a in accounts.values) {
      if (a.workspaceId != workspaceId) continue;
      if (a.code == code) byCode.add(a);
      if ((a.systemRole ?? '').trim() == role) byRole.add(a);
      if (a.accountId == expectedAccountId) byId.add(a);
    }
    if (byCode.length > 1) {
      throw FormatException(
        'کد حساب $code در این فضای کاری یکتا نیست؛ ثبت جواهر مسدود شد.',
      );
    }
    if (byRole.length > 1) {
      throw FormatException(
        'نقش $role در این فضای کاری یکتا نیست؛ ثبت جواهر مسدود شد.',
      );
    }
    if (byId.length > 1) {
      throw FormatException(
        'شناسه حساب $expectedAccountId در این فضای کاری یکتا نیست؛ ثبت جواهر مسدود شد.',
      );
    }
    if (byRole.isNotEmpty && byRole.single.code != code) {
      throw FormatException(
        'نقش $role به حساب دیگری نگاشت شده؛ ثبت جواهر مسدود شد.',
      );
    }
    if (byCode.isNotEmpty &&
        byRole.isNotEmpty &&
        byCode.single.accountId != byRole.single.accountId) {
      throw FormatException(
        'پیوند حساب و نقش $code/$role ناسازگار است؛ ثبت جواهر مسدود شد.',
      );
    }
  }

  void _assertJewelryAccountPostable(ZarAccount account, String code) {
    if (!account.active || !account.postingAllowed) {
      throw FormatException(
        'حساب $code غیرفعال یا غیرقابل‌ثبت است؛ ثبت جواهر مسدود شد.',
      );
    }
  }

  /// Assigns inventory_jewelry on existing 1430 rows that predate the role.
  /// Does not rewrite journals or move historical 1400 balances.
  bool ensureInventoryJewelryRole() {
    _assertUniqueJewelryAccountBinding(
      code: '1430',
      role: ZarAccountSystemRole.inventoryJewelry,
      expectedAccountId: 'acct-1430',
    );
    ZarAccount? jewelry;
    for (final a in accounts.values) {
      if (a.workspaceId == workspaceId && a.code == '1430') {
        jewelry = a;
        break;
      }
    }
    if (jewelry == null) {
      throw const FormatException(
        'حساب موجودی جواهر ۱۴۳۰ یافت نشد؛ ثبت موجودی جواهر مسدود است.',
      );
    }
    if (jewelry.accountId != 'acct-1430') {
      throw const FormatException(
        'شناسه حساب ۱۴۳۰ با نگاشت موجودی جواهر هم‌خوان نیست؛ ثبت مسدود شد.',
      );
    }
    if (accounts.containsKey('acct-1430') &&
        accounts['acct-1430']!.code != '1430') {
      throw const FormatException(
        'شناسه حساب ۱۴۳۰ با حساب دیگری متعارض است؛ بازنویسی مجاز نیست.',
      );
    }
    if (jewelry.accountType != ZarAccountType.asset ||
        jewelry.normalBalance != ZarNormalBalance.debit ||
        jewelry.name.trim() != 'موجودی جواهر' ||
        (jewelry.parentAccountId ?? '') != 'acct-1000') {
      throw const FormatException(
        'حساب ۱۴۳۰ با نگاشت موجودی جواهر ناسازگار است؛ ثبت مسدود شد.',
      );
    }
    _assertJewelryAccountPostable(jewelry, '1430');
    final role = (jewelry.systemRole ?? '').trim();
    if (role == ZarAccountSystemRole.inventoryJewelry) return false;
    if (role.isNotEmpty) {
      throw const FormatException(
        'حساب ۱۴۳۰ نقش ناسازگار دارد؛ بازنویسی یا جابه‌جایی مجاز نیست.',
      );
    }
    accounts[jewelry.accountId] = ZarAccount(
      accountId: jewelry.accountId,
      workspaceId: jewelry.workspaceId,
      code: jewelry.code,
      name: jewelry.name,
      accountType: jewelry.accountType,
      normalBalance: jewelry.normalBalance,
      parentAccountId: jewelry.parentAccountId,
      controlAccount: jewelry.controlAccount,
      systemRole: ZarAccountSystemRole.inventoryJewelry,
      postingAllowed: jewelry.postingAllowed,
      active: jewelry.active,
    );
    return true;
  }

  /// Ensures dedicated jewelry sales account 4600. Fail-closed on conflict.
  bool ensureJewelryRevenueAccount() {
    _assertUniqueJewelryAccountBinding(
      code: '4600',
      role: ZarAccountSystemRole.revenueJewelry,
      expectedAccountId: 'acct-4600',
    );
    ZarAccount? byCode;
    ZarAccount? byRole;
    for (final a in accounts.values) {
      if (a.workspaceId != workspaceId) continue;
      if (a.code == '4600') byCode = a;
      if ((a.systemRole ?? '').trim() == ZarAccountSystemRole.revenueJewelry) {
        byRole = a;
      }
    }
    if (byRole != null && byRole.code != '4600') {
      throw const FormatException(
        'نقش فروش جواهر به حساب دیگری نگاشت شده؛ ثبت مسدود شد.',
      );
    }
    if (byCode != null) {
      if (byCode.accountId != 'acct-4600') {
        throw const FormatException(
          'شناسه حساب ۴۶۰۰ با نگاشت فروش جواهر هم‌خوان نیست؛ ثبت مسدود شد.',
        );
      }
      if (accounts.containsKey('acct-4600') &&
          accounts['acct-4600']!.code != '4600') {
        throw const FormatException(
          'شناسه حساب ۴۶۰۰ با حساب دیگری متعارض است؛ بازنویسی مجاز نیست.',
        );
      }
      if (byCode.accountType != ZarAccountType.revenue ||
          byCode.normalBalance != ZarNormalBalance.credit ||
          byCode.name.trim() != 'فروش جواهر' ||
          (byCode.parentAccountId ?? '') != 'acct-4000') {
        throw const FormatException(
          'حساب ۴۶۰۰ با نگاشت فروش جواهر ناسازگار است؛ ثبت مسدود شد.',
        );
      }
      _assertJewelryAccountPostable(byCode, '4600');
      final role = (byCode.systemRole ?? '').trim();
      if (role == ZarAccountSystemRole.revenueJewelry) return false;
      if (role.isNotEmpty) {
        throw const FormatException(
          'حساب ۴۶۰۰ نقش ناسازگار دارد؛ بازنویسی یا جابه‌جایی مجاز نیست.',
        );
      }
      accounts[byCode.accountId] = ZarAccount(
        accountId: byCode.accountId,
        workspaceId: byCode.workspaceId,
        code: byCode.code,
        name: byCode.name,
        accountType: byCode.accountType,
        normalBalance: byCode.normalBalance,
        parentAccountId: byCode.parentAccountId,
        controlAccount: byCode.controlAccount,
        systemRole: ZarAccountSystemRole.revenueJewelry,
        postingAllowed: byCode.postingAllowed,
        active: byCode.active,
      );
      return true;
    }
    final occupied = accounts['acct-4600'];
    if (occupied != null) {
      throw const FormatException(
        'شناسه حساب ۴۶۰۰ اشغال شده است؛ بازنویسی یا جابه‌جایی مجاز نیست.',
      );
    }
    for (final a in accounts.values) {
      if (a.workspaceId == workspaceId && a.accountId == 'acct-4600') {
        throw const FormatException(
          'شناسه حساب ۴۶۰۰ اشغال شده است؛ بازنویسی یا جابه‌جایی مجاز نیست.',
        );
      }
    }
    accounts['acct-4600'] = ZarAccount(
      accountId: 'acct-4600',
      workspaceId: workspaceId,
      code: '4600',
      name: 'فروش جواهر',
      accountType: ZarAccountType.revenue,
      normalBalance: ZarNormalBalance.credit,
      parentAccountId: 'acct-4000',
      controlAccount: false,
      systemRole: ZarAccountSystemRole.revenueJewelry,
      postingAllowed: true,
      active: true,
    );
    return true;
  }

  /// Validates dedicated manufactured wage-income account 4500.
  /// Missing account fail-closes. Compatible dormant seed may be activated
  /// only after identity and mapping are proven. Does not create, overwrite,
  /// steal, or remap an existing account.
  bool ensureManufacturedWageRevenueAccount() {
    requireManufacturedWageRevenueAccount();
    return false;
  }

  ZarAccount requireManufacturedWageRevenueAccount() {
    _assertUniqueJewelryAccountBinding(
      code: '4500',
      role: ZarAccountSystemRole.revenueWage,
      expectedAccountId: 'acct-4500',
    );
    ZarAccount? byCode;
    ZarAccount? byRole;
    var codeCount = 0;
    var roleCount = 0;
    for (final a in accounts.values) {
      if (a.workspaceId != workspaceId) continue;
      if (a.code == '4500') {
        codeCount++;
        byCode = a;
      }
      if ((a.systemRole ?? '').trim() == ZarAccountSystemRole.revenueWage) {
        roleCount++;
        byRole = a;
      }
    }
    if (codeCount > 1) {
      throw const FormatException(
        'حساب ۴۵۰۰ در این فضای کاری تکراری است؛ ثبت مسدود شد.',
      );
    }
    if (roleCount > 1) {
      throw const FormatException(
        'نقش درآمد اجرت در این فضای کاری تکراری است؛ ثبت مسدود شد.',
      );
    }
    if (byRole != null && byRole.code != '4500') {
      throw const FormatException(
        'نقش درآمد اجرت به حساب دیگری نگاشت شده؛ ثبت مسدود شد.',
      );
    }
    if (byCode == null) {
      throw const FormatException(
        'حساب درآمد اجرت ۴۵۰۰ موجود نیست؛ ثبت مسدود شد.',
      );
    }
    if (byCode.accountId != 'acct-4500') {
      throw const FormatException(
        'شناسه حساب ۴۵۰۰ با نگاشت درآمد اجرت هم‌خوان نیست؛ ثبت مسدود شد.',
      );
    }
    if (accounts.containsKey('acct-4500') &&
        accounts['acct-4500']!.code != '4500') {
      throw const FormatException(
        'شناسه حساب ۴۵۰۰ با حساب دیگری متعارض است؛ بازنویسی مجاز نیست.',
      );
    }
    if (byCode.workspaceId != workspaceId) {
      throw const FormatException(
        'حساب ۴۵۰۰ متعلق به فضای کاری دیگری است؛ ثبت مسدود شد.',
      );
    }
    if (byCode.accountType != ZarAccountType.revenue ||
        byCode.normalBalance != ZarNormalBalance.credit ||
        byCode.name.trim() != 'درآمد اجرت' ||
        (byCode.parentAccountId ?? '') != 'acct-4000') {
      throw const FormatException(
        'حساب ۴۵۰۰ با نگاشت درآمد اجرت ناسازگار است؛ ثبت مسدود شد.',
      );
    }
    _assertJewelryAccountPostable(byCode, '4500');
    final role = (byCode.systemRole ?? '').trim();
    if (role == ZarAccountSystemRole.revenueWage) return byCode;
    if (role.isNotEmpty) {
      throw const FormatException(
        'حساب ۴۵۰۰ نقش ناسازگار دارد؛ بازنویسی یا جابه‌جایی مجاز نیست.',
      );
    }
    final activated = ZarAccount(
      accountId: byCode.accountId,
      workspaceId: byCode.workspaceId,
      code: byCode.code,
      name: byCode.name,
      accountType: byCode.accountType,
      normalBalance: byCode.normalBalance,
      parentAccountId: byCode.parentAccountId,
      controlAccount: byCode.controlAccount,
      systemRole: ZarAccountSystemRole.revenueWage,
      postingAllowed: byCode.postingAllowed,
      active: byCode.active,
    );
    accounts[byCode.accountId] = activated;
    return activated;
  }

  /// True when a coin movement journal still hits inventory gold (`1400`).
  /// Historical 1400 rows stay immutable; new coin inventory posting is blocked
  /// until carrying can be proven. No silent migration.
  bool historicalCoinCarryingOnGoldUnproven() {
    final gold = findRole(ZarAccountSystemRole.inventoryGold);
    if (gold == null) return false;
    for (final m in movements.values) {
      if (m.assetIdentity.assetType != ZarAssetType.coin) continue;
      for (final j in journals.values) {
        if (j.eventId != m.eventId) continue;
        for (final line in j.lines) {
          if (line.accountId != gold.accountId) continue;
          if (line.debitToman > BigInt.zero || line.creditToman > BigInt.zero) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// True when a silver movement journal still hits inventory gold (`1400`).
  /// Historical 1400 rows stay immutable; new silver inventory posting is
  /// blocked until carrying can be proven. No silent migration to 1410.
  bool historicalSilverCarryingOnGoldUnproven() {
    final gold = findRole(ZarAccountSystemRole.inventoryGold);
    if (gold == null) return false;
    for (final m in movements.values) {
      if (m.assetIdentity.assetType != ZarAssetType.silver) continue;
      for (final j in journals.values) {
        if (j.eventId != m.eventId) continue;
        for (final line in j.lines) {
          if (line.accountId != gold.accountId) continue;
          if (line.debitToman > BigInt.zero || line.creditToman > BigInt.zero) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// True when a jewelry movement journal still hits inventory gold (`1400`).
  bool historicalJewelryCarryingOnGoldUnproven() {
    final gold = findRole(ZarAccountSystemRole.inventoryGold);
    if (gold == null) return false;
    for (final m in movements.values) {
      if (m.assetIdentity.assetType != ZarAssetType.jewelry) continue;
      for (final j in journals.values) {
        if (j.eventId != m.eventId) continue;
        for (final line in j.lines) {
          if (line.accountId != gold.accountId) continue;
          if (line.debitToman > BigInt.zero || line.creditToman > BigInt.zero) {
            return true;
          }
        }
      }
    }
    return false;
  }

  void bootstrap({
    required Iterable<String> cashboxIds,
    required String actorId,
    ZarAccountingOpenPeriod? period,
  }) {
    if (isBootstrapped) return;
    final chart = ZarAccountingFeatureFlags.bankPosCheckFinancialPostingEnabled
        ? ZarE2hCoa.bankReadyChart(
            workspaceId: workspaceId,
            cashboxIds: cashboxIds,
          )
        : zarBootstrapDefaultChartOfAccounts(
            workspaceId: workspaceId,
            cashboxIds: cashboxIds,
          );
    for (final a in chart) {
      accounts[a.accountId] = a;
    }
    openPeriod =
        period ??
        ZarAccountingOpenPeriod(
          periodId: 'period-open',
          workspaceId: workspaceId,
          label: 'دوره آزمایشی',
          startsAt: DateTime.utc(2020, 1, 1),
          endsAt: DateTime.utc(2099, 12, 31),
        );
    memberUserIds.add(actorId);
  }

  ZarAccount requireRole(String systemRole) {
    final match = accounts.values.where((a) => a.systemRole == systemRole);
    if (match.isEmpty) {
      throw FormatException('حساب سیستمی یافت نشد: $systemRole');
    }
    return match.first;
  }

  ZarAccount? findRole(String systemRole) {
    final match = accounts.values.where((a) => a.systemRole == systemRole);
    return match.isEmpty ? null : match.first;
  }

  void assertWorkspace(String ws) {
    if (ws.trim() != workspaceId) {
      throw const FormatException('دسترسی بین فضای کاری مجاز نیست.');
    }
  }

  void assertMember(String userId) {
    if (!memberUserIds.contains(userId)) {
      throw const FormatException('کاربر عضو فضای کاری نیست.');
    }
  }

  void grantFinancialPosting(String userId) {
    financialPosterIds.add(userId.trim());
  }

  void assertFinancialPoster(String userId) {
    assertMember(userId);
    if (!financialPosterIds.contains(userId)) {
      throw const FormatException(
        'کاربر مجوز ثبت مالی ندارد (عضویت به‌تنهایی کافی نیست).',
      );
    }
  }

  void assertPeriodOpen(DateTime effectiveAt) {
    final catalog = periods.isNotEmpty
        ? periods
        : (openPeriod == null
              ? const <ZarAccountingOpenPeriod>[]
              : [openPeriod!]);
    if (catalog.isEmpty) {
      throw const FormatException('دوره مالی تعریف نشده است.');
    }
    // Overlap / invalid bounds.
    for (var i = 0; i < catalog.length; i++) {
      final a = catalog[i];
      if (!a.endsAt.isAfter(a.startsAt) && a.endsAt != a.startsAt) {
        throw const FormatException('بازه دوره مالی نامعتبر است.');
      }
      for (var j = i + 1; j < catalog.length; j++) {
        final b = catalog[j];
        final overlap =
            a.startsAt.isBefore(b.endsAt) && b.startsAt.isBefore(a.endsAt) ||
            a.covers(b.startsAt) ||
            b.covers(a.startsAt);
        if (overlap && a.periodId != b.periodId) {
          throw const FormatException('دوره‌های مالی هم‌پوشان رد شدند.');
        }
      }
    }
    ZarAccountingOpenPeriod? covering;
    for (final p in catalog) {
      if (p.covers(effectiveAt)) {
        covering = p;
        break;
      }
    }
    if (covering == null) {
      throw const FormatException('تاریخ مؤثر خارج از دوره مالی باز است.');
    }
    if (covering.locked) {
      throw const FormatException('دوره مالی برای این تاریخ قفل است.');
    }
    openPeriod = covering;
  }

  void assertAccountPostable(String accountId) {
    final a = accounts[accountId];
    if (a == null || !a.active || !a.postingAllowed) {
      throw const FormatException('حساب برای ثبت سند معتبر نیست.');
    }
  }

  void assertDocumentNumberUnique({
    required String workspaceId,
    required String periodId,
    required String documentNumber,
  }) {
    final clash = journals.values.any(
      (j) =>
          j.workspaceId == workspaceId &&
          j.periodId == periodId &&
          j.documentNumber == documentNumber,
    );
    if (clash) {
      throw FormatException('شماره سند تکراری در دوره: $documentNumber');
    }
  }

  /// Posted journals are immutable via ordinary update/delete.
  void assertJournalMutable(String journalId) {
    final j = journals[journalId];
    if (j != null && j.status == ZarJournalStatus.posted) {
      throw const FormatException(
        'سند ثبت‌شده قابل ویرایش/حذف مستقیم نیست؛ از reversal استفاده کنید.',
      );
    }
  }

  void rejectDirectJournalMutation(String journalId) {
    assertJournalMutable(journalId);
    throw const FormatException('تغییر مستقیم سند مجاز نیست.');
  }

  void assertLineDimensions(ZarJournalLine line) {
    if (line.cashboxId != null && line.cashboxId!.trim().isEmpty) {
      throw const FormatException('شناسه صندوق نامعتبر است.');
    }
    if (line.personId != null && line.personId!.trim().isEmpty) {
      throw const FormatException('شناسه شخص نامعتبر است.');
    }
  }

  /// Deep-ish snapshot of mutable ledger maps for atomic rollback / backup.
  Map<String, Object?> exportSnapshot() => {
    'workspaceId': workspaceId,
    'policyVersion': policy.version,
    'accounts': accounts.map((k, v) => MapEntry(k, v.toMap())),
    'events': events.map((k, v) => MapEntry(k, v.toMap())),
    'journals': journals.map((k, v) => MapEntry(k, v.toMap())),
    'movements': movements.map((k, v) => MapEntry(k, v.toMap())),
    'obligations': obligations.map((k, v) => MapEntry(k, v.toMap())),
    'obligationFulfilments': obligationFulfilments
        .map((f) => f.toMap())
        .toList(growable: false),
    'eventTx14Bookings': eventTx14Bookings.map(
      (k, v) => MapEntry(k, Map<String, Object?>.from(v)),
    ),
    'eventOriginalEventIds': Map<String, String>.from(eventOriginalEventIds),
    'eventCommandPayloads': eventCommandPayloads.map(
      (k, v) => MapEntry(k, Map<String, Object?>.from(v)),
    ),
    'costLayers': costLayers.map((k, v) => MapEntry(k, v.toMap())),
    'audits': audits.map((a) => a.toMap()).toList(growable: false),
    'idempotencyToEventId': Map<String, String>.from(idempotencyToEventId),
    'idempotencyFingerprint': Map<String, String>.from(idempotencyFingerprint),
    'eventSyncStatus': Map<String, String>.from(eventSyncStatus),
    'memberUserIds': memberUserIds.toList(growable: false),
    'c4LabAuthorized': c4LabAuthorized,
    'c4LabWorkspaceId': c4LabWorkspaceId,
    'c4PolicyId': c4PolicyId,
    'c4PolicyVersion': c4PolicyVersion,
    'jewelryCatalog': jewelryCatalog.toMap(),
    'e2hCatalog': e2hCatalog.toMap(),
    'c4Provenance': c4Provenance.map((k, v) => MapEntry(k, v.toSqlRow())),
    'openPeriod': openPeriod == null
        ? null
        : {
            'periodId': openPeriod!.periodId,
            'workspaceId': openPeriod!.workspaceId,
            'label': openPeriod!.label,
            'startsAt': openPeriod!.startsAt.toUtc().toIso8601String(),
            'endsAt': openPeriod!.endsAt.toUtc().toIso8601String(),
            'locked': openPeriod!.locked,
          },
  };

  void restoreSnapshot(Map<String, Object?> snap) {
    if (snap['workspaceId'] != workspaceId) {
      throw const FormatException('بازیابی بک‌آپ بین فضای کاری مجاز نیست.');
    }
    accounts
      ..clear()
      ..addAll(
        (snap['accounts']! as Map).map(
          (k, v) => MapEntry(
            k as String,
            ZarAccount.fromMap(Map<String, Object?>.from(v as Map)),
          ),
        ),
      );
    events
      ..clear()
      ..addAll(
        (snap['events']! as Map).map(
          (k, v) => MapEntry(
            k as String,
            ZarAccountingEvent.fromMap(Map<String, Object?>.from(v as Map)),
          ),
        ),
      );
    eventSyncStatus
      ..clear()
      ..addAll(
        ((snap['eventSyncStatus'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(k as String, v as String),
        ),
      );
    journals
      ..clear()
      ..addAll(
        (snap['journals']! as Map).map(
          (k, v) => MapEntry(
            k as String,
            ZarJournalEntry.fromMap(Map<String, Object?>.from(v as Map)),
          ),
        ),
      );
    movements
      ..clear()
      ..addAll(
        (snap['movements']! as Map).map(
          (k, v) => MapEntry(
            k as String,
            ZarPhysicalAssetMovement.fromMap(
              Map<String, Object?>.from(v as Map),
            ),
          ),
        ),
      );
    obligations
      ..clear()
      ..addAll(
        (snap['obligations']! as Map).map(
          (k, v) => MapEntry(
            k as String,
            ZarTradeObligation.fromMap(Map<String, Object?>.from(v as Map)),
          ),
        ),
      );
    obligationFulfilments
      ..clear()
      ..addAll(
        ((snap['obligationFulfilments'] as List?) ?? const []).map(
          (f) => ZarObligationFulfilment.fromMap(
            Map<String, Object?>.from(f as Map),
          ),
        ),
      );
    eventTx14Bookings
      ..clear()
      ..addAll(
        ((snap['eventTx14Bookings'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(
            k as String,
            Map<String, Object?>.from(v as Map),
          ),
        ),
      );
    eventOriginalEventIds
      ..clear()
      ..addAll(
        Map<String, String>.from(
          (snap['eventOriginalEventIds'] as Map?) ?? const {},
        ),
      );
    eventCommandPayloads
      ..clear()
      ..addAll(
        ((snap['eventCommandPayloads'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(
            k as String,
            Map<String, Object?>.from(v as Map),
          ),
        ),
      );
    costLayers
      ..clear()
      ..addAll(
        ((snap['costLayers'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(
            k as String,
            ZarCostBasisLayer.fromMap(Map<String, Object?>.from(v as Map)),
          ),
        ),
      );
    jewelryCatalog.restore(
      snap['jewelryCatalog'] is Map
          ? Map<String, Object?>.from(snap['jewelryCatalog'] as Map)
          : null,
    );
    e2hCatalog.restore(
      snap['e2hCatalog'] is Map
          ? Map<String, Object?>.from(snap['e2hCatalog'] as Map)
          : null,
    );
    audits
      ..clear()
      ..addAll(
        (snap['audits']! as List).map(
          (a) => ZarAuditEvent.fromMap(Map<String, Object?>.from(a as Map)),
        ),
      );
    idempotencyToEventId
      ..clear()
      ..addAll(Map<String, String>.from(snap['idempotencyToEventId']! as Map));
    idempotencyFingerprint
      ..clear()
      ..addAll(
        Map<String, String>.from(snap['idempotencyFingerprint']! as Map),
      );
    memberUserIds
      ..clear()
      ..addAll((snap['memberUserIds']! as List).cast<String>());
    c4LabAuthorized = snap['c4LabAuthorized'] == true;
    c4LabWorkspaceId = snap['c4LabWorkspaceId'] as String?;
    c4PolicyId = snap['c4PolicyId'] as String?;
    c4PolicyVersion = snap['c4PolicyVersion'] as String?;
    c4Provenance
      ..clear()
      ..addAll(
        ((snap['c4Provenance'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(
            k as String,
            ZarC4PolicyProvenanceRecord.fromSqlRow(
              Map<String, Object?>.from(v as Map),
            ),
          ),
        ),
      );
    final p = snap['openPeriod'] as Map?;
    openPeriod = p == null
        ? null
        : ZarAccountingOpenPeriod(
            periodId: p['periodId']! as String,
            workspaceId: p['workspaceId']! as String,
            label: p['label']! as String,
            startsAt: DateTime.parse(p['startsAt']! as String).toUtc(),
            endsAt: DateTime.parse(p['endsAt']! as String).toUtc(),
            locked: p['locked'] as bool? ?? false,
          );
  }

  /// Signed balance in TOMAN using normal balance convention.
  ///
  /// Defaults to [ZarAccountingEffectScope.operational] so offline provisional
  /// posts still move day-to-day balances; definitive reports pass [confirmed].
  BigInt accountBalanceToman(
    String accountId, {
    DateTime? asOf,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final account = accounts[accountId];
    if (account == null) return BigInt.zero;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in journals.values) {
      if (j.workspaceId != workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!includesEvent(j.eventId, scope)) continue;
      if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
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

  String cashboxQuantity({
    required String cashboxId,
    required ZarAssetIdentity identity,
    ZarOwnershipKind? ownershipFilter,
    DateTime? asOf,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    var sum = ZarExactDecimal.parse('0');
    for (final m in movements.values) {
      if (m.workspaceId != workspaceId) continue;
      if (m.cashboxId != cashboxId) continue;
      if (m.assetIdentity.key != identity.key) continue;
      if (ownershipFilter != null && m.ownership != ownershipFilter) continue;
      if (asOf != null && m.effectiveAt.isAfter(asOf)) continue;
      if (!includesEvent(m.eventId, scope)) continue;
      sum = sum.add(ZarExactDecimal.parseSigned(m.quantityDelta));
    }
    return sum.toString();
  }

  BigInt personReceivableToman(String personId, {DateTime? asOf}) {
    var total = BigInt.zero;
    for (final o in obligations.values) {
      if (o.workspaceId != workspaceId || o.personId != personId) continue;
      if (o.direction != ZarObligationDirection.receive) continue;
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      if (!o.isOpen && BigInt.parse(o.remainingQuantity) == BigInt.zero) {
        continue;
      }
      total += BigInt.parse(o.remainingQuantity);
    }
    return total;
  }

  BigInt personPayableToman(String personId, {DateTime? asOf}) {
    var total = BigInt.zero;
    for (final o in obligations.values) {
      if (o.workspaceId != workspaceId || o.personId != personId) continue;
      if (o.direction != ZarObligationDirection.deliver) continue;
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (asOf != null && o.openedAt.isAfter(asOf)) continue;
      total += BigInt.parse(o.remainingQuantity);
    }
    return total;
  }
}
