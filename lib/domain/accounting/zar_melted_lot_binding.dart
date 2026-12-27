import 'dart:convert';

import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_melted_canonical_fineness.dart';
import 'zar_melted_lot.dart';
import 'zar_melted_quotation.dart';
import 'zar_physical_movement.dart';
import 'zar_posting_receipt.dart';
import 'zar_post_accounting_event.dart';

/// C3 movement-bound lot allocation kind. Remaining is derived — never a
/// second independently mutable stock ledger.
enum ZarMeltedLotBindingKind {
  receive,
  deliver,
  saleReturn,
  purchaseReturn,
  transformConsume,
  transformProduce,
  transformReverseConsume,
  transformReverseProduce,
}

/// Durable C3 allocation row bound to a canonical event + movement.
class ZarMeltedLotBindingRecord {
  ZarMeltedLotBindingRecord({
    required this.workspaceId,
    required this.bindingId,
    required this.lotId,
    required this.eventId,
    required this.movementId,
    required this.economicAssetKey,
    required this.cashboxId,
    required this.ownership,
    required this.quantityGrams,
    required this.kind,
    required this.actorId,
    DateTime? boundAt,
  }) : boundAt = (boundAt ?? DateTime.now()).toUtc() {
    if (workspaceId.trim().isEmpty ||
        bindingId.trim().isEmpty ||
        lotId.trim().isEmpty ||
        eventId.trim().isEmpty ||
        movementId.trim().isEmpty) {
      throw const FormatException('پیوند محمولهٔ C3 ناقص است.');
    }
    final qty = ZarExactDecimal.parse(quantityGrams.trim());
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار پیوند محموله باید مثبت باشد.');
    }
  }

  final String workspaceId;
  final String bindingId;
  final String lotId;
  final String eventId;
  final String movementId;
  final String economicAssetKey;
  final String cashboxId;
  final ZarOwnershipKind ownership;
  final String quantityGrams;
  final ZarMeltedLotBindingKind kind;
  final String actorId;
  final DateTime boundAt;

  bool get increasesRemaining =>
      kind == ZarMeltedLotBindingKind.receive ||
      kind == ZarMeltedLotBindingKind.saleReturn ||
      kind == ZarMeltedLotBindingKind.transformProduce ||
      kind == ZarMeltedLotBindingKind.transformReverseProduce;

  Map<String, Object?> toSqlRow() => {
    'workspace_id': workspaceId,
    'binding_id': bindingId,
    'lot_id': lotId,
    'event_id': eventId,
    'movement_id': movementId,
    'economic_asset_key': economicAssetKey,
    'cashbox_id': cashboxId,
    'ownership': ownership.name,
    'quantity_grams': quantityGrams,
    'kind': kind.name,
    'bound_at': boundAt.toUtc().toIso8601String(),
    'actor_id': actorId,
  };

  factory ZarMeltedLotBindingRecord.fromSqlRow(Map<String, Object?> row) {
    return ZarMeltedLotBindingRecord(
      workspaceId: (row['workspace_id'] as String?) ?? '',
      bindingId: (row['binding_id'] as String?) ?? '',
      lotId: (row['lot_id'] as String?) ?? '',
      eventId: (row['event_id'] as String?) ?? '',
      movementId: (row['movement_id'] as String?) ?? '',
      economicAssetKey: (row['economic_asset_key'] as String?) ?? '',
      cashboxId: (row['cashbox_id'] as String?) ?? '',
      ownership: ZarOwnershipKind.values.byName(
        (row['ownership'] as String?) ?? '',
      ),
      quantityGrams: (row['quantity_grams'] as String?) ?? '',
      kind: ZarMeltedLotBindingKind.values.byName(
        (row['kind'] as String?) ?? '',
      ),
      actorId: (row['actor_id'] as String?) ?? '',
      boundAt: DateTime.parse((row['bound_at'] as String?) ?? ''),
    );
  }
}

/// Derived C3 remaining + conservation helpers. C1 observational grams are
/// excluded from every inventory equation.
abstract final class ZarMeltedLotC3Math {
  static String remainingGrams(Iterable<ZarMeltedLotBindingRecord> bindings) {
    var sum = ZarExactDecimal.parse('0');
    for (final b in bindings) {
      final q = ZarExactDecimal.parse(b.quantityGrams);
      sum = b.increasesRemaining ? sum.add(q) : sum.addSignedNegative(q);
    }
    if (sum.unscaled < BigInt.zero) {
      throw const FormatException('مانده محمولهٔ C3 منفی است.');
    }
    return sum.toString();
  }

  static Iterable<ZarMeltedLotBindingRecord> operationalOnly(
    Iterable<ZarMeltedLotBindingRecord> bindings,
    ZarAccountingLedgerStore store,
  ) => bindings.where((b) => store.isOperationalEvent(b.eventId));

  static String ownedAttributedGrams({
    required Iterable<ZarMeltedLotBindingRecord> bindings,
    required Map<String, ZarMeltedLotRecord> lots,
    required String economicAssetKey,
    ZarAccountingLedgerStore? operationalFilter,
  }) {
    final scoped = operationalFilter == null
        ? bindings
        : operationalOnly(bindings, operationalFilter);
    final byLot = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in scoped) {
      byLot.putIfAbsent(b.lotId, () => []).add(b);
    }
    var sum = ZarExactDecimal.parse('0');
    for (final entry in byLot.entries) {
      final lot = lots[entry.key];
      if (lot == null) continue;
      if (lot.economicAssetKey != economicAssetKey) continue;
      if (lot.ownership != ZarOwnershipKind.owned) continue;
      sum = sum.add(ZarExactDecimal.parse(remainingGrams(entry.value)));
    }
    return sum.toString();
  }

  static String ownedInventoryGramsForCashbox({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
    required String cashboxId,
  }) {
    var sum = ZarExactDecimal.parse('0');
    final cb = cashboxId.trim();
    for (final m in store.movements.values) {
      if (m.assetIdentity.key != asset.key) continue;
      if (m.cashboxId != cb) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (!store.isOperationalEvent(m.eventId)) continue;
      sum = sum.add(ZarExactDecimal.parseSigned(m.quantityDelta));
    }
    return sum.toString();
  }

  static String ownedAttributedGramsForCashbox({
    required Iterable<ZarMeltedLotBindingRecord> bindings,
    required Map<String, ZarMeltedLotRecord> lots,
    required String economicAssetKey,
    required String cashboxId,
    ZarAccountingLedgerStore? operationalFilter,
  }) {
    final cb = cashboxId.trim();
    final scoped = operationalFilter == null
        ? bindings
        : operationalOnly(bindings, operationalFilter);
    final byLot = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in scoped) {
      byLot.putIfAbsent(b.lotId, () => []).add(b);
    }
    var sum = ZarExactDecimal.parse('0');
    for (final entry in byLot.entries) {
      final lot = lots[entry.key];
      if (lot == null) continue;
      if (lot.economicAssetKey != economicAssetKey) continue;
      if (lot.cashboxId != cb) continue;
      if (lot.ownership != ZarOwnershipKind.owned) continue;
      sum = sum.add(ZarExactDecimal.parse(remainingGrams(entry.value)));
    }
    return sum.toString();
  }

  static String disclosedLegacyUnattributedForCashbox({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
    required String cashboxId,
    required Iterable<ZarMeltedLotBindingRecord> bindings,
    required Map<String, ZarMeltedLotRecord> lots,
  }) {
    final inv = ownedInventoryGramsForCashbox(
      store: store,
      asset: asset,
      cashboxId: cashboxId,
    );
    final attr = ownedAttributedGramsForCashbox(
      bindings: bindings,
      lots: lots,
      economicAssetKey: asset.key,
      cashboxId: cashboxId,
      operationalFilter: store,
    );
    return disclosedLegacyUnattributed(
      ownedInventoryGrams: inv,
      ownedAttributedGrams: attr,
    );
  }

  static String ownedInventoryGrams({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
  }) {
    var sum = ZarExactDecimal.parse('0');
    for (final m in store.movements.values) {
      if (m.assetIdentity.key != asset.key) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (!store.isOperationalEvent(m.eventId)) continue;
      sum = sum.add(ZarExactDecimal.parseSigned(m.quantityDelta));
    }
    return sum.toString();
  }

  /// `sum(C3 owned remaining) + legacyUnattributed = owned inventory`.
  static String disclosedLegacyUnattributed({
    required String ownedInventoryGrams,
    required String ownedAttributedGrams,
  }) {
    final inv = ZarExactDecimal.parseSigned(ownedInventoryGrams);
    final attr = ZarExactDecimal.parse(ownedAttributedGrams);
    final legacy = inv.addSignedNegative(attr);
    if (legacy.unscaled < BigInt.zero) {
      throw const FormatException(
        'مانده محموله‌های C3 از موجودی مالک‌شده بیشتر است.',
      );
    }
    return legacy.toString();
  }

  static void assertExactTypedId(String value, String field) {
    if (value.isEmpty || value != value.trim()) {
      throw FormatException('شناسه $field باید دقیقاً و بدون بازنویسی باشد.');
    }
  }

  static void validateDurableBindingGraph({
    required String workspaceId,
    required List<ZarMeltedLotBindingRecord> bindings,
    required Map<String, Map<String, Object?>> eventsById,
    required Map<String, Map<String, Object?>> movementsById,
    required Map<String, ZarMeltedLotRecord> lotsById,
  }) {
    final movementSeen = <String>{};
    final tripleSeen = <String>{};
    final bindingIds = <String>{};
    final byEvent = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in bindings) {
      assertExactTypedId(b.workspaceId, 'workspace');
      assertExactTypedId(b.bindingId, 'binding');
      assertExactTypedId(b.lotId, 'lot');
      assertExactTypedId(b.eventId, 'event');
      assertExactTypedId(b.movementId, 'movement');
      assertExactTypedId(b.actorId, 'actor');
      if (b.workspaceId != workspaceId) {
        throw const FormatException(
          'پیوند محموله متعلق به فضای کاری دیگری است.',
        );
      }
      if (!bindingIds.add(b.bindingId)) {
        throw const FormatException('شناسه پیوند محموله تکراری است.');
      }
      final qtyParsed = ZarExactDecimal.parse(b.quantityGrams);
      if (qtyParsed.toString() != b.quantityGrams) {
        throw const FormatException(
          'مقدار پیوند باید شکل کانونی دقیق داشته باشد.',
        );
      }
      final lot = lotsById[b.lotId];
      if (lot == null) {
        throw const FormatException(
          'پیوند محموله به محمولهٔ ناموجود اشاره دارد.',
        );
      }
      if (lot.economicAssetKey != b.economicAssetKey ||
          lot.cashboxId != b.cashboxId ||
          lot.ownership != b.ownership) {
        throw const FormatException(
          'پیوند محموله با مشخصات محموله ناسازگار است.',
        );
      }
      final ev = eventsById[b.eventId];
      if (ev == null) {
        throw const FormatException(
          'پیوند محموله به رویداد ناموجود اشاره دارد.',
        );
      }
      if ((ev['workspace_id'] as String?) != b.workspaceId) {
        throw const FormatException('رویداد پیوند workspace ناسازگار است.');
      }
      if ((ev['actor_id'] as String?) != b.actorId) {
        throw const FormatException('عامل رویداد با پیوند ناسازگار است.');
      }
      final createdRaw = ev['created_at'];
      if (createdRaw is! String || createdRaw.isEmpty) {
        throw const FormatException('زمان رویداد پیوند نامعتبر است.');
      }
      final createdAt = DateTime.parse(createdRaw).toUtc();
      if (b.boundAt.toUtc() != createdAt) {
        throw const FormatException('زمان پیوند با رویداد ناسازگار است.');
      }
      final mv = movementsById[b.movementId];
      if (mv == null) {
        throw const FormatException('پیوند محموله به گردش ناموجود اشاره دارد.');
      }
      if (mv['event_id'] != b.eventId) {
        throw const FormatException(
          'گردش فیزیکی به رویداد پیوند ناسازگار اشاره دارد.',
        );
      }
      if (mv['workspace_id'] != b.workspaceId ||
          mv['cashbox_id'] != b.cashboxId ||
          mv['asset_identity_key'] != b.economicAssetKey ||
          (mv['ownership'] as String?) != b.ownership.name) {
        throw const FormatException(
          'گردش فیزیکی با پیوند محموله ناسازگار است.',
        );
      }
      final delta = ZarExactDecimal.parseSigned(
        (mv['quantity_delta'] as String?) ?? '',
      );
      if (delta.unsignedMagnitude().compareDecimal(qtyParsed) != 0) {
        throw const FormatException('مقدار گردش با پیوند ناسازگار است.');
      }
      final increases = b.increasesRemaining;
      if (increases && delta.unscaled <= BigInt.zero) {
        throw const FormatException('علامت گردش با نوع پیوند ناسازگار است.');
      }
      if (!increases && delta.unscaled >= BigInt.zero) {
        throw const FormatException('علامت گردش با نوع پیوند ناسازگار است.');
      }
      final eventType = ev['economic_type'] as String? ?? '';
      final expectedKind = eventType == 'delivery'
          ? (delta.unscaled > BigInt.zero
                ? ZarMeltedLotBindingKind.receive
                : ZarMeltedLotBindingKind.deliver)
          : eventType == 'saleReturn'
          ? ZarMeltedLotBindingKind.saleReturn
          : eventType == 'purchaseReturn'
          ? ZarMeltedLotBindingKind.purchaseReturn
          : eventType == 'physicalTransformation'
          ? (delta.unscaled > BigInt.zero
                ? ZarMeltedLotBindingKind.transformProduce
                : ZarMeltedLotBindingKind.transformConsume)
          : eventType == 'physicalTransformationReversal'
          ? (delta.unscaled > BigInt.zero
                ? ZarMeltedLotBindingKind.transformReverseProduce
                : ZarMeltedLotBindingKind.transformReverseConsume)
          : null;
      if (expectedKind == null || b.kind != expectedKind) {
        throw const FormatException(
          'نوع پیوند با نوع/جهت رویداد کانونی ناسازگار است.',
        );
      }
      if (!movementSeen.add(b.movementId)) {
        throw const FormatException('گردش فیزیکی در بیش از یک پیوند تکرار شد.');
      }
      final triple = '${b.eventId}|${b.movementId}|${b.lotId}';
      if (!tripleSeen.add(triple)) {
        throw const FormatException('پیوند تکراری رویداد/گردش/محموله رد شد.');
      }
      final payload = _payloadOf(ev);
      final payloadLot = payload['meltedLotId'];
      final payloadLotId = payloadLot is String ? payloadLot.trim() : '';
      if (payloadLotId.isNotEmpty && payloadLotId != b.lotId) {
        throw const FormatException(
          'meltedLotId فرمان با پیوند durable ناسازگار است.',
        );
      }
      if (eventType == 'delivery' && payloadLotId.isEmpty) {
        throw const FormatException(
          'تحویل پیوندخورده نیازمند meltedLotId صریح است.',
        );
      }
      byEvent.putIfAbsent(b.eventId, () => []).add(b);
    }

    for (final ev in eventsById.values) {
      if ((ev['workspace_id'] as String?) != workspaceId) continue;
      final payload = _payloadOf(ev);
      final eventId = ev['event_id'] as String? ?? '';
      final type = ev['economic_type'] as String? ?? '';
      final payloadLot = payload['meltedLotId'];
      final payloadLotId = payloadLot is String ? payloadLot.trim() : '';
      final bound = byEvent[eventId] ?? const <ZarMeltedLotBindingRecord>[];
      if (payloadLotId.isNotEmpty && bound.isEmpty) {
        throw const FormatException(
          'رویداد با meltedLotId بدون پیوند durable رد شد.',
        );
      }
      if (bound.isNotEmpty &&
          type != 'delivery' &&
          type != 'saleReturn' &&
          type != 'purchaseReturn' &&
          type != 'physicalTransformation' &&
          type != 'physicalTransformationReversal') {
        throw const FormatException('پیوند محموله روی رویداد نامرتبط رد شد.');
      }
      if ((type == 'physicalTransformation' ||
              type == 'physicalTransformationReversal') &&
          bound.length != 2) {
        throw const FormatException(
          'رویداد تبدیل C4 باید دقیقاً دو پیوند محموله داشته باشد.',
        );
      }
      if (type == 'delivery' && bound.isNotEmpty && payloadLotId.isEmpty) {
        throw const FormatException(
          'پیوند روی تحویل بدون meltedLotId صریح رد شد.',
        );
      }
      if (type == 'saleReturn' || type == 'purchaseReturn') {
        final original = payload['originalEventId'] as String?;
        if (original == null || original.isEmpty) {
          if (bound.isNotEmpty) {
            throw const FormatException(
              'برگشت پیوندخورده بدون رویداد اصلی رد شد.',
            );
          }
          continue;
        }
        final originalBound = byEvent[original] ?? const [];
        if (originalBound.isEmpty) {
          if (bound.isNotEmpty) {
            throw const FormatException(
              'پیوند برگشت بدون اصل پیوندخورده رد شد.',
            );
          }
          continue;
        }
        if (bound.length != 1) {
          throw const FormatException(
            'برگشت رویداد پیوندخورده باید دقیقاً یک پیوند داشته باشد.',
          );
        }
        if (bound.single.lotId != originalBound.single.lotId ||
            bound.single.cashboxId != originalBound.single.cashboxId) {
          throw const FormatException(
            'برگشت باید به محموله و مکان رویداد اصلی پیوند بخورد.',
          );
        }
        if (payloadLotId.isNotEmpty &&
            payloadLotId != originalBound.single.lotId) {
          throw const FormatException(
            'meltedLotId برگشت با محموله رویداد اصلی ناسازگار است.',
          );
        }
      }
    }

    final byLot = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in bindings) {
      byLot.putIfAbsent(b.lotId, () => []).add(b);
    }
    for (final entry in byLot.entries) {
      final ordered = [...entry.value]
        ..sort((a, b) {
          final byTime = a.boundAt.toUtc().compareTo(b.boundAt.toUtc());
          if (byTime != 0) return byTime;
          return a.bindingId.compareTo(b.bindingId);
        });
      var prefix = ZarExactDecimal.parse('0');
      final cap = ZarExactDecimal.parse(
        lotsById[entry.key]!.observationalAlloyGrams,
      );
      for (final b in ordered) {
        final q = ZarExactDecimal.parse(b.quantityGrams);
        prefix = b.increasesRemaining
            ? prefix.add(q)
            : prefix.addSignedNegative(q);
        if (prefix.unscaled < BigInt.zero) {
          throw const FormatException('مانده محمولهٔ C3 منفی است.');
        }
        if (prefix.isGreaterThan(cap)) {
          throw const FormatException(
            'مانده محموله از ظرفیت مشاهده‌ای بیشتر است.',
          );
        }
      }
      final rem = ZarExactDecimal.parse(remainingGrams(entry.value));
      if (rem.isGreaterThan(cap)) {
        throw const FormatException(
          'مانده محموله از ظرفیت مشاهده‌ای بیشتر است.',
        );
      }
    }

    final scopes = <({String assetKey, String cashboxId})>{};
    for (final mv in movementsById.values) {
      if ((mv['workspace_id'] as String?) != workspaceId) continue;
      if ((mv['ownership'] as String?) != ZarOwnershipKind.owned.name) continue;
      final key = mv['asset_identity_key'] as String? ?? '';
      if (!key.startsWith('gold:')) continue;
      scopes.add((assetKey: key, cashboxId: mv['cashbox_id'] as String? ?? ''));
    }
    for (final scope in scopes) {
      var inv = ZarExactDecimal.parse('0');
      for (final mv in movementsById.values) {
        if ((mv['workspace_id'] as String?) != workspaceId) continue;
        if ((mv['ownership'] as String?) != ZarOwnershipKind.owned.name) {
          continue;
        }
        if ((mv['asset_identity_key'] as String?) != scope.assetKey) continue;
        if ((mv['cashbox_id'] as String?) != scope.cashboxId) continue;
        inv = inv.add(
          ZarExactDecimal.parseSigned((mv['quantity_delta'] as String?) ?? '0'),
        );
      }
      var attr = ZarExactDecimal.parse('0');
      for (final entry in byLot.entries) {
        final lot = lotsById[entry.key];
        if (lot == null) continue;
        if (lot.economicAssetKey != scope.assetKey) continue;
        if (lot.cashboxId != scope.cashboxId) continue;
        if (lot.ownership != ZarOwnershipKind.owned) continue;
        attr = attr.add(ZarExactDecimal.parse(remainingGrams(entry.value)));
      }
      disclosedLegacyUnattributed(
        ownedInventoryGrams: inv.toString(),
        ownedAttributedGrams: attr.toString(),
      );
    }
  }

  static Map<String, Object?> _payloadOf(Map<String, Object?> eventRow) {
    final raw = eventRow['payload_json'];
    if (raw is Map) return Map<String, Object?>.from(raw);
    if (raw is! String || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, Object?>.from(decoded);
    } on Object {
      return const {};
    }
    return const {};
  }
}

extension ZarExactDecimalC3Compare on ZarExactDecimal {
  ZarExactDecimal addSignedNegative(ZarExactDecimal other) =>
      add(ZarExactDecimal.parseSigned('-${other.toString()}'));

  int compareDecimal(ZarExactDecimal other) {
    final d = add(ZarExactDecimal.parseSigned('-${other.toString()}'));
    return d.unscaled.compareTo(BigInt.zero);
  }

  bool isGreaterThan(ZarExactDecimal other) => compareDecimal(other) > 0;

  ZarExactDecimal unsignedMagnitude() {
    final text = toString();
    return ZarExactDecimal.parse(
      text.startsWith('-') ? text.substring(1) : text,
    );
  }
}

/// Command-boundary quotation + melted identity gates (C3).
abstract final class ZarMeltedC3CommandGate {
  static void assertCanonicalNewMeltedKey(ZarAssetIdentity asset) {
    if (!asset.isMeltedGold) return;
    ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(asset.key);
  }

  /// Ambiguous alias vs canonical form — detect, never merge.
  static void assertNoAmbiguousAlias(String assetKey) {
    final k = assetKey.trim();
    if (!k.startsWith('gold:')) return;
    final suffix = k.substring(5);
    if (!RegExp(r'^\d{3,4}$').hasMatch(suffix)) return;
    final n = int.tryParse(suffix);
    if (n == null || n < 1 || n > 1000) return;
    final canonical =
        ZarMeltedCanonicalFineness.canonicalEconomicKeyFromFineness(n);
    if (k != canonical) {
      throw FormatException(
        'نام مستعار عیار تشخیص داده شد ($k در برابر $canonical)؛ ادغام خودکار مجاز نیست.',
      );
    }
  }

  /// Historical alias vs canonical coexistence is ambiguous; never merge.
  static void assertNoHistoricalAliasAmbiguity({
    required ZarAccountingLedgerStore store,
    required String incomingKey,
  }) {
    assertNoAmbiguousAlias(incomingKey);
    if (!incomingKey.startsWith('gold:')) return;
    final incomingSuffix = incomingKey.substring(5);
    final incomingN = int.tryParse(incomingSuffix);
    if (incomingN == null) return;
    void consider(String key) {
      if (!key.startsWith('gold:') || key == incomingKey) return;
      final suffix = key.substring(5);
      final n = int.tryParse(suffix);
      if (n == null || n != incomingN) return;
      throw FormatException(
        'نام مستعار عیار تاریخی تشخیص داده شد ($key در برابر $incomingKey)؛ ادغام خودکار مجاز نیست.',
      );
    }

    for (final m in store.movements.values) {
      consider(m.assetIdentity.key);
    }
    for (final layer in store.costLayers.values) {
      consider(layer.assetIdentityKey);
    }
  }

  static Map<String, Object?> bindAcceptedQuotation({
    required ZarMeltedQuotationEnvelope quotation,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
  }) {
    assertCanonicalNewMeltedKey(asset);
    if (!quotation.isAccepted || quotation.agreedConsiderationToman == null) {
      throw const FormatException(
        'مظنه پذیرفته‌شده برای ثبت معامله الزامی است.',
      );
    }
    final roundTrip = ZarMeltedQuotationEnvelope.fromMap(quotation.toMap());
    if (roundTrip.contentFingerprint != quotation.contentFingerprint) {
      throw const FormatException('محتوای مظنه با اثرانگشت هم‌خوان نیست.');
    }
    final derived = ZarMeltedQuotationEnvelope.deriveContentFingerprint(
      roundTrip,
    );
    if (derived != quotation.contentFingerprint) {
      throw const FormatException('اثرانگشت مظنه ناسازگار است.');
    }
    if (quotation.quotationTomanQ <= BigInt.zero) {
      throw const FormatException('مظنه صفر مجاز نیست.');
    }
    final agreed = quotation.agreedConsiderationToman!;
    if (agreed <= BigInt.zero) {
      throw const FormatException('مبلغ توافقی صفر مجاز نیست.');
    }
    if (amountToman != agreed) {
      throw const FormatException(
        'مبلغ معامله باید برابر ملاحظهٔ توافقی باشد؛ پیش‌نمایش مظنه مرجع نیست.',
      );
    }
    final n = ZarExactDecimal.parse(quantity.trim()).toString();
    if (n != ZarExactDecimal.parse(quotation.actualAlloyGramsN).toString()) {
      throw const FormatException('وزن معامله با مظنه هم‌خوان نیست.');
    }
    final expectedKey =
        ZarMeltedCanonicalFineness.canonicalEconomicKeyFromFineness(
          quotation.finenessF,
        );
    if (asset.key != expectedKey) {
      throw const FormatException('عیار معامله با مظنه هم‌خوان نیست.');
    }
    return {
      'meltedQuoteId': quotation.quoteId,
      'meltedQuoteFingerprint': quotation.contentFingerprint,
      'agreedConsiderationToman': agreed.toString(),
      'meltedQuotation': quotation.toMap(),
    };
  }

  static void assertPayloadQuotationMatchesTrade({
    required Map<String, Object?> payload,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
  }) {
    final raw = payload['meltedQuotation'];
    if (raw == null) return;
    if (raw is! Map) {
      throw const FormatException('پوش مظنه معامله نامعتبر است.');
    }
    final quote = ZarMeltedQuotationEnvelope.fromMap(
      Map<String, Object?>.from(raw),
    );
    bindAcceptedQuotation(
      quotation: quote,
      asset: asset,
      quantity: quantity,
      amountToman: amountToman,
    );
    if (payload['meltedQuoteId'] != quote.quoteId ||
        payload['meltedQuoteFingerprint'] != quote.contentFingerprint ||
        payload['agreedConsiderationToman'] !=
            quote.agreedConsiderationToman.toString()) {
      throw const FormatException('هویت مظنه با فرمان معامله هم‌خوان نیست.');
    }
  }
}

/// In-process C3 bind rules used by the persistent repository.
class ZarMeltedLotC3Binder {
  ZarMeltedLotC3Binder({
    required this.loadLot,
    required this.loadAssays,
    required this.loadBindings,
  });

  final ZarMeltedLotRecord? Function(String lotId) loadLot;
  final List<ZarMeltedAssayRecord> Function(String lotId) loadAssays;
  final List<ZarMeltedLotBindingRecord> Function() loadBindings;

  String remainingForLot(String lotId, ZarAccountingLedgerStore store) =>
      ZarMeltedLotC3Math.remainingGrams(
        ZarMeltedLotC3Math.operationalOnly(
          loadBindings().where((b) => b.lotId == lotId),
          store,
        ),
      );

  void validateBeforePost({
    required ZarPostAccountingCommand command,
    required ZarAccountingLedgerStore store,
  }) {
    final type = command.economicType;
    final payload = command.payload;
    if (type == ZarSettlementEconomicType.tradeAgreement) {
      final key = payload['assetIdentityKey'] as String?;
      if (key != null && key.startsWith('gold:')) {
        ZarMeltedC3CommandGate.assertNoHistoricalAliasAmbiguity(
          store: store,
          incomingKey: key,
        );
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(key);
      }
      final partialQuote =
          payload['meltedQuoteId'] != null ||
          payload['meltedQuoteFingerprint'] != null ||
          payload['agreedConsiderationToman'] != null;
      if (partialQuote && payload['meltedQuotation'] == null) {
        throw const FormatException(
          'فیلدهای مظنه جزئی بدون پوش کامل مظنه رد شد.',
        );
      }
      if (payload['meltedQuotation'] != null) {
        final asset = ZarAssetIdentity.parse(key ?? '');
        final qty =
            (payload['quantity'] ?? payload['goldGrams'] ?? '') as String;
        final amount = BigInt.parse('${payload['amountToman']}');
        ZarMeltedC3CommandGate.assertPayloadQuotationMatchesTrade(
          payload: payload,
          asset: asset,
          quantity: qty,
          amountToman: amount,
        );
      }
      return;
    }

    if (type == ZarSettlementEconomicType.delivery) {
      _validateDelivery(command, store);
      return;
    }
    if (type == ZarSettlementEconomicType.saleReturn ||
        type == ZarSettlementEconomicType.purchaseReturn) {
      _validateReturn(command, store);
      return;
    }
    if (type == ZarSettlementEconomicType.transfer) {
      _validateTransfer(command, store);
      return;
    }
    if (type == ZarSettlementEconomicType.physicalTransformation ||
        type == ZarSettlementEconomicType.physicalTransformationReversal) {
      return;
    }
    final strayLot = (payload['meltedLotId'] as String?)?.trim();
    if (strayLot != null && strayLot.isNotEmpty) {
      throw const FormatException('meltedLotId برای این نوع فرمان مجاز نیست.');
    }
  }

  /// Pre-commit invariant: non-negative lot remaining, observational cap,
  /// and per-cashbox conservation (attributed + legacy = owned inventory).
  void assertPostCommitInvariants({required ZarAccountingLedgerStore store}) {
    final bindings = ZarMeltedLotC3Math.operationalOnly(loadBindings(), store);
    final lots = _lotsById();
    final byLot = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in bindings) {
      byLot.putIfAbsent(b.lotId, () => []).add(b);
    }
    for (final entry in byLot.entries) {
      final lot = lots[entry.key];
      if (lot == null) {
        throw const FormatException(
          'پیوند به محمولهٔ ناموجود پس از ثبت رد شد.',
        );
      }
      final rem = ZarExactDecimal.parse(
        ZarMeltedLotC3Math.remainingGrams(entry.value),
      );
      final cap = ZarExactDecimal.parse(lot.observationalAlloyGrams);
      if (rem.isGreaterThan(cap)) {
        throw const FormatException(
          'مانده محموله از ظرفیت مشاهده‌ای بیشتر است.',
        );
      }
    }
    final scopes = <({String assetKey, String cashboxId})>{};
    for (final m in store.movements.values) {
      if (!store.isOperationalEvent(m.eventId)) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (!m.assetIdentity.isMeltedGold) continue;
      scopes.add((assetKey: m.assetIdentity.key, cashboxId: m.cashboxId));
    }
    for (final scope in scopes) {
      final asset = ZarAssetIdentity.parse(scope.assetKey);
      ZarMeltedLotC3Math.disclosedLegacyUnattributedForCashbox(
        store: store,
        asset: asset,
        cashboxId: scope.cashboxId,
        bindings: loadBindings(),
        lots: lots,
      );
    }
    for (final b in bindings) {
      final mv = store.movements[b.movementId];
      if (mv == null || mv.eventId != b.eventId) {
        throw const FormatException(
          'پیوند محموله پس از ثبت به گردش کانونی متصل نیست.',
        );
      }
    }
  }

  ZarMeltedLotBindingRecord? bindAfterPost({
    required ZarPostAccountingCommand command,
    required ZarPostingReceipt receipt,
    required ZarAccountingLedgerStore store,
  }) {
    if (receipt.replayed) return null;
    if (command.economicType ==
            ZarSettlementEconomicType.physicalTransformation ||
        command.economicType ==
            ZarSettlementEconomicType.physicalTransformationReversal) {
      return null;
    }
    final lotId = _resolveLotId(command, store);
    if (lotId == null) return null;
    final goldMove = _goldMovement(receipt.movements);
    if (goldMove == null) {
      throw const FormatException('پیوند محموله نیازمند گردش طلای آب‌شده است.');
    }
    final lot = loadLot(lotId);
    if (lot == null) {
      throw const FormatException('محموله برای پیوند C3 یافت نشد.');
    }
    final kind = _kindFor(command.economicType, goldMove);
    _assertMovementMatchesLot(
      movement: goldMove,
      lot: lot,
      kind: kind,
      command: command,
    );
    return ZarMeltedLotBindingRecord(
      workspaceId: store.workspaceId,
      bindingId: 'mlb-${receipt.event.eventId}-${goldMove.movementId}',
      lotId: lot.lotId,
      eventId: receipt.event.eventId,
      movementId: goldMove.movementId,
      economicAssetKey: lot.economicAssetKey,
      cashboxId: goldMove.cashboxId,
      ownership: lot.ownership,
      quantityGrams: ZarExactDecimal.parseSigned(
        goldMove.quantityDelta,
      ).unsignedMagnitude().toString(),
      kind: kind,
      actorId: command.actorId,
      boundAt: receipt.postedAt,
    );
  }

  void _validateDelivery(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final obligationId = command.payload['obligationId'] as String?;
    if (obligationId == null) return;
    final obl = store.obligations[obligationId];
    if (obl == null || !obl.assetIdentity.isMeltedGold) return;
    ZarMeltedC3CommandGate.assertNoAmbiguousAlias(obl.assetIdentity.key);
    final qty = ZarExactDecimal.parse(
      (command.payload['quantity'] as String).trim(),
    );
    final cashboxId = (command.payload['cashboxId'] as String).trim();
    final lotId = (command.payload['meltedLotId'] as String?)?.trim();
    final lots = _lotsById();
    final bindings = loadBindings();

    if (obl.direction == ZarObligationDirection.deliver) {
      // Sale delivery consumes owned stock.
      if (lotId == null || lotId.isEmpty) {
        final legacy = ZarMeltedLotC3Math.disclosedLegacyUnattributedForCashbox(
          store: store,
          asset: obl.assetIdentity,
          cashboxId: cashboxId,
          bindings: bindings,
          lots: lots,
        );
        if (qty.isGreaterThan(ZarExactDecimal.parse(legacy))) {
          throw const FormatException(
            'تحویل فروش از موجودی منتسب به محموله نیازمند lotId صریح است.',
          );
        }
        return;
      }
      if (command.payload['transferControl'] == false) {
        throw const FormatException(
          'تحویل فروش با پیوند محموله نیازمند انتقال مالکیت است.',
        );
      }
      _assertLotUsableForOwnedCogs(
        lotId: lotId,
        expectedKey: obl.assetIdentity.key,
        cashboxId: cashboxId,
        workspaceId: store.workspaceId,
        quantity: qty,
        store: store,
      );
      return;
    }

    // Purchase receive: lot bind optional (legacy unattributed remains valid).
    if (lotId == null || lotId.isEmpty) return;
    final lot = _requireLot(lotId, store.workspaceId);
    if (lot.economicAssetKey != obl.assetIdentity.key) {
      throw const FormatException('عیار محموله با تعهد دریافت هم‌خوان نیست.');
    }
    if (lot.cashboxId != cashboxId) {
      throw const FormatException('مکان محموله با صندوق دریافت هم‌خوان نیست.');
    }
    final transferControl = command.payload['transferControl'] != false;
    if (lot.ownership == ZarOwnershipKind.owned && !transferControl) {
      throw const FormatException(
        'دریافت امانی نمی‌تواند به محمولهٔ مالک‌شده پیوند بخورد.',
      );
    }
    if (lot.ownership == ZarOwnershipKind.consignment && transferControl) {
      throw const FormatException('محموله امانی واجد موجودی مالک‌شده نیست.');
    }
    final remaining = ZarExactDecimal.parse(remainingForLot(lotId, store));
    final cap = ZarExactDecimal.parse(lot.observationalAlloyGrams);
    final next = remaining.add(qty);
    if (next.isGreaterThan(cap)) {
      throw const FormatException(
        'دریافت از ظرفیت مشاهده‌ای محموله بیشتر است.',
      );
    }
  }

  void _validateReturn(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final originalEventId = command.payload['originalEventId'] as String?;
    if (originalEventId == null) return;
    final originalBindings = loadBindings()
        .where((b) => b.eventId == originalEventId)
        .toList();
    final requested = (command.payload['meltedLotId'] as String?)?.trim();
    if (originalBindings.isEmpty) {
      if (requested != null && requested.isNotEmpty) {
        throw const FormatException(
          'برگشت به محموله‌ای که رویداد اصلی به آن پیوند نخورده رد شد.',
        );
      }
      return;
    }
    if (originalBindings.length != 1) {
      throw const FormatException('پیوند محموله رویداد اصلی مبهم است.');
    }
    final bound = originalBindings.single;
    if (requested != null && requested.isNotEmpty && requested != bound.lotId) {
      throw const FormatException(
        'برگشت باید به محمولهٔ اصلی پیوندخورده باشد.',
      );
    }
    final qty = ZarExactDecimal.parse(
      (command.payload['quantity'] as String).trim(),
    );
    final cmdCashbox = (command.payload['cashboxId'] as String?)?.trim();
    if (cmdCashbox != null &&
        cmdCashbox.isNotEmpty &&
        cmdCashbox != bound.cashboxId) {
      throw const FormatException(
        'برگشت باید به مکان/صندوق محمولهٔ اصلی باشد.',
      );
    }
    if (command.economicType == ZarSettlementEconomicType.purchaseReturn) {
      final remaining = ZarExactDecimal.parse(
        remainingForLot(bound.lotId, store),
      );
      if (qty.isGreaterThan(remaining)) {
        throw const FormatException('برگشت خرید از مانده محموله بیشتر است.');
      }
    }
    if (command.economicType == ZarSettlementEconomicType.saleReturn) {
      final lot = _requireLot(bound.lotId, store.workspaceId);
      final remaining = ZarExactDecimal.parse(
        remainingForLot(bound.lotId, store),
      );
      final cap = ZarExactDecimal.parse(lot.observationalAlloyGrams);
      if (remaining.add(qty).isGreaterThan(cap)) {
        throw const FormatException('برگشت فروش از ظرفیت محموله بیشتر است.');
      }
    }
  }

  void _validateTransfer(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final assetKey = command.payload['assetIdentityKey'] as String?;
    final qtyRaw = command.payload['quantity'] as String?;
    if (assetKey == null ||
        !assetKey.startsWith('gold:') ||
        qtyRaw == null ||
        qtyRaw.trim().isEmpty) {
      return;
    }
    final fromId = (command.payload['fromCashboxId'] as String?)?.trim() ?? '';
    if (fromId.isEmpty) return;
    final asset = ZarAssetIdentity.parse(assetKey);
    final qty = ZarExactDecimal.parse(qtyRaw.trim());
    final lots = _lotsById();
    final bindings = loadBindings();
    final legacy = ZarMeltedLotC3Math.disclosedLegacyUnattributedForCashbox(
      store: store,
      asset: asset,
      cashboxId: fromId,
      bindings: bindings,
      lots: lots,
    );
    if (qty.isGreaterThan(ZarExactDecimal.parse(legacy))) {
      throw const FormatException(
        'انتقال موجودی منتسب به محموله در این بسته مجاز نیست.',
      );
    }
  }

  void _assertLotUsableForOwnedCogs({
    required String lotId,
    required String expectedKey,
    required String cashboxId,
    required String workspaceId,
    required ZarExactDecimal quantity,
    required ZarAccountingLedgerStore store,
  }) {
    final lot = _requireLot(lotId, workspaceId);
    if (lot.economicAssetKey != expectedKey) {
      throw const FormatException('عیار محموله با تعهد فروش هم‌خوان نیست.');
    }
    if (lot.cashboxId != cashboxId) {
      throw const FormatException('مکان محموله با صندوق تحویل هم‌خوان نیست.');
    }
    if (lot.ownership != ZarOwnershipKind.owned) {
      throw const FormatException(
        'موجودی امانی واجد بهای تمام‌شدهٔ مالک‌شده نیست.',
      );
    }
    final assays = loadAssays(lotId);
    final current = ZarMeltedLotContract.currentAssay(assays);
    if (current != null && current.status == ZarMeltedAssayStatus.pending) {
      throw const FormatException(
        'موجودی مشروط/در انتظار ری‌گیری برای COGS مالک‌شده آزاد نمی‌شود.',
      );
    }
    if (ZarMeltedLotContract.hasAssayMismatch(
      declaredFineness: lot.declaredFineness,
      current: current,
    )) {
      throw const FormatException(
        'ناهم‌خوانی ری‌گیری حل‌نشده؛ تخصیص COGS تازه مسدود شد.',
      );
    }
    ZarMeltedC3CommandGate.assertNoAmbiguousAlias(lot.economicAssetKey);
    final remaining = ZarExactDecimal.parse(remainingForLot(lotId, store));
    if (quantity.isGreaterThan(remaining)) {
      throw const FormatException('تخصیص از مانده محموله بیشتر است.');
    }
    if (remaining.compareDecimal(ZarExactDecimal.parse('0')) <= 0) {
      throw const FormatException('مانده محموله برای تخصیص کافی نیست.');
    }
  }

  void _assertMovementMatchesLot({
    required ZarPhysicalAssetMovement movement,
    required ZarMeltedLotRecord lot,
    required ZarMeltedLotBindingKind kind,
    required ZarPostAccountingCommand command,
  }) {
    if (movement.workspaceId != lot.workspaceId) {
      throw const FormatException(
        'گردش فیزیکی با فضای کاری محموله ناسازگار است.',
      );
    }
    if (movement.cashboxId != lot.cashboxId) {
      throw const FormatException('گردش فیزیکی با صندوق محموله ناسازگار است.');
    }
    if (movement.assetIdentity.key != lot.economicAssetKey) {
      throw const FormatException('گردش فیزیکی با عیار محموله ناسازگار است.');
    }
    if (movement.ownership != lot.ownership) {
      throw const FormatException('مالکیت گردش با محموله ناسازگار است.');
    }
    final signed = ZarExactDecimal.parseSigned(movement.quantityDelta);
    final increases =
        kind == ZarMeltedLotBindingKind.receive ||
        kind == ZarMeltedLotBindingKind.saleReturn;
    if (increases && signed.unscaled <= BigInt.zero) {
      throw const FormatException(
        'علامت گردش با دریافت/برگشت فروش ناسازگار است.',
      );
    }
    if (!increases && signed.unscaled >= BigInt.zero) {
      throw const FormatException(
        'علامت گردش با تحویل/برگشت خرید ناسازگار است.',
      );
    }
    final cmdQty = ZarExactDecimal.parse(
      (command.payload['quantity'] as String).trim(),
    );
    final mag = ZarExactDecimal.parseSigned(
      movement.quantityDelta,
    ).unsignedMagnitude();
    if (mag.compareDecimal(cmdQty) != 0) {
      throw const FormatException('مقدار گردش با فرمان تحویل ناسازگار است.');
    }
  }

  String? _resolveLotId(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final requested = (command.payload['meltedLotId'] as String?)?.trim();
    if (requested != null && requested.isNotEmpty) return requested;
    if (command.economicType == ZarSettlementEconomicType.saleReturn ||
        command.economicType == ZarSettlementEconomicType.purchaseReturn) {
      final originalEventId = command.payload['originalEventId'] as String?;
      if (originalEventId == null) return null;
      final original = loadBindings()
          .where((b) => b.eventId == originalEventId)
          .toList();
      if (original.length == 1) return original.single.lotId;
    }
    return null;
  }

  ZarMeltedLotBindingKind _kindFor(
    ZarSettlementEconomicType type,
    ZarPhysicalAssetMovement movement,
  ) {
    switch (type) {
      case ZarSettlementEconomicType.delivery:
        return ZarExactDecimal.parseSigned(movement.quantityDelta).unscaled >=
                BigInt.zero
            ? ZarMeltedLotBindingKind.receive
            : ZarMeltedLotBindingKind.deliver;
      case ZarSettlementEconomicType.saleReturn:
        return ZarMeltedLotBindingKind.saleReturn;
      case ZarSettlementEconomicType.purchaseReturn:
        return ZarMeltedLotBindingKind.purchaseReturn;
      default:
        throw const FormatException(
          'نوع رویداد برای پیوند محموله نامعتبر است.',
        );
    }
  }

  ZarPhysicalAssetMovement? _goldMovement(
    List<ZarPhysicalAssetMovement> movements,
  ) {
    final gold = movements.where((m) => m.assetIdentity.isMeltedGold).toList();
    if (gold.isEmpty) return null;
    if (gold.length != 1) {
      throw const FormatException('گردش طلای آب‌شده برای پیوند یکتا نیست.');
    }
    return gold.single;
  }

  ZarMeltedLotRecord _requireLot(String lotId, String workspaceId) {
    final lot = loadLot(lotId);
    if (lot == null) {
      throw const FormatException('محموله یافت نشد.');
    }
    if (lot.workspaceId != workspaceId) {
      throw const FormatException('محموله متعلق به فضای کاری دیگری است.');
    }
    return lot;
  }

  Map<String, ZarMeltedLotRecord> _lotsById() {
    final ids = {for (final b in loadBindings()) b.lotId};
    final out = <String, ZarMeltedLotRecord>{};
    for (final id in ids) {
      final lot = loadLot(id);
      if (lot != null) out[id] = lot;
    }
    return out;
  }
}
