import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_exact_money_and_metal.dart';
import '../zar_domain_models.dart';

/// Shared inventory-role selection for canonical posting.
///
/// Currency posts to FX inventory, catalogued coins to coin inventory,
/// weight-metal silver to silver inventory, and remaining families
/// (melted/manufactured) to gold inventory.
abstract final class ZarInventoryAccounting {
  static String inventoryRoleForAsset(ZarAssetIdentity asset) {
    switch (asset.assetType) {
      case ZarAssetType.currency:
        return ZarAccountSystemRole.inventoryFx;
      case ZarAssetType.coin:
        return ZarAccountSystemRole.inventoryCoin;
      case ZarAssetType.silver:
        return ZarAccountSystemRole.inventorySilver;
      case ZarAssetType.jewelry:
        return ZarAccountSystemRole.inventoryJewelry;
      default:
        return ZarAccountSystemRole.inventoryGold;
    }
  }

  static String inventoryRoleForAssetKey(String assetKey) {
    final key = assetKey.trim();
    if (key.startsWith('currency:')) return ZarAccountSystemRole.inventoryFx;
    if (key.startsWith('coin:')) return ZarAccountSystemRole.inventoryCoin;
    if (key.startsWith('silver:')) return ZarAccountSystemRole.inventorySilver;
    if (key.startsWith('jewelry:')) return ZarAccountSystemRole.inventoryJewelry;
    return ZarAccountSystemRole.inventoryGold;
  }

  static bool isCoinKey(String key) => key.trim().startsWith('coin:');

  static bool isSilverKey(String key) => key.trim().startsWith('silver:');

  static bool isJewelryKey(String key) =>
      key.trim().startsWith(ZarAssetIdentity.jewelryPiecePrefix);

  static String coinCatalogId(ZarAssetIdentity asset) {
    if (asset.assetType != ZarAssetType.coin) {
      throw FormatException('هویت سکه نامعتبر است: ${asset.key}');
    }
    return asset.key.substring('coin:'.length).trim();
  }
}

/// Workspace coin-catalog membership for new canonical coin posts.
class ZarCoinCatalogRecord {
  const ZarCoinCatalogRecord({
    required this.id,
    required this.workspaceId,
    required this.archived,
    required this.pricingMethod,
    this.category = ZarCoinCategory.official,
    this.weightGrams,
    this.fineness,
  });

  factory ZarCoinCatalogRecord.fromType({
    required ZarCoinType type,
    required String workspaceId,
  }) => ZarCoinCatalogRecord(
    id: type.id,
    workspaceId: workspaceId,
    archived: type.archived,
    pricingMethod: type.defaultPricingMethod,
    category: type.category,
    weightGrams: type.defaultWeightGrams,
    fineness: type.defaultFineness,
  );

  final String id;
  final String workspaceId;
  final bool archived;
  final ZarCoinPricingMethod pricingMethod;
  final ZarCoinCategory category;
  final String? weightGrams;
  final String? fineness;
}

/// Catalog authority. Production paths attach a live workspace catalog.
/// Isolated historical C2 harnesses leave this unattached.
abstract class ZarCoinCatalogAuthority {
  ZarCoinCatalogRecord? lookup({
    required String workspaceId,
    required String catalogId,
  });
}

class ZarMemoryCoinCatalogAuthority implements ZarCoinCatalogAuthority {
  ZarMemoryCoinCatalogAuthority(this.records);

  final List<ZarCoinCatalogRecord> records;

  factory ZarMemoryCoinCatalogAuthority.fromTypes({
    required String workspaceId,
    required Iterable<ZarCoinType> types,
  }) => ZarMemoryCoinCatalogAuthority([
    for (final type in types)
      ZarCoinCatalogRecord.fromType(type: type, workspaceId: workspaceId),
  ]);

  @override
  ZarCoinCatalogRecord? lookup({
    required String workspaceId,
    required String catalogId,
  }) {
    final matches = [
      for (final row in records)
        if (row.workspaceId == workspaceId && row.id == catalogId) row,
    ];
    if (matches.length > 1) {
      throw FormatException(
        'هویت سکه در کاتالوگ این فضای کاری مبهم است: $catalogId',
      );
    }
    return matches.isEmpty ? null : matches.single;
  }
}

/// Reads the current workspace catalog on every lookup. Never snapshots at
/// construction time.
class ZarLiveCoinCatalogAuthority implements ZarCoinCatalogAuthority {
  ZarLiveCoinCatalogAuthority({
    required this.workspaceId,
    required this.loadTypes,
  });

  final String workspaceId;
  final Iterable<ZarCoinType> Function() loadTypes;

  @override
  ZarCoinCatalogRecord? lookup({
    required String workspaceId,
    required String catalogId,
  }) {
    if (workspaceId != this.workspaceId) {
      throw const FormatException(
        'مرجع کاتالوگ سکه متعلق به فضای کاری دیگری است.',
      );
    }
    late final Iterable<ZarCoinType> types;
    try {
      types = loadTypes();
    } catch (_) {
      throw const FormatException('مرجع کاتالوگ سکه در دسترس نیست.');
    }
    return ZarMemoryCoinCatalogAuthority.fromTypes(
      workspaceId: this.workspaceId,
      types: types,
    ).lookup(workspaceId: workspaceId, catalogId: catalogId);
  }
}

/// Explicit unavailable catalog for fail-closed production witnesses.
class ZarUnavailableCoinCatalogAuthority implements ZarCoinCatalogAuthority {
  const ZarUnavailableCoinCatalogAuthority();

  @override
  ZarCoinCatalogRecord? lookup({
    required String workspaceId,
    required String catalogId,
  }) {
    throw const FormatException('مرجع کاتالوگ سکه در دسترس نیست.');
  }
}

/// Isolated historical E1-C2 fixture compatibility only.
///
/// Production callers must attach a live or memory workspace catalog.
/// Arbitrary unattached catalog remains fail-closed.
class ZarIsolatedHistoricalC2CoinCatalogCompatibility
    implements ZarCoinCatalogAuthority {
  const ZarIsolatedHistoricalC2CoinCatalogCompatibility();

  @override
  ZarCoinCatalogRecord? lookup({
    required String workspaceId,
    required String catalogId,
  }) {
    throw const FormatException(
      'سازگاری تاریخی C2 کاتالوگ سکه را برای معامله جدید نمی‌خواند.',
    );
  }
}

abstract final class ZarCoinIdentityGate {
  static void requireStructural(ZarAssetIdentity asset) {
    if (asset.assetType != ZarAssetType.coin) return;
    final id = ZarInventoryAccounting.coinCatalogId(asset);
    if (id.isEmpty) {
      throw const FormatException('شناسه سکه الزامی است.');
    }
    if (id.contains('|') ||
        id.startsWith('gold:') ||
        id.startsWith('silver:') ||
        id.startsWith('currency:') ||
        id.startsWith('bar:') ||
        id.startsWith('bullion:')) {
      throw const FormatException(
        'هویت سکه باید شناسه کاتالوگ فضای کاری باشد و به طلا/نقره/ارز نگاشت نشود.',
      );
    }
  }

  static void requireCatalogForNewTrade({
    required ZarAssetIdentity asset,
    required String workspaceId,
    ZarCoinCatalogAuthority? catalog,
  }) {
    requireStructural(asset);
    if (asset.assetType != ZarAssetType.coin) return;
    if (catalog is ZarIsolatedHistoricalC2CoinCatalogCompatibility) {
      return;
    }
    if (catalog == null) {
      throw const FormatException(
        'مرجع کاتالوگ سکه برای معامله جدید الزامی است.',
      );
    }
    final id = ZarInventoryAccounting.coinCatalogId(asset);
    final row = catalog.lookup(workspaceId: workspaceId, catalogId: id);
    if (row == null) {
      throw FormatException('هویت سکه در کاتالوگ این فضای کاری نیست: $id');
    }
    if (row.workspaceId != workspaceId) {
      throw const FormatException('هویت سکه متعلق به فضای کاری دیگری است.');
    }
    if (row.archived) {
      throw const FormatException(
        'سکه بایگانی‌شده برای معامله جدید مجاز نیست.',
      );
    }
    if (row.pricingMethod == ZarCoinPricingMethod.perGram) {
      throw const FormatException(
        'معامله سکه گرمی پشتیبانی‌نشده است؛ فقط قطعه کاتالوگ‌شده با وزن و عیار مجاز است.',
      );
    }
    if (row.category == ZarCoinCategory.parsian) {
      if (row.pricingMethod != ZarCoinPricingMethod.perPiece) {
        throw const FormatException(
          'سکه پارسیان قطعه‌ای بدون هویت کاتالوگ، وزن و عیار ثابت مسدود است.',
        );
      }
      _requireParsianExactPositiveWeight(row.weightGrams);
      _requireParsianSupportedFineness(row.fineness);
    }
  }

  static void _requireParsianExactPositiveWeight(String? raw) {
    final weight = (raw ?? '').trim();
    if (weight.isEmpty) {
      throw const FormatException(
        'سکه پارسیان قطعه‌ای بدون هویت کاتالوگ، وزن و عیار ثابت مسدود است.',
      );
    }
    try {
      final parsed = ZarExactDecimal.parse(weight);
      if (parsed.unscaled <= BigInt.zero) {
        throw const FormatException(
          'وزن کاتالوگ سکه پارسیان باید مقدار اعشاری دقیق مثبت باشد.',
        );
      }
    } on FormatException {
      throw const FormatException(
        'وزن کاتالوگ سکه پارسیان باید مقدار اعشاری دقیق مثبت باشد.',
      );
    }
  }

  static void _requireParsianSupportedFineness(String? raw) {
    final fineness = (raw ?? '').trim();
    if (fineness.isEmpty) {
      throw const FormatException(
        'سکه پارسیان قطعه‌ای بدون هویت کاتالوگ، وزن و عیار ثابت مسدود است.',
      );
    }
    try {
      normalizeGoldFineness(fineness);
    } on FormatException {
      throw const FormatException(
        'عیار کاتالوگ سکه پارسیان باید عیار پشتیبانی‌شده بین ۱ تا ۱۰۰۰ باشد.',
      );
    }
  }
}

/// Fail-closed unique jewelry-piece identity.
abstract final class ZarJewelryIdentityGate {
  static void requireStructural(ZarAssetIdentity asset) {
    if (asset.assetType != ZarAssetType.jewelry) return;
    if (!asset.isJewelryPiece) {
      throw FormatException(
        'هویت جواهر باید jewelry:piece:<pieceId> باشد: ${asset.key}',
      );
    }
    ZarAssetIdentity.assertJewelryIdSegment(
      asset.jewelryPieceId ?? '',
      label: 'pieceId',
    );
  }
}

/// Fail-closed silver identity and explicit fineness confirmation.
abstract final class ZarSilverIdentityGate {
  static void requireStructural(ZarAssetIdentity asset) {
    if (asset.assetType != ZarAssetType.silver) return;
    final fineness = asset.key.startsWith('silver:')
        ? asset.key.substring('silver:'.length).trim()
        : '';
    if (fineness.isEmpty || fineness == 'unknown') {
      throw const FormatException(
        'عیار نقره برای ثبت الزامی است؛ پیش‌فرض پنهان مجاز نیست.',
      );
    }
    if (fineness.contains('|') ||
        fineness.startsWith('gold:') ||
        fineness.startsWith('coin:') ||
        fineness.startsWith('bar:') ||
        fineness.startsWith('bullion:') ||
        fineness.startsWith('sbar:') ||
        fineness.startsWith('sbullion:') ||
        fineness.startsWith('msilver:')) {
      throw const FormatException(
        'هویت نقره باید عیار فلز وزنی باشد و به طلا/سکه/شمش/مصنوعات نگاشت نشود.',
      );
    }
    ZarExactMoneyAndMetal.pureGoldGrams(weightGrams: '1', fineness: fineness);
  }

  static void requireConfirmedFineness({
    required ZarAssetIdentity asset,
    required bool confirmed,
  }) {
    requireStructural(asset);
    if (asset.assetType != ZarAssetType.silver) return;
    if (!confirmed) {
      throw const FormatException(
        'عیار نقره پیش‌پر شده باید پیش از ثبت صریحاً تأیید شود.',
      );
    }
  }

  static void requireExplicitFinenessInput(String? fineness) {
    final value = (fineness ?? '').trim();
    if (value.isEmpty || value == 'unknown') {
      throw const FormatException(
        'عیار نقره برای ثبت الزامی است؛ پیش‌فرض پنهان مجاز نیست.',
      );
    }
  }
}
