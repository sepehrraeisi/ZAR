import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting_feature_flags.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

/// Hydrates real PocketBase snapshots into the Dart reporting engine.
/// Missing files fail when ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1.
/// E1-C5 stays NOT ACCEPTED.
void main() {
  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('authoritative snapshots reproduce the independent expectations', () async {
    final require =
        Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1';
    final dir = Directory('build/e1-c5/snapshots');
    if (!dir.existsSync()) {
      if (require) {
        fail('PocketBase snapshots were not executed');
      }
      markTestSkipped(
        'PocketBase snapshot directory not produced in this invocation',
      );
    }
    final spec = E1C5Spec.load();
    var hydrated = 0;
    var exactSemantic = 0;
    for (final scenario in spec.scenarios) {
      final id = scenario['id']! as String;
      final file = File('build/e1-c5/snapshots/$id.json');
      if (!file.existsSync()) {
        if (require) {
          fail('missing PocketBase snapshot for $id');
        }
        continue;
      }
      final snap = Map<String, Object?>.from(
        jsonDecode(file.readAsStringSync()) as Map,
      );
      final workspaceId = snap['workspaceId']! as String;
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      try {
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: workspaceId,
          enqueueOutbox: false,
        );
        repo.bootstrapLab(
          cashboxIds: const ['cashbox-a', 'cashbox-b'],
          actorId: 'hydrate-c5',
        );
        db.applyServerAccountingSnapshot(snap, workspaceId: workspaceId);
        repo.rehydrateFromSqlite();
        final expected =
            Map<String, Object?>.from(scenario['expect']! as Map);
        final actual = projectE1C5(repo.memoryStore, expected);
        expect(
          jsonEncode(actual),
          jsonEncode(expectedE1C5(expected)),
          reason: id,
        );
        expect(reportsE1C5(repo.memoryStore, expected), isNull, reason: id);
        final semantic = e1c5SemanticDocument(
          repo.memoryStore,
          db,
          workspaceId,
        );
        expect(
          e1c5SemanticInvariant(semantic, scenario),
          isNull,
          reason: id,
        );
        final serverSemanticFile = File('build/e1-c5/semantics/$id.json');
        if (serverSemanticFile.existsSync()) {
          final serverSemantic = Map<String, Object?>.from(
            jsonDecode(serverSemanticFile.readAsStringSync()) as Map,
          );
          expect(
            jsonEncode(semantic),
            jsonEncode(serverSemantic),
            reason: 'hydration semantic document mismatch for $id',
          );
          exactSemantic += 1;
        } else if (require) {
          fail('missing PocketBase semantic document for $id');
        }
      } finally {
        db.close();
      }
      hydrated += 1;
    }
    // ignore: avoid_print
    print(
      'E1-C5 hydratedSnapshots=$hydrated '
      'exactHydrationSemanticMatches=$exactSemantic',
    );
    if (require) {
      expect(hydrated, spec.scenarios.length);
      expect(exactSemantic, spec.scenarios.length);
    }
  });
}
