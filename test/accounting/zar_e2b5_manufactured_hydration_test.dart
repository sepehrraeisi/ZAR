import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5 final — hydrate manufactured PocketBase snapshots into Dart ledger.
///
/// Snapshots are produced by disposable PocketBase in the Flutter CI job
/// (`pocketbase_manufactured_b5_parity_test.py`). Under
/// [ZAR_B5_REQUIRE_SYNC]=1 the files are mandatory — no stale committed
/// fixtures and no skip-to-green.
void main() {
  Future<ZarPersistentAccountingRepository> hydrate(
    String path,
  ) async {
    final file = File(path);
    final snap = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final ws = (snap['workspaceId'] as String?)?.trim() ?? '';
    expect(ws, isNotEmpty, reason: '$path missing workspaceId');

    final dir = await Directory.systemTemp.createTemp('e2b5-hydrate-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final db = await ZarAccountingSqlite.openUnifiedFile(
      '${dir.path}${Platform.pathSeparator}acct.sqlite',
    );
    addTearDown(db.closeAsync);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'hydrate');
    db.applyServerAccountingSnapshot(snap, workspaceId: ws);
    repo.rehydrateFromSqlite();
    return repo;
  }

  void requireOrSkip(String path, String label) {
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final file = File(path);
    if (!file.existsSync()) {
      if (require) {
        fail('$label snapshot missing under REQUIRE_SYNC: $path');
      }
      markTestSkipped('$label snapshot not generated in this run');
    }
  }

  test('hydrate A–D manufactured server snapshot into Dart ledger', () async {
    const path = 'build/manufactured-b5/snapshots/A-D-full.json';
    requireOrSkip(path, 'A-D-full');
    if (!File(path).existsSync()) return;

    final repo = await hydrate(path);
    final store = repo.memoryStore;
    expect(
      store.costLayerForAsset('mgold:piece:pA')!.carryingCostToman,
      BigInt.from(12800000),
    );
    expect(
      store.costLayerForAsset('mgold:piece:pB')!.carryingCostToman,
      BigInt.from(19200000),
    );
    expect(
      store.costLayerForAsset('mgold:piece:pA')!.method,
      'specific_identification',
    );
    expect(
      store.costLayerForAsset('mgold:piece:pB')!.method,
      'specific_identification',
    );
    expect(
      store.accountBalanceToman(store.requireRole('inventory_gold').accountId),
      BigInt.from(232000000),
    );
    expect(
      store.accountBalanceToman(store.requireRole('ap_control').accountId),
      BigInt.zero,
    );
    expect(
      store.accountBalanceToman(store.requireRole('supplier_advances').accountId),
      BigInt.zero,
    );
    final gl = ZarManufacturedReports.goldInventoryGlReconciliation(store: store);
    expect(gl.matched, isTrue);
    expect(gl.manufacturedCarryingToman, BigInt.from(32000000));
    expect(gl.meltedCarryingToman, BigInt.from(200000000));

    final events = store.events.values.toList();
    expect(events, isNotEmpty);
    expect(store.journals.values, isNotEmpty);
    expect(store.movements.values, isNotEmpty);
    expect(store.obligations.values, isNotEmpty);
    expect(store.obligationFulfilments, isNotEmpty);
    expect(store.costLayers.values, isNotEmpty);

    final marker = File('build/manufactured-b5/hydrate-result.json');
    marker.parent.createSync(recursive: true);
    marker.writeAsStringSync(
      jsonEncode({
        'status': 'PASS',
        'scenario': 'A-D-full',
        'inventoryGold': '232000000',
        'manufacturedCarrying': '32000000',
        'events': events.length,
        'journals': store.journals.length,
        'movements': store.movements.length,
        'obligations': store.obligations.length,
        'fulfilments': store.obligationFulfilments.length,
        'layers': store.costLayers.length,
      }),
    );
  });

  test('hydrate M dual-sales manufactured server snapshot into Dart ledger',
      () async {
    const path = 'build/manufactured-b5/snapshots/M-dual-sales.json';
    requireOrSkip(path, 'M-dual-sales');
    if (!File(path).existsSync()) return;

    final repo = await hydrate(path);
    final store = repo.memoryStore;
    final gl = ZarManufacturedReports.goldInventoryGlReconciliation(store: store);
    expect(gl.manufacturedCarryingToman, BigInt.zero);
    expect(gl.meltedCarryingToman, BigInt.from(200000000));
    expect(
      store.accountBalanceToman(store.requireRole('inventory_gold').accountId),
      BigInt.from(200000000),
    );
    final pnl = ZarAccountingReports(store).profitAndLoss();
    expect(pnl.revenue, BigInt.from(35000000));
    expect(pnl.cogs, BigInt.from(32000000));
    expect(pnl.grossProfit, BigInt.from(3000000));

    final marker = File('build/manufactured-b5/hydrate-m-result.json');
    marker.parent.createSync(recursive: true);
    marker.writeAsStringSync(
      jsonEncode({
        'status': 'PASS',
        'scenario': 'M-dual-sales',
        'revenue': '35000000',
        'cogs': '32000000',
        'grossProfit': '3000000',
        'inventoryGold': '200000000',
        'manufacturedCarrying': '0',
      }),
    );
  });
}
