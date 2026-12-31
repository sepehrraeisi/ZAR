import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_cash_projection_models.dart';

/// Builds domain [ZarCashProjection] from canonical movements.
///
/// Physical cashbox balances include all ownership kinds. Owned vs custody
/// breakdown is available via [projectBreakdown] so UI can show one till with
/// clear composition (not a second inventory screen).
class ZarCanonicalCashProjector {
  const ZarCanonicalCashProjector();

  ZarCashProjection project({
    required ZarAccountingLedgerStore store,
    String? cashboxId,
    ZarOwnershipKind? ownershipFilter,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final totals = <String, ZarExactDecimal>{};
    final assetByKey = <String, ZarAssetAmount>{};

    for (final m in store.movements.values) {
      if (cashboxId != null && m.cashboxId != cashboxId) continue;
      if (ownershipFilter != null && m.ownership != ownershipFilter) continue;
      if (!store.includesEvent(m.eventId, scope)) continue;
      // Manufactured piece inventory is projected via ZarManufacturedReports —
      // do not collapse it into the melted legacy cash amount shape.
      if (m.assetIdentity.isManufacturedGold) continue;
      final key = m.assetIdentity.key;
      final delta = ZarExactDecimal.parseSigned(m.quantityDelta);
      totals[key] = (totals[key] ?? ZarExactDecimal.parse('0')).add(delta);
      assetByKey.putIfAbsent(key, () => _toLegacyAsset(store, m.assetIdentity));
    }

    final balances = <ZarCashBalance>[];
    for (final entry in totals.entries) {
      if (entry.value.unscaled == BigInt.zero) continue;
      final bal = ZarCashBalance(assetByKey[entry.key]!);
      bal.quantity = entry.value.toString();
      balances.add(bal);
    }
    balances.sort((a, b) => a.key.compareTo(b.key));
    return ZarCashProjection(balances, const []);
  }

  /// Physical total + owned + third-party custody per asset key.
  ZarCanonicalCashBreakdown projectBreakdown({
    required ZarAccountingLedgerStore store,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final physical = <String, ZarExactDecimal>{};
    final owned = <String, ZarExactDecimal>{};
    final custody = <String, ZarExactDecimal>{};
    final assetByKey = <String, ZarAssetIdentity>{};

    for (final m in store.movements.values) {
      if (cashboxId != null && m.cashboxId != cashboxId) continue;
      if (!store.includesEvent(m.eventId, scope)) continue;
      final key = m.assetIdentity.key;
      final delta = ZarExactDecimal.parseSigned(m.quantityDelta);
      physical[key] = (physical[key] ?? ZarExactDecimal.parse('0')).add(delta);
      assetByKey[key] = m.assetIdentity;
      if (m.ownership == ZarOwnershipKind.owned) {
        owned[key] = (owned[key] ?? ZarExactDecimal.parse('0')).add(delta);
      } else {
        custody[key] = (custody[key] ?? ZarExactDecimal.parse('0')).add(delta);
      }
    }

    final rows = <ZarCanonicalCashBreakdownRow>[];
    final keys = {...physical.keys, ...owned.keys, ...custody.keys};
    for (final key in keys) {
      final p = physical[key] ?? ZarExactDecimal.parse('0');
      final o = owned[key] ?? ZarExactDecimal.parse('0');
      final c = custody[key] ?? ZarExactDecimal.parse('0');
      if (p.unscaled == BigInt.zero &&
          o.unscaled == BigInt.zero &&
          c.unscaled == BigInt.zero) {
        continue;
      }
      rows.add(
        ZarCanonicalCashBreakdownRow(
          assetIdentity: assetByKey[key]!,
          physicalQuantity: p.toString(),
          ownedQuantity: o.toString(),
          custodyQuantity: c.toString(),
        ),
      );
    }
    rows.sort(
      (a, b) => a.assetIdentity.key.compareTo(b.assetIdentity.key),
    );
    return ZarCanonicalCashBreakdown(rows);
  }

  ZarAssetAmount _toLegacyAsset(
    ZarAccountingLedgerStore store,
    ZarAssetIdentity id,
  ) {
    switch (id.assetType) {
      case ZarAssetType.currency:
        final code = id.key.substring('currency:'.length);
        return ZarCurrencyAssetAmount(
          ZarCurrencyAmount(
            code: code,
            minorUnits: 1,
            minorUnitScale: code == 'TOMAN' ? 0 : 2,
          ),
        );
      case ZarAssetType.gold:
        final fineness = id.key.substring('gold:'.length);
        return ZarGoldAssetAmount(
          ZarGoldQuantity(
            decimal: '1',
            unit: ZarGoldUnit.gram,
            purity: fineness == 'unknown' ? null : fineness,
          ),
        );
      case ZarAssetType.manufacturedGold:
        throw const FormatException(
          'طلای ساخته‌شده در پروژکتور صندوق یکپارچه پشتیبانی نشده.',
        );
      case ZarAssetType.silver:
        final fineness = id.key.substring('silver:'.length);
        return ZarSilverAssetAmount(
          ZarSilverQuantity(
            decimal: '1',
            unit: ZarGoldUnit.gram,
            purity: fineness,
          ),
        );
      case ZarAssetType.coin:
        final catalogId = id.key.substring('coin:'.length).trim();
        return ZarCoinBundleAmount([
          ZarCoinLine(
            id: 'cash-$catalogId',
            coinTypeId: catalogId,
            coinTypeNameSnapshot: catalogId,
            quantity: 1,
          ),
        ]);
      case ZarAssetType.jewelry:
        final pieceId = id.key.substring('jewelry:piece:'.length).trim();
        final catalog = store.jewelryCatalog.lookup(pieceId);
        if (catalog == null) {
          throw FormatException(
            'ویژگی اثبات‌شده قطعه جواهر در کاتالوگ موجود نیست: $pieceId',
          );
        }
        return ZarJewelryAssetAmount(
          ZarJewelryQuantity(
            pieceId: pieceId.isEmpty ? catalog.pieceId : pieceId,
            metalNetGrams: catalog.metalNetGrams,
            stoneCarats: catalog.stoneCarats,
            metalFineness: catalog.metalFineness,
          ),
        );
    }
  }
}

class ZarCanonicalCashBreakdown {
  const ZarCanonicalCashBreakdown(this.rows);
  final List<ZarCanonicalCashBreakdownRow> rows;
}

class ZarCanonicalCashBreakdownRow {
  const ZarCanonicalCashBreakdownRow({
    required this.assetIdentity,
    required this.physicalQuantity,
    required this.ownedQuantity,
    required this.custodyQuantity,
  });

  final ZarAssetIdentity assetIdentity;
  final String physicalQuantity;
  final String ownedQuantity;
  final String custodyQuantity;
}
