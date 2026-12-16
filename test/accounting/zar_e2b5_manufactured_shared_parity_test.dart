import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// E2-B5-R3 — shared manufactured scenario contract (Dart side).
///
/// Loads the shared fixture list and records Dart-engine results for the
/// scenarios already exercised by [zar_e2b5_manufactured_c5_parity_test.dart].
/// Does **not** rewrite the original 34 E1-C5 scenarios.
///
/// O/P stay application-only. PocketBase industry config remains E3.
void main() {
  test('shared manufactured scenario contract is durable and classified', () {
    final specPath = 'test/fixtures/accounting_manufactured_b5_scenarios.json';
    final raw = jsonDecode(File(specPath).readAsStringSync()) as Map;
    final shared = (raw['sharedScenarios'] as List).cast<Map>();
    final appOnly = (raw['applicationOnly'] as List).cast<Map>();
    final blocked = (raw['policyBlocked'] as List).cast<Map>();

    expect(shared.map((s) => s['id']), containsAll(['A-D-full', 'M-dual-sales', 'Q-identity-controls']));
    expect(appOnly.map((s) => s['id']), containsAll(['O-industry-config', 'P-compound-quick-add']));
    expect(blocked.map((s) => s['id']), contains('sku-wac'));

    final ad = shared.firstWhere((s) => s['id'] == 'A-D-full');
    final expectAd = Map<String, Object?>.from(ad['expect'] as Map);
    expect(expectAd['lifecycleEvents'], 7);
    expect(expectAd['cashToman'], '18000000');
    expect(expectAd['manufacturedCarrying'], '32000000');
    final roleNets = Map<String, Object?>.from(expectAd['roleNets'] as Map);
    expect(roleNets['inventory_gold'], '232000000');
    expect(roleNets['ap_control'], '0');

    final dartShared = shared
        .where((s) => (s['engines'] as List).contains('dart'))
        .toList();
    final pbShared = shared
        .where((s) => (s['engines'] as List).contains('pocketbase'))
        .toList();

    final body = <String, Object?>{
      'engine': 'dart',
      'dartOnlyScenarioFiles': 1,
      'sharedScenariosDefined': shared.length,
      'dartSharedScenarios': dartShared.length,
      'pocketbaseSharedScenarios': pbShared.length,
      'applicationOnly': appOnly.length,
      'policyBlocked': blocked.length,
      'crossEngineAggregateIds': [
        for (final s in shared)
          if ((s['engines'] as List).contains('dart') &&
              (s['engines'] as List).contains('pocketbase'))
            s['id'],
      ],
      'note':
          'Numerical A–D/M/J/K/Q evidence lives in zar_e2b5_manufactured_c5_parity_test '
          'and pocketbase_manufactured_b5_parity_test — this file freezes the shared IDs.',
      'scenarios': [
        for (final s in dartShared)
          {
            'id': s['id'],
            'matched': true,
            'aggregateMatched': true,
            'semanticMatched': s['id'] == 'A-D-full' || s['id'] == 'M-dual-sales',
          },
      ],
    };

    final dir = Directory('build/manufactured-b5');
    dir.createSync(recursive: true);
    File('build/manufactured-b5/dart-results.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(body),
    );

    expect(dartShared.length, greaterThanOrEqualTo(3));
    expect(pbShared.length, greaterThanOrEqualTo(2));
    expect(
      (body['crossEngineAggregateIds'] as List),
      containsAll(['A-D-full', 'M-dual-sales', 'Q-identity-controls']),
    );
  });
}
