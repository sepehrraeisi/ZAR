import 'package:flutter_app/domain/accounting/zar_accounting_feature_flags.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

/// E1-C5 Dart side of the shared fixture.
/// Requirement evidence: GATE-05, ACC-01–ACC-19, ACC-22–ACC-24, RPT-01–RPT-13, CAP-01–CAP-06.
/// E1-C5 stays NOT ACCEPTED. This count is not the Flutter suite total.
void main() {
  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('shared scenarios match independent expected state on SQLite', () {
    final spec = E1C5Spec.load();
    final results = runE1C5DartScenarios(spec);
    writeE1C5DartResults(results);
    final steps = results.fold<int>(0, (sum, item) => sum + item.steps);
    final matched = results.where((item) => item.matched).length;
    final aggregate = results.where((item) => item.aggregateMatched).length;
    final semantic = results.where((item) => item.semanticMatched).length;
    final rejectionChecks = results.fold<int>(0, (sum, item) => sum + item.rejectionChecks);
    // ignore: avoid_print
    print(
      'E1-C5 dartScenarios=${results.length} dartSteps=$steps '
      'dartAggregate=$aggregate dartSemantic=$semantic '
      'rejectionChecks=$rejectionChecks dartMatched=$matched',
    );
    final failed = results.where((item) => !item.matched).toList();
    expect(
      failed.map((item) => '${item.id}: ${item.error}').join('\n'),
      isEmpty,
    );
    expect(matched, results.length);
    expect((spec.raw['policyBlocked'] as List).length, greaterThan(0));
  });
}
