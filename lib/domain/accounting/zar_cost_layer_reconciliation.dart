import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';

/// Result of comparing a scope's owned quantity with the mutable WAC layer.
///
/// Carrying is disclosed only when that quantity matches the layer and
/// rejected, conflict, or missing-status effects have not contaminated it.
/// A mismatched or contaminated layer never lends its carrying amount to a
/// different scoped quantity.
class ZarCostReconciliation {
  const ZarCostReconciliation({
    required this.scopedQuantity,
    required this.carryingCostToman,
    required this.quantityMatched,
    required this.contaminated,
    required this.hasProvisional,
    required this.confirmedComplete,
  });

  final String scopedQuantity;
  final BigInt? carryingCostToman;
  final bool quantityMatched;
  final bool contaminated;
  final bool hasProvisional;
  final bool confirmedComplete;
}

/// Single owned-quantity vs WAC-layer invariant for sale posting and cost reads.
abstract final class ZarCostLayerReconciliation {
  static String ownedWorkspaceQuantity({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity identity,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    String? cashboxId,
  }) {
    if (cashboxId != null) {
      return store.cashboxQuantity(
        cashboxId: cashboxId,
        identity: identity,
        ownershipFilter: ZarOwnershipKind.owned,
        scope: scope,
      );
    }
    var sum = ZarExactDecimal.parse('0');
    final boxes = <String>{
      for (final m in store.movements.values)
        if (m.cashboxId.isNotEmpty) m.cashboxId,
    };
    for (final role in store.accounts.values) {
      final systemRole = role.systemRole;
      if (systemRole != null &&
          systemRole.startsWith(ZarAccountSystemRole.cashboxPrefix)) {
        boxes.add(systemRole.substring(ZarAccountSystemRole.cashboxPrefix.length));
      }
    }
    for (final box in boxes) {
      final q = store.cashboxQuantity(
        cashboxId: box,
        identity: identity,
        ownershipFilter: ZarOwnershipKind.owned,
        scope: scope,
      );
      sum = sum.add(ZarExactDecimal.parseSigned(q));
    }
    return sum.toString();
  }

  /// Exact decimal equality. Shared by the sale gate and cost reads.
  static bool quantitiesMatch(String ownedQuantity, String layerRemaining) {
    return ZarExactDecimal.parse(ownedQuantity).toString() ==
        ZarExactDecimal.parse(layerRemaining).toString();
  }

  /// Workspace-wide reconciliation. A cashbox id does not partition cost:
  /// carrying stays null (no cashbox-historical policy).
  static ZarCostReconciliation reconcile({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
    required ZarAccountingEffectScope scope,
    String? cashboxId,
  }) {
    final scoped = ownedWorkspaceQuantity(
      store: store,
      identity: asset,
      scope: scope,
      cashboxId: cashboxId,
    );
    if (cashboxId != null) {
      return ZarCostReconciliation(
        scopedQuantity: scoped,
        carryingCostToman: null,
        quantityMatched: false,
        contaminated: false,
        hasProvisional: false,
        confirmedComplete: false,
      );
    }

    final history = _historyFlags(store, asset.key);
    final layer = store.costLayerForAsset(asset.key);
    if (layer == null) {
      return _withoutActiveLayer(
        store: store,
        asset: asset,
        scope: scope,
        scoped: scoped,
        history: history,
      );
    }

    final provisional = history.provisional;
    final contaminated = history.contaminated;
    final matched = quantitiesMatch(scoped, layer.remainingQuantity);
    final BigInt? carrying = (!contaminated &&
            matched &&
            !(scope == ZarAccountingEffectScope.confirmed && provisional))
        ? layer.carryingCostToman
        : null;
    return ZarCostReconciliation(
      scopedQuantity: scoped,
      carryingCostToman: carrying,
      quantityMatched: matched && !contaminated,
      contaminated: contaminated,
      hasProvisional: provisional,
      confirmedComplete:
          scope == ZarAccountingEffectScope.confirmed && carrying != null,
    );
  }

  /// No positive layer. A clean depleted layer discloses zero carrying only
  /// when owned quantity, layer quantity, and carrying are all zero and the
  /// asset history is usable. Missing layers and leftover carrying stay
  /// undisclosed. Contamination is still detected from asset history.
  static ZarCostReconciliation _withoutActiveLayer({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
    required ZarAccountingEffectScope scope,
    required String scoped,
    required ({bool provisional, bool contaminated}) history,
  }) {
    final depleted = store.costLayers.values
        .where((layer) => layer.assetIdentityKey == asset.key)
        .toList(growable: false);
    final single = depleted.length == 1 ? depleted.single : null;
    final cleanZero = single != null &&
        quantitiesMatch(single.remainingQuantity, '0') &&
        quantitiesMatch(scoped, '0') &&
        single.carryingCostToman == BigInt.zero &&
        !history.contaminated;
    final disclose = cleanZero &&
        !(scope == ZarAccountingEffectScope.confirmed && history.provisional);
    return ZarCostReconciliation(
      scopedQuantity: scoped,
      carryingCostToman: disclose ? BigInt.zero : null,
      quantityMatched: cleanZero,
      contaminated: history.contaminated,
      hasProvisional: history.provisional,
      confirmedComplete: scope == ZarAccountingEffectScope.confirmed &&
          disclose,
    );
  }

  static ({bool provisional, bool contaminated}) _historyFlags(
    ZarAccountingLedgerStore store,
    String assetIdentityKey,
  ) {
    var provisional = false;
    var rejected = false;
    var conflict = false;
    var missing = false;
    for (final eventId in _assetEffectEventIds(store, assetIdentityKey)) {
      final status = store.eventSyncStatus[eventId];
      if (status == null) {
        missing = true;
      } else if (status == ZarAccountingLedgerStore.syncProvisional) {
        provisional = true;
      } else if (status == ZarAccountingLedgerStore.syncRejected) {
        rejected = true;
      } else if (status == ZarAccountingLedgerStore.syncConflict) {
        conflict = true;
      } else if (status != ZarAccountingLedgerStore.syncAcknowledged) {
        missing = true;
      }
    }
    return (
      provisional: provisional,
      contaminated: rejected || conflict || missing,
    );
  }

  static Set<String> _assetEffectEventIds(
    ZarAccountingLedgerStore store,
    String assetIdentityKey,
  ) {
    final ids = <String>{};
    for (final movement in store.movements.values) {
      if (movement.workspaceId != store.workspaceId) continue;
      if (movement.assetIdentity.key != assetIdentityKey) continue;
      if (movement.ownership != ZarOwnershipKind.owned) continue;
      ids.add(movement.eventId);
    }
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey != assetIdentityKey) continue;
      ids.add(layer.acquisitionEventId);
    }
    return ids;
  }
}
