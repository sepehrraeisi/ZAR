import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/features/inventory/zar_cashbox_picker_field.dart';

/// Documents the workspace-switch seed rule: never invent `cashbox-main` when
/// the target workspace already has tills (global PK collision).
void main() {
  final chenaran = [
    ZarCashbox(
      id: 'cboxws25716main01',
      name: 'صندوق اصلی',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    ZarCashbox(
      id: 'cashbox-branch-qa',
      name: 'شعبه QA',
      createdAt: DateTime.utc(2026, 1, 2),
      updatedAt: DateTime.utc(2026, 1, 2),
    ),
  ];

  test('active tills from switched workspace do not need legacy main seed', () {
    final prior = chenaran.map((row) => row.id).toSet();
    final seedsToPush = <String>[];
    for (final seed in zarInitialCashboxes()) {
      if (prior.contains(seed.id)) continue;
      if (seed.id == zarDefaultCashboxId && prior.isNotEmpty) continue;
      seedsToPush.add(seed.id);
    }
    expect(seedsToPush, isEmpty);
    expect(zarActiveCashboxes(chenaran), hasLength(2));
  });

  test('empty workspace still wants a main till seed', () {
    final prior = <String>{};
    var wantsSeed = false;
    for (final seed in zarInitialCashboxes()) {
      if (prior.contains(seed.id)) continue;
      if (seed.id == zarDefaultCashboxId && prior.isNotEmpty) continue;
      wantsSeed = true;
    }
    expect(wantsSeed, isTrue);
  });
}
