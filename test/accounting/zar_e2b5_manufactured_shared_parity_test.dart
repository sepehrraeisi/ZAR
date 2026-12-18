import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'e2b5_manufactured_parity_support.dart';

/// E2-B5 final — shared manufactured scenario contract (Dart side).
///
/// Runs the real posting engine, derives aggregate/semantic match flags from
/// observed comparisons against independent fixture expects, and writes
/// `build/manufactured-b5/dart-results.json` for PocketBase cross-compare.
///
/// O/P stay application-only. PocketBase industry config remains E3.
void main() {
  test('shared manufactured scenarios produce observed aggregate+semantic matches',
      () {
    final specPath = 'test/fixtures/accounting_manufactured_b5_scenarios.json';
    final raw = Map<String, Object?>.from(
      jsonDecode(File(specPath).readAsStringSync()) as Map,
    );
    final shared = (raw['sharedScenarios'] as List).cast<Map>();
    final appOnly = (raw['applicationOnly'] as List).cast<Map>();
    final blocked = (raw['policyBlocked'] as List).cast<Map>();

    expect(
      shared.map((s) => s['id']),
      containsAll([
        'A-D-full',
        'M-dual-sales',
        'E-weight-labour',
        'F-fixed-labour',
        'G-percent-labour',
        'H-discount-tax-preview',
        'I-sid-unequal',
        'J-full-return',
        'K-partial-return',
        'L-cancel',
        'L-unpaid-return',
        'L-paid-return',
        'Q-identity-controls',
      ]),
    );
    expect(
      appOnly.map((s) => s['id']),
      containsAll(['O-industry-config', 'P-compound-quick-add']),
    );
    expect(blocked.map((s) => s['id']), contains('sku-wac'));

    final results = runE2B5ManufacturedDartScenarios(raw);
    writeE2B5ManufacturedDartResults(
      results,
      fixtureMeta: {
        'applicationOnly': appOnly.length,
        'policyBlocked': blocked.length,
      },
    );

    final failures = [
      for (final r in results)
        if (!r.matched) '${r.id}: ${r.error}',
    ];
    expect(failures, isEmpty, reason: failures.join('\n'));

    final aggregate = results.where((r) => r.aggregateMatched).length;
    final semantic = results.where((r) => r.semanticMatched).length;
    expect(aggregate, results.length);
    expect(semantic, results.length);
    expect(results.length, greaterThanOrEqualTo(13));

    final body = jsonDecode(
      File('build/manufactured-b5/dart-results.json').readAsStringSync(),
    ) as Map;
    expect(body['semanticComparisons'], semantic);
    expect(body['aggregateComparisons'], aggregate);
    for (final rawScenario in body['scenarios'] as List) {
      final s = Map<String, Object?>.from(rawScenario as Map);
      expect(s['matched'], isTrue, reason: '${s['id']} matched declared');
      expect(s['aggregateMatched'], isTrue);
      expect(s['semanticMatched'], isTrue);
      expect(s['semantic'], isA<Map>());
      expect((s['semantic'] as Map).isNotEmpty, isTrue);
    }
  });
}
