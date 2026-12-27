import 'zar_cashbox.dart';
import 'zar_domain_models.dart';

enum ZarCashEntryKind { opening, adjustment, contribution, withdrawal, expense, delivery, reversal, transfer }

/// Append-only physical cashbox journal. Customer payments remain settlements;
/// these entries cover opening/counts, own funds and physical deal fulfilment.
class ZarCashEntry {
  ZarCashEntry({
    required this.id,
    required this.businessId,
    required this.cashboxId,
    required this.kind,
    required this.direction,
    required this.amount,
    required this.occurredAt,
    required this.note,
    this.dealId,
    this.reversesId,
    this.transferId,
    this.countedQuantity,
    this.expectedQuantity,
  }) {
    if (id.trim().isEmpty ||
        businessId.trim().isEmpty ||
        cashboxId.trim().isEmpty ||
        note.trim().isEmpty) {
      throw const FormatException('شناسه سند و شرح/دلیل الزامی است.');
    }
    if ((kind == ZarCashEntryKind.delivery) != (dealId != null) ||
        (kind == ZarCashEntryKind.reversal) != (reversesId != null)) {
      throw const FormatException('ارجاع سند صندوق نامعتبر است.');
    }
    if (kind == ZarCashEntryKind.transfer) {
      if (transferId == null || transferId!.trim().isEmpty) {
        throw const FormatException('انتقال صندوق به شناسه انتقال نیاز دارد.');
      }
      if (dealId != null || reversesId != null || countedQuantity != null) {
        throw const FormatException('انتقال نباید به معامله یا شمارش وصل باشد.');
      }
    } else if (transferId != null) {
      throw const FormatException('فقط سند انتقال می‌تواند شناسه انتقال داشته باشد.');
    }
    if (kind == ZarCashEntryKind.opening || kind == ZarCashEntryKind.contribution) {
      if (direction != ZarSettlementDirection.receive) {
        throw const FormatException('افتتاح و آورده باید ورودی باشند.');
      }
    }
    if ((kind == ZarCashEntryKind.withdrawal || kind == ZarCashEntryKind.expense) &&
        direction != ZarSettlementDirection.deliver) {
      throw const FormatException('برداشت و هزینه باید خروجی باشند.');
    }
    if ((countedQuantity == null) != (expectedQuantity == null)) {
      throw const FormatException('برای شمارش، هم مقدار شمارش و هم مانده مورد انتظار لازم است.');
    }
    if (countedQuantity != null) {
      normalizeDecimal(countedQuantity!);
      cashSigned(expectedQuantity!);
      if (kind != ZarCashEntryKind.adjustment) {
        throw const FormatException('شمارش فقط از نوع تطبیق و اصلاح مجاز است.');
      }
    }
  }

  final String id;
  final String businessId;
  final String cashboxId;
  final ZarCashEntryKind kind;
  final ZarSettlementDirection direction;
  final ZarAssetAmount amount;
  final DateTime occurredAt;
  final String note;
  final String? dealId;
  final String? reversesId;
  final String? transferId;
  final String? countedQuantity;
  final String? expectedQuantity;

  Map<String, Object?> toMap() => {
    'id': id,
    'businessId': businessId,
    'cashboxId': cashboxId,
    'kind': kind.name,
    'direction': direction.name, 'amount': amount.toMap(),
    'occurredAt': occurredAt.toUtc().toIso8601String(), 'note': note,
    'dealId': dealId,
    'reversesId': reversesId,
    'transferId': transferId,
    'countedQuantity': countedQuantity,
    'expectedQuantity': expectedQuantity,
  };

  factory ZarCashEntry.fromMap(Map<String, Object?> map) => ZarCashEntry(
    id: map['id']! as String,
    businessId: map['businessId']! as String,
    cashboxId: (map['cashboxId'] as String?)?.trim().isNotEmpty == true
        ? map['cashboxId']! as String
        : zarDefaultCashboxId,
    kind: ZarCashEntryKind.values.byName(map['kind']! as String),
    direction: ZarSettlementDirection.values.byName(map['direction']! as String),
    amount: ZarAssetAmount.fromMap(Map<String, Object?>.from(map['amount']! as Map)),
    occurredAt: DateTime.parse(map['occurredAt']! as String).toUtc(),
    note: map['note']! as String,
    dealId: map['dealId'] as String?,
    reversesId: map['reversesId'] as String?,
    transferId: map['transferId'] as String?,
    countedQuantity: map['countedQuantity'] as String?,
    expectedQuantity: map['expectedQuantity'] as String?,
  );
}

/// Canonical, unit-specific quantities used for partial fulfilment and counts.
Map<String, String> cashQuantities(ZarAssetAmount amount) {
  switch (amount) {
    case ZarGoldAssetAmount(:final value):
      return {'gold:${value.purity ?? 'unknown'}': zarGoldWeightInGrams(value.decimal, value.unit)};
    case ZarSilverAssetAmount(:final value):
      return {
        'silver:${value.purity ?? zarDefaultSilverFineness}': zarGoldWeightInGrams(
          value.decimal,
          value.unit,
        ),
      };
    case ZarCurrencyAssetAmount(:final value):
      return {'currency:${value.code}': cashDecimal(BigInt.from(value.minorUnits), value.minorUnitScale)};
    case ZarCoinBundleAmount(:final lines):
      final result = <String, String>{};
      for (final line in lines) {
        final key = 'coin:${line.coinTypeId}|${line.weightPerPieceGrams ?? ''}|${line.fineness ?? ''}';
        result[key] = cashAdd(result[key] ?? '0', line.quantity.toString());
      }
      return result;
    case ZarJewelryAssetAmount(:final value):
      return {'jewelry:piece:${value.pieceId}': value.pieceCount};
  }
}

String cashDecimal(BigInt units, int scale) {
  if (units == BigInt.zero) return '0';
  final sign = units.isNegative ? '-' : '';
  final digits = units.abs().toString().padLeft(scale + 1, '0');
  if (scale == 0) return '$sign$digits';
  final fraction = digits.substring(digits.length - scale).replaceFirst(RegExp(r'0+$'), '');
  return '$sign${digits.substring(0, digits.length - scale)}${fraction.isEmpty ? '' : '.$fraction'}';
}

({BigInt units, int scale}) cashSigned(String value) {
  final negative = value.startsWith('-');
  final parsed = ZarExactDecimal.parse(negative ? value.substring(1) : value);
  return (units: negative ? -parsed.unscaled : parsed.unscaled, scale: parsed.scale);
}

String cashAdd(String left, String right, {int sign = 1}) {
  final a = cashSigned(left), b = cashSigned(right);
  final scale = a.scale > b.scale ? a.scale : b.scale;
  return cashDecimal(a.units * BigInt.from(10).pow(scale - a.scale) +
      b.units * BigInt.from(sign) * BigInt.from(10).pow(scale - b.scale), scale);
}

int cashCompare(String left, String right) => cashSigned(cashAdd(left, right, sign: -1)).units.sign;

/// Maps validation failures to Persian copy for cashbox / journal UI.
/// Already-Persian messages pass through unchanged.
String zarUserFacingFormatException(Object error) {
  final raw = error is FormatException
      ? (error.message)
      : error.toString();
  final message = raw.trim();
  if (message.isEmpty) return 'مقدار واردشده معتبر نیست.';
  const known = <String, String>{
    'Gold purity cannot be empty.': 'عیار را وارد کنید.',
    'Invalid numeric amount.': 'مقدار واردشده معتبر نیست.',
    'Invalid numeric value.': 'مقدار واردشده معتبر نیست.',
    'Toman amount must be greater than zero.': 'مبلغ تومان باید بیشتر از صفر باشد.',
    'Toman amount exceeds the exact range.': 'مبلغ تومان از محدوده قابل ثبت خارج است.',
    'Gold unit price is required.': 'قیمت واحد طلا را وارد کنید.',
    'Silver unit price is required.': 'قیمت واحد نقره را وارد کنید.',
    'Gold quantity must be greater than zero.': 'مقدار طلا باید بیشتر از صفر باشد.',
    'Currency code is required.': 'کد ارز را وارد کنید.',
    'Currency amount must be greater than zero.': 'مقدار ارز باید بیشتر از صفر باشد.',
    'Unsupported currency minor-unit scale.': 'تعداد رقم اعشار ارز پشتیبانی نمی‌شود.',
    'Cannot deliver a cancelled deal.': 'نمی‌توان برای معامله لغوشده تحویل ثبت کرد.',
    'Cannot divide by zero.': 'تقسیم بر صفر مجاز نیست.',
    'Source exceeded.': 'جمع تخصیص از مبلغ سند بیشتر است.',
    'Weighted coin pricing requires weight and fineness.':
        'برای قیمت هر گرم، وزن و عیار لازم است.',
    'Coin deal pricing requires at least one line.':
        'قیمت‌گذاری سکه حداقل یک ردیف می‌خواهد.',
    'Coin deal pricing must cover every coin line exactly once.':
        'قیمت هر ردیف سکه را کامل کنید.',
    'Coin bundle requires unique non-empty lines.':
        'سطرهای سکه باید کامل و بدون تکرار باشند.',
    'Write already in progress.': 'ثبت قبلی هنوز تمام نشده است؛ کمی صبر کنید.',
  };
  final mapped = known[message];
  if (mapped != null) return mapped;
  final lower = message.toLowerCase();
  if (lower.contains('missing coin type') ||
      lower.contains('references a missing coin')) {
    return 'نوع سکه در فضای کاری پیدا نشد. یک‌بار از تنظیمات → انواع سکه ذخیره کنید یا دوباره ثبت را بزنید.';
  }
  if (lower.contains('coin pricing')) {
    return 'قیمت‌گذاری سکه ناقص یا نامعتبر است.';
  }
  if (RegExp(r'^[A-Za-z]').hasMatch(message)) {
    return 'مقدار واردشده معتبر نیست.';
  }
  return message;
}

/// User-facing save failure copy for quick-add / editors (FormatException,
/// cloud API, or opaque errors).
String zarUserFacingSaveError(Object error) {
  if (error is FormatException) return zarUserFacingFormatException(error);
  final raw = error.toString().trim();
  if (raw.isEmpty) return 'اطلاعات ثبت نشد. دوباره تلاش کنید.';
  return zarUserFacingFormatException(FormatException(raw));
}

/// Rebuild an amount with the same identity. Coin bundles must be split into
/// individual lines before editing a quantity.
ZarAssetAmount cashWithQuantity(ZarAssetAmount template, String quantity) {
  final normalized = normalizeDecimal(quantity);
  switch (template) {
    case ZarGoldAssetAmount(:final value):
      return ZarGoldAssetAmount(ZarGoldQuantity(decimal: normalized, purity: value.purity));
    case ZarSilverAssetAmount(:final value):
      return ZarSilverAssetAmount(
        ZarSilverQuantity(
          decimal: normalized,
          unit: value.unit,
          purity: value.purity,
        ),
      );
    case ZarCurrencyAssetAmount(:final value):
      final parsed = ZarExactDecimal.parse(normalized);
      if (parsed.scale > value.minorUnitScale) {
        throw const FormatException('تعداد رقم اعشار از حد مجاز ارز بیشتر است.');
      }
      final units = parsed.unscaled * BigInt.from(10).pow(value.minorUnitScale - parsed.scale);
      if (units > BigInt.from(ZarTomanAmount.maxExactValue)) {
        throw const FormatException('مقدار از محدوده قابل ثبت خارج است.');
      }
      return ZarCurrencyAssetAmount(ZarCurrencyAmount(code: value.code, minorUnits: units.toInt(), minorUnitScale: value.minorUnitScale));
    case ZarCoinBundleAmount(:final lines):
      if (lines.length != 1 || normalized.contains('.')) {
        throw const FormatException('تعداد سکه باید یک عدد صحیح باشد.');
      }
      final value = lines.single;
      return ZarCoinBundleAmount([ZarCoinLine(id: value.id, coinTypeId: value.coinTypeId,
        coinTypeNameSnapshot: value.coinTypeNameSnapshot, quantity: int.parse(normalized),
        weightPerPieceGrams: value.weightPerPieceGrams, fineness: value.fineness)]);
    case ZarJewelryAssetAmount(:final value):
      if (normalized != '1') {
        throw const FormatException('قطعه یکتای جواهر باید تعداد دقیقاً ۱ باشد.');
      }
      return ZarJewelryAssetAmount(value);
  }
}

Iterable<ZarAssetAmount> cashSplitAssets(ZarAssetAmount amount) sync* {
  if (amount is ZarCoinBundleAmount) {
    for (final line in amount.lines) { yield ZarCoinBundleAmount([line]); }
  } else { yield amount; }
}

Map<String, String> cashDeliveredForDeal(ZarDeal deal, Iterable<ZarCashEntry> entries,
    Iterable<ZarSettlement> settlements) {
  final result = <String, String>{};
  final reversed = entries.where((e) => e.reversesId != null).map((e) => e.reversesId).toSet();
  void add(ZarAssetAmount amount) {
    for (final q in cashQuantities(amount).entries) {
      result[q.key] = cashAdd(result[q.key] ?? '0', q.value);
    }
  }
  for (final entry in entries) {
    if (entry.dealId == deal.id && !reversed.contains(entry.id)) add(entry.amount);
  }
  final direction = deal.type == ZarDealType.buy ? ZarSettlementDirection.receive : ZarSettlementDirection.deliver;
  final keys = cashQuantities(deal.amount).keys.toSet();
  for (final s in settlements) {
    if (s.dealId == deal.id && s.personId == deal.personId && s.businessId == deal.businessId &&
        s.direction == direction && s.status == ZarSettlementStatus.completed) {
      for (final q in cashQuantities(s.amount).entries) {
        if (keys.contains(q.key)) result[q.key] = cashAdd(result[q.key] ?? '0', q.value);
      }
    }
  }
  return result;
}

void validateCashEntries({required Iterable<ZarCashEntry> entries,
    required Iterable<ZarDeal> deals, required Iterable<ZarSettlement> settlements}) {
  final list = entries.toList();
  final byId = {for (final e in list) e.id: e};
  if (byId.length != list.length) {
    throw const FormatException('شناسه سند صندوق تکراری است.');
  }
  final settlementIds = settlements.map((s) => s.id).toSet();
  if (list.any((e) => settlementIds.contains(e.id))) {
    throw const FormatException('شناسه سند با تسویه تداخل دارد.');
  }
  final dealMap = {for (final d in deals) d.id: d};
  final reversed = <String>{};
  final openings = <String>{};
  for (final e in list) {
    if (e.kind == ZarCashEntryKind.opening) {
      for (final key in cashQuantities(e.amount).keys) {
        if (!openings.add('${e.cashboxId}:${e.businessId}:$key')) {
          throw const FormatException('برای این دارایی قبلاً افتتاح ثبت شده است.');
        }
      }
    }
    if (e.reversesId != null) {
      final original = byId[e.reversesId];
      if (original == null || original.kind == ZarCashEntryKind.reversal ||
          original.kind == ZarCashEntryKind.opening || !reversed.add(original.id) ||
          e.businessId != original.businessId ||
          e.cashboxId != original.cashboxId ||
          e.direction == original.direction ||
          e.occurredAt.isBefore(original.occurredAt)) {
        throw const FormatException('برگشت سند نامعتبر است.');
      }
      final quantities = cashQuantities(original.amount), reverse = cashQuantities(e.amount);
      if (quantities.length != reverse.length || quantities.entries.any((q) => reverse[q.key] != q.value)) {
        throw const FormatException('برگشت باید دقیقاً با سند اصلی برابر باشد.');
      }
    }
    if (e.dealId != null) {
      final deal = dealMap[e.dealId];
      if (deal == null || deal.businessId != e.businessId ||
          e.direction != (deal.type == ZarDealType.buy ? ZarSettlementDirection.receive : ZarSettlementDirection.deliver) ||
          !cashQuantities(deal.amount).keys.toSet().containsAll(cashQuantities(e.amount).keys)) {
        throw const FormatException('تحویل با معامله هم‌خوان نیست.');
      }
    }
    if (e.countedQuantity != null) {
      final q = cashQuantities(e.amount);
      if (q.length != 1) {
        throw const FormatException('شمارش فقط برای یک دارایی مجاز است.');
      }
      final difference = cashAdd(e.countedQuantity!, e.expectedQuantity!, sign: -1);
      final signed = e.direction == ZarSettlementDirection.receive ? q.values.single : '-${q.values.single}';
      if (q.length != 1 || cashCompare(difference, signed) != 0) {
        throw const FormatException('اختلاف شمارش با سند ثبت‌شده هم‌خوان نیست.');
      }
    }
  }
  final transferGroups = <String, List<ZarCashEntry>>{};
  for (final entry in list) {
    if (entry.kind != ZarCashEntryKind.transfer) continue;
    final key = entry.transferId!;
    transferGroups.putIfAbsent(key, () => []).add(entry);
  }
  for (final group in transferGroups.values) {
    if (group.length != 2) throw const FormatException('هر انتقال باید دقیقاً دو ردیف داشته باشد.');
    final outgoing = group.where((e) => e.direction == ZarSettlementDirection.deliver).toList();
    final incoming = group.where((e) => e.direction == ZarSettlementDirection.receive).toList();
    if (outgoing.length != 1 || incoming.length != 1) {
      throw const FormatException('جفت انتقال باید یک خروجی و یک ورودی داشته باشد.');
    }
    final out = outgoing.single;
    final inn = incoming.single;
    final outQuantities = cashQuantities(out.amount);
    final inQuantities = cashQuantities(inn.amount);
    if (out.cashboxId == inn.cashboxId ||
        out.businessId != inn.businessId ||
        out.occurredAt != inn.occurredAt ||
        out.transferId != inn.transferId ||
        outQuantities.length != inQuantities.length ||
        outQuantities.entries.any((q) => inQuantities[q.key] != q.value)) {
      throw const FormatException('جفت انتقال نامعتبر است.');
    }
  }
  for (final deal in dealMap.values) {
    // Always cap fulfilment: journal deliveries AND deal-linked completed
    // settlements both count toward the deal (cashDeliveredForDeal). Skipping
    // when no journal row existed allowed settlement-only over-delivery.
    final delivered = cashDeliveredForDeal(deal, list, settlements);
    if (delivered.isEmpty) continue;
    final quantities = cashQuantities(deal.amount);
    if (delivered.entries.any((q) => cashCompare(q.value, quantities[q.key] ?? '0') > 0)) {
      throw const FormatException('مقدار تحویل از باقی‌مانده معامله بیشتر است.');
    }
  }
}

/// Additional checks for a new write; historical restore may include cancelled
/// deals with physical movements that must remain in the journal.
void validateNewCashEntry(ZarCashEntry entry, Iterable<ZarCashEntry> existing,
    Iterable<ZarDeal> deals, Iterable<ZarSettlement> settlements) {
  if (entry.dealId != null) {
    final deal = deals.where((d) => d.id == entry.dealId).firstOrNull;
    if (deal == null || deal.status == ZarDealStatus.cancelled || entry.occurredAt.isBefore(deal.dealAt)) {
      throw const FormatException('این معامله قابل تحویل نیست یا تاریخ تحویل قبل از معامله است.');
    }
  }
  if (entry.kind == ZarCashEntryKind.opening) {
    final keys = cashQuantities(entry.amount).keys.toSet();
    if (existing.any(
      (e) =>
          e.businessId == entry.businessId &&
          e.cashboxId == entry.cashboxId &&
          cashQuantities(e.amount).keys.any(keys.contains),
    )) {
      throw const FormatException('برای این دارایی گردش ثبت شده است؛ از شمارش و تطبیق استفاده کنید.');
    }
  }
  validateCashEntries(entries: [...existing, entry], deals: deals, settlements: settlements);
}

/// Mirrored till-to-till transfer rows (outgoing deliver + incoming receive).
({ZarCashEntry out, ZarCashEntry inEntry}) zarBuildCashTransferPair({
  required String transferId,
  required String outId,
  required String inId,
  required String businessId,
  required String fromCashboxId,
  required String toCashboxId,
  required ZarAssetAmount amount,
  required DateTime occurredAt,
  required String note,
}) {
  if (fromCashboxId == toCashboxId) {
    throw const FormatException('صندوق مبدأ و مقصد باید متفاوت باشند.');
  }
  final stamp = occurredAt.toUtc();
  final body = note.trim();
  return (
    out: ZarCashEntry(
      id: outId,
      businessId: businessId,
      cashboxId: fromCashboxId,
      kind: ZarCashEntryKind.transfer,
      direction: ZarSettlementDirection.deliver,
      amount: amount,
      occurredAt: stamp,
      note: body,
      transferId: transferId,
    ),
    inEntry: ZarCashEntry(
      id: inId,
      businessId: businessId,
      cashboxId: toCashboxId,
      kind: ZarCashEntryKind.transfer,
      direction: ZarSettlementDirection.receive,
      amount: amount,
      occurredAt: stamp,
      note: body,
      transferId: transferId,
    ),
  );
}
