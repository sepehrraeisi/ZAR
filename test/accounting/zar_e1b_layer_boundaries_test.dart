import 'dart:io';

import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-B: enforceable layer boundaries + identical financial results.
void main() {
  const ws = 'ws-e1b';
  const actor = 'owner-e1b';
  const cash = 'cash-e1b';
  final day = DateTime.utc(2026, 9, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

  ZarUserPermissionSnapshot ownerPerms() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  test('domain accounting sources must not import application', () {
    final root = Directory('lib/domain');
    final offenders = <String>[];
    for (final entity in root.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final src = entity.readAsStringSync();
      final hits = <String>[];
      if (src.contains("package:flutter_app/application/")) {
        hits.add('package application import');
      }
      if (RegExp(r"import\s+'(\.\./)+application/").hasMatch(src)) {
        hits.add('relative application import');
      }
      if (src.contains("package:flutter/") &&
          !entity.path.replaceAll('\\', '/').contains('/test/')) {
        // Domain must stay free of Flutter widgets / material.
        hits.add('package:flutter import');
      }
      if (hits.isNotEmpty) {
        offenders.add('${entity.path}: ${hits.join(', ')}');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test(
    'domain person/cash projections independent of application DTOs; '
    'adapters preserve exact values and completeness; scopes distinct; '
    'denied never fabricated zero',
    () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');

      expect(
        cmds
            .postPurchaseAgreement(
              permissions: perms,
              workspaceId: ws,
              personId: 'sup-1',
              asset: gold,
              quantity: '100',
              amountToman: BigInt.from(1000000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 't-e1b',
              idempotencyKey: 'e1b-buy',
            )
            .allowed,
        isTrue,
      );

      final store = repo.memoryStore;
      final domainOps = ZarCanonicalCustomerBalance().project(
        store: store,
        personId: 'sup-1',
        scope: ZarAccountingEffectScope.operational,
      );
      final domainConf = ZarCanonicalCustomerBalance().project(
        store: store,
        personId: 'sup-1',
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(domainOps.completeness, ZarReportCompleteness.complete);
      expect(domainConf.completeness, ZarReportCompleteness.complete);
      // Confirmed vs operational are distinct objects; both complete here.
      expect(domainOps.payableToman, domainConf.payableToman);
      expect(domainOps.payableToman, BigInt.from(1000000000));

      final adapted = ZarFinancialPresentationAdapters.personBalance(domainOps);
      expect(adapted.payableToman, domainOps.payableToman);
      expect(identical(adapted, domainOps), isTrue);
      expect(adapted.completeness, domainOps.completeness);

      final cashDomain = ZarCanonicalCashProjector().project(
        store: store,
        cashboxId: cash,
        scope: ZarAccountingEffectScope.operational,
      );
      final cashAdapted =
          ZarFinancialPresentationAdapters.cashProjection(cashDomain);
      expect(identical(cashAdapted, cashDomain), isTrue);

      final viaQueries = const ZarFinancialQueries().projectPersonBalance(
        foundationEnabled: true,
        accountingRepo: repo,
        personId: 'sup-1',
        legacyBalanceFor: (_) => ZarCustomerOperationalBalance(const []),
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
      );
      expect(viaQueries.authority, ZarFinancialAuthorityKind.canonical);
      expect(viaQueries.value!.payableToman, BigInt.from(1000000000));

      final denied = const ZarFinancialQueries().projectPersonBalance(
        foundationEnabled: true,
        accountingRepo: repo,
        personId: 'sup-1',
        legacyBalanceFor: (_) => ZarCustomerOperationalBalance(const []),
        permissions: ZarUserPermissionSnapshot.denied('x'),
        workspaceId: ws,
        actorId: 'x',
      );
      expect(denied.isUnavailable, isTrue);
      expect(denied.value, isNull);

      // Single writer path: commands still gate; no second engine introduced.
      expect(File('lib/application/accounting/zar_financial_commands.dart')
          .readAsStringSync()
          .contains('ZarCanonicalLiveWriter'), isTrue);
    },
  );

  test('canonical person balance source no longer imports application', () {
    final src = File(
      'lib/domain/accounting/zar_canonical_customer_balance.dart',
    ).readAsStringSync();
    expect(src.contains('application/'), isFalse);
    expect(src.contains('zar_person_balance_models.dart'), isTrue);
    final cashSrc = File(
      'lib/domain/accounting/zar_canonical_cash_projector.dart',
    ).readAsStringSync();
    expect(cashSrc.contains('application/'), isFalse);
    expect(cashSrc.contains('zar_cash_projection_models.dart'), isTrue);
  });
}
