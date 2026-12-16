import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5-R3 — hydrate manufactured PocketBase snapshot into Dart ledger.
///
/// When [build/manufactured-b5/snapshots/A-D-full.json] is absent, skips
/// unless [ZAR_B5_REQUIRE_SYNC]=1 (then fails if marker missing).
void main() {
  test('hydrate A–D manufactured server snapshot into Dart ledger', () async {
    final path = 'build/manufactured-b5/snapshots/A-D-full.json';
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final file = File(path);
    if (!file.existsSync()) {
      if (require) {
        fail('A-D-full snapshot missing under REQUIRE_SYNC');
      }
      markTestSkipped('manufactured A–D snapshot not generated in this run');
      return;
    }
    final snap = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final ws = (snap['workspaceId'] as String?)?.trim() ?? '';
    expect(ws, isNotEmpty);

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
      store.accountBalanceToman(store.requireRole('inventory_gold').accountId),
      BigInt.from(232000000),
    );
    final gl = ZarManufacturedReports.goldInventoryGlReconciliation(store: store);
    expect(gl.matched, isTrue);
    expect(gl.manufacturedCarryingToman, BigInt.from(32000000));
    expect(gl.meltedCarryingToman, BigInt.from(200000000));

    final marker = File('build/manufactured-b5/hydrate-result.json');
    marker.parent.createSync(recursive: true);
    marker.writeAsStringSync(
      jsonEncode({
        'status': 'PASS',
        'scenario': 'A-D-full',
        'inventoryGold': '232000000',
        'manufacturedCarrying': '32000000',
      }),
    );
  });
}
