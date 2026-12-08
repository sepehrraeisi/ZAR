import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_cash_projector.dart';
import 'package:flutter_app/data/local/zar_local_database.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/zar_domain_backup_codec.dart';
import 'package:flutter_app/domain/zar_cash_entry.dart';
import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

void main() {
  final at = DateTime.utc(2026, 10, 2);

  test('legacy cash JSON without cashboxId decodes to default cashbox', () {
    final entry = ZarCashEntry.fromMap({
      'id': 'c1',
      'businessId': 'b',
      'kind': 'contribution',
      'direction': 'receive',
      'amount': {
        'assetType': 'currency',
        'currency': {'code': 'TOMAN', 'minorUnits': 100, 'minorUnitScale': 0},
      },
      'occurredAt': '2026-10-02T00:00:00.000Z',
      'note': 'legacy',
    });
    expect(entry.cashboxId, zarDefaultCashboxId);
  });

  test('ensureReady seeds main cashbox without overwriting renamed rows', () async {
    final db = ZarLocalDatabase(NativeDatabase.memory());
    final repo = ZarLocalRepository(db);
    await repo.ensureReady();
    final renamed = zarInitialCashboxes(now: at).single.copyWith(name: 'شعبه تهران');
    await repo.saveCashbox(renamed);
    await repo.ensureReady();
    final rows = await repo.loadCashboxes(includeArchived: true);
    expect(rows.singleWhere((c) => c.id == zarDefaultCashboxId).name, 'شعبه تهران');
    await db.close();
  });

  test('projector keys stay per cashbox', () {
    final amount = ZarCurrencyAssetAmount(
      ZarCurrencyAmount(code: 'TOMAN', minorUnits: 100, minorUnitScale: 0),
    );
    final main = entry('m1', 'cashbox-main', amount);
    final branch = entry('b1', 'branch', amount);
    final projector = const ZarCashProjector();
    final branchBal = projector.project(
      entries: [main, branch],
      settlements: const [],
      cashboxId: 'branch',
    );
    expect(branchBal.balances.single.quantity, '100');
    final extra = entry('b2', 'branch', amount);
    final total = projector.project(
      entries: [main, branch, extra],
      settlements: const [],
    );
    expect(total.balances.single.quantity, '300');
  });

  test('cashbox display helpers resolve and format attribution', () {
    final cashboxes = [
      zarInitialCashboxes(now: at).single,
      ZarCashbox(
        id: 'branch-isf',
        name: 'اصفهان',
        createdAt: at,
        updatedAt: at,
      ),
    ];
    expect(
      zarResolveCashboxName('branch-isf', cashboxes),
      'اصفهان',
    );
    expect(
      zarCashboxAttributionLabel('تهران'),
      'از صندوق تهران',
    );
    expect(
      zarCashboxAttributionForId('branch-isf', cashboxes),
      'از صندوق اصفهان',
    );
    expect(zarCashboxAttributionForId(null, cashboxes), isNull);
  });

  test('projected lines carry cashboxId for journal labels', () {
    final amount = ZarCurrencyAssetAmount(
      ZarCurrencyAmount(code: 'TOMAN', minorUnits: 50, minorUnitScale: 0),
    );
    final projector = const ZarCashProjector();
    final lines = projector
        .project(
          entries: [entry('c1', 'branch-a', amount)],
          settlements: const [],
        )
        .lines;
    expect(lines.single.cashboxId, 'branch-a');
  });

  test('backup v9 round-trips cashboxes and cashboxId', () {
    final codec = const ZarDomainBackupCodec();
    final cashbox = zarInitialCashboxes(now: at).single;
    final entry = ZarCashEntry(
      id: 'c1',
      businessId: 'b',
      cashboxId: cashbox.id,
      kind: ZarCashEntryKind.contribution,
      direction: ZarSettlementDirection.receive,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'TOMAN', minorUnits: 50, minorUnitScale: 0),
      ),
      occurredAt: at,
      note: 'seed',
    );
    final bundle = ZarDomainBackupBundle(
      businessId: 'b',
      generatedAt: at,
      people: const [],
      deals: const [],
      settlements: const [],
      coinTypes: const [],
      currencyTypes: const [],
      cashboxes: [cashbox],
      cashEntries: [entry],
    );
    final decoded = codec.decodeJson(codec.encodeJson(bundle));
    expect(decoded.exportVersion, 11);
    expect(decoded.cashboxes.single.id, cashbox.id);
    expect(decoded.cashEntries.single.cashboxId, cashbox.id);
  });
}

ZarCashEntry entry(
  String id,
  String cashboxId,
  ZarAssetAmount amount, {
  ZarCashEntryKind kind = ZarCashEntryKind.contribution,
}) => ZarCashEntry(
  id: id,
  businessId: 'b',
  cashboxId: cashboxId,
  kind: kind,
  direction: ZarSettlementDirection.receive,
  amount: amount,
  occurredAt: DateTime.utc(2026, 10, 2),
  note: 'test',
);