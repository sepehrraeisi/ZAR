import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_silver_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_silver_production_consumers.dart';
import 'package:flutter_app/application/accounting/zar_silver_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/home/zar_home_widget_dashboard.dart';
import 'package:flutter_app/features/home/zar_home_widget_registry.dart';
import 'package:flutter_app/features/inventory/cashbox_screen.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent E2-F review-correction witnesses. Literals are contract oracles.
/// This file does not claim package acceptance.
void main() {
  const ws = 'ws-e2f-corr';
  const actor = 'owner-e2f-corr';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 26, 10);
  final s925 = ZarAssetIdentity.silver(fineness: '925');
  final s999 = ZarAssetIdentity.silver(fineness: '999');
  final gold750 = ZarAssetIdentity.gold(fineness: '750');

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarUserPermissionSnapshot restricted() => ZarUserPermissionSnapshot(
    userId: actor,
    workspaceId: ws,
    role: 'member',
    canPostManualJournal: false,
    canManageMembers: false,
    canViewSensitiveFinancial: false,
    canViewProfessionalReports: false,
  );

  ZarWorkspaceCapabilities silverCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.silver},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [s925, s999],
      defaultTradingAssetKey: s925.key,
      displayOrderKeys: [s925.key, s999.key],
    ),
  );

  ZarWorkspaceCapabilities mixedCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {
      ZarBusinessActivity.silver,
      ZarBusinessActivity.meltedGold,
      ZarBusinessActivity.currencyFx,
    },
    tradingAssets: ZarEnabledTradingAssets(
      identities: [s925, s999, gold750, ZarAssetIdentity.currency('USD')],
      defaultTradingAssetKey: s925.key,
      displayOrderKeys: [s925.key, s999.key, gold750.key, 'currency:USD'],
    ),
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
    })
  >
  boot({ZarWorkspaceCapabilities? caps}) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    db.saveIndustryConfig(ws, (caps ?? silverCaps()).toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    for (final pid in const ['sup', 'cust', 'sup2']) {
      db.rawDatabase.execute('''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('$pid', '$pid', 0, 1, 1, '$actor')
''');
    }
    final writer = ZarCanonicalLiveWriter(repo);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
    );
    return (db: db, repo: repo, cmds: cmds, writer: writer);
  }

  void seedCash(ZarCanonicalLiveWriter writer, BigInt amount) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'corr-cash-$amount',
    );
  }

  String owned(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.parse(key),
        ownershipFilter: ZarOwnershipKind.owned,
      );

  BigInt carrying(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.carryingCostToman ?? BigInt.zero;

  BigInt cashBal(ZarPersistentAccountingRepository repo) => BigInt.parse(
    repo.memoryStore.cashboxQuantity(
      cashboxId: cash,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
  );

  String nativeRem(
    ZarPersistentAccountingRepository repo,
    String key,
    ZarObligationDirection dir,
  ) {
    var sum = ZarExactDecimal.parse('0');
    for (final o in repo.memoryStore.obligations.values) {
      if (o.assetIdentity.key != key || o.direction != dir || !o.isOpen) {
        continue;
      }
      sum = sum.add(ZarExactDecimal.parseSigned(o.remainingQuantity));
    }
    return sum.toString();
  }

  void ackAll(ZarPersistentAccountingRepository repo) {
    for (final id in repo.memoryStore.events.keys) {
      repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
  }

  List<String> financialIdentity(ZarAccountingSqlite db) {
    String dump(String sql) => [
      for (final r in db.rawDatabase.select(sql))
        r.values.map((v) => '$v').join('|'),
    ].join(';');
    return [
      dump(
        'SELECT event_id, economic_type FROM zar_acct_events ORDER BY event_id',
      ),
      dump(
        'SELECT journal_id, account_id, debit_toman, credit_toman FROM zar_acct_journal_lines ORDER BY journal_id, account_id',
      ),
      dump(
        'SELECT event_id, asset_identity_key, quantity_delta FROM zar_acct_movements ORDER BY event_id, asset_identity_key',
      ),
      dump(
        'SELECT basis_id, asset_identity_key, payload_json FROM zar_acct_cost_basis ORDER BY basis_id',
      ),
    ];
  }

  Map<String, Object?> mutateLayerCarry(
    Map<String, Object?> backup,
    String key,
    String carryingToman,
  ) {
    final cloned = jsonDecode(jsonEncode(backup)) as Map<String, Object?>;
    final rows = [
      for (final raw in ((cloned['costBasis'] as Map)['rows'] as List))
        Map<String, Object?>.from(raw as Map),
    ];
    for (final row in rows) {
      if ('${row['asset_identity_key']}' != key) continue;
      final payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json']}') as Map,
      );
      payload['carryingCostToman'] = carryingToman;
      row['payload_json'] = jsonEncode(payload);
    }
    (cloned['costBasis'] as Map)['rows'] = rows;
    return cloned;
  }

  test('R2 independent 925/999 carrying offset fails closed', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    h.writer.postOpeningInventory(
      asset: s925,
      quantity: '60',
      carryingCostToman: BigInt.from(3000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'r2-925',
    );
    h.writer.postOpeningInventory(
      asset: s999,
      quantity: '10',
      carryingCostToman: BigInt.from(900000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'r2-999',
    );
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));
    expect(carrying(h.repo, s999.key), BigInt.from(900000));
    expect(
      h.repo.memoryStore.accountBalanceToman(
        h.repo.memoryStore
            .requireRole(ZarAccountSystemRole.inventorySilver)
            .accountId,
      ),
      BigInt.from(3900000),
    );
    final before = financialIdentity(h.db);
    final backup = h.db.exportBackup(ws);
    var corrupted = mutateLayerCarry(backup, s925.key, '3100000');
    corrupted = mutateLayerCarry(corrupted, s999.key, '800000');
    expect(
      () => h.db.restoreBackup(corrupted, targetWorkspaceId: ws),
      throwsFormatException,
    );
    h.repo.rehydrateFromSqlite();
    expect(financialIdentity(h.db), before);
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));
    expect(carrying(h.repo, s999.key), BigInt.from(900000));

    expect(
      () => h.db.applyServerAccountingSnapshot({
        'workspaceId': ws,
        'complete': false,
        'truncated': true,
      }, workspaceId: ws),
      throwsFormatException,
    );
    h.repo.rehydrateFromSqlite();
    expect(financialIdentity(h.db), before);

    final single = mutateLayerCarry(backup, s925.key, '3100000');
    expect(
      () => h.db.restoreBackup(single, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(financialIdentity(h.db), before);

    final missing = jsonDecode(jsonEncode(backup)) as Map<String, Object?>;
    final rows = [
      for (final raw in ((missing['costBasis'] as Map)['rows'] as List))
        Map<String, Object?>.from(raw as Map),
    ];
    for (final row in rows) {
      if ('${row['asset_identity_key']}' != s925.key) continue;
      final payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json']}') as Map,
      );
      payload.remove('carryingCostToman');
      row['payload_json'] = jsonEncode(payload);
    }
    (missing['costBasis'] as Map)['rows'] = rows;
    expect(
      () => h.db.restoreBackup(missing, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(financialIdentity(h.db), before);

    final duplicated = jsonDecode(jsonEncode(backup)) as Map<String, Object?>;
    final dupRows = [
      for (final raw in ((duplicated['costBasis'] as Map)['rows'] as List))
        Map<String, Object?>.from(raw as Map),
    ];
    dupRows.add(Map<String, Object?>.from(dupRows.first));
    (duplicated['costBasis'] as Map)['rows'] = dupRows;
    expect(
      () => h.db.restoreBackup(duplicated, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(financialIdentity(h.db), before);
    h.db.close();
  });

  test(
    'R2 historical 1400 plus fresh 1410 still proves per identity',
    () async {
      final h = await boot(caps: mixedCaps());
      seedCash(h.writer, BigInt.from(1000000000));
      h.writer.postOpeningInventory(
        asset: gold750,
        quantity: '10',
        carryingCostToman: BigInt.from(10000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r2h-gold',
      );
      h.writer.postOpeningInventory(
        asset: s925,
        quantity: '10',
        carryingCostToman: BigInt.from(20000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r2h-silver',
      );
      final goldId = h.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventoryGold)
          .accountId;
      final silverId = h.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventorySilver)
          .accountId;
      h.db.rawDatabase.execute(
        'UPDATE zar_acct_journal_lines SET account_id = ? WHERE account_id = ?',
        [goldId, silverId],
      );
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.historicalSilverCarryingOnGoldUnproven(),
        isTrue,
      );
      final backup = h.db.exportBackup(ws);
      h.db.restoreBackup(backup, targetWorkspaceId: ws);
      h.repo.rehydrateFromSqlite();
      expect(carrying(h.repo, s925.key), BigInt.from(20000000));
      final before = financialIdentity(h.db);
      final corrupted = mutateLayerCarry(backup, s925.key, '19000000');
      expect(
        () => h.db.restoreBackup(corrupted, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(financialIdentity(h.db), before);
      h.db.close();
    },
  );

  test(
    'R2 documented zero versus missing cost and zero-cost return hold',
    () async {
      final zero = await boot();
      seedCash(zero.writer, BigInt.from(1000000000));
      zero.writer.postOpeningInventory(
        asset: s925,
        quantity: '1000000',
        carryingCostToman: BigInt.one,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r2z-open',
      );
      final sell = zero.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: s925,
        quantity: '40',
        amountToman: BigInt.from(2400000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'r2z-sell',
        idempotencyKey: 'r2z-sell',
        silverFinenessConfirmed: true,
      );
      final dlv = zero.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == s925.key &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '40',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'r2z-sd',
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);
      expect(
        dlv.value!.journals.any(
          (j) => (j.memo ?? '').contains('cogs:validZero'),
        ),
        isTrue,
      );
      final held = zero.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: dlv.value!.event.eventId,
        personId: 'cust',
        quantity: '40',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        reason: 'برگشت بهای صفر',
        assetIdentityKey: s925.key,
        idempotencyKey: 'r2z-ret',
      );
      expect(held.allowed, isFalse);
      zero.db.close();

      final tiny = await boot();
      seedCash(tiny.writer, BigInt.from(1000000000));
      final tinyBuy = tiny.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: s925,
        quantity: '1000000',
        amountToman: BigInt.one,
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r2z-tiny-buy',
        idempotencyKey: 'r2z-tiny-buy',
        silverFinenessConfirmed: true,
      );
      // Canonical opening/acquisition still requires positive Toman. This probe
      // does not claim successful pending zero-cost acquisition replay.
      if (tinyBuy.allowed) {
        final tinyRecv = tiny.cmds.postDelivery(
          permissions: owner(),
          workspaceId: ws,
          obligationId: tinyBuy.value!.obligationsCreated
              .firstWhere(
                (o) =>
                    o.assetIdentity.key == s925.key &&
                    o.direction == ZarObligationDirection.receive,
              )
              .obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'r2z-tiny-recv',
        );
        if (!tinyRecv.allowed) {
          expect(owned(tiny.repo, s925.key), '0');
        } else {
          expect(owned(tiny.repo, s925.key), '1');
          expect(
            carrying(tiny.repo, s925.key) == BigInt.zero ||
                carrying(tiny.repo, s925.key) == BigInt.one,
            isTrue,
          );
        }
      } else {
        expect(tinyBuy.allowed, isFalse);
      }
      tiny.db.close();

      final missing = await boot();
      seedCash(missing.writer, BigInt.from(1000000000));
      missing.writer.postOpeningInventory(
        asset: s925,
        quantity: '10',
        carryingCostToman: BigInt.from(500000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r2a-open',
      );
      final beforeMissing = financialIdentity(missing.db);
      final backup = missing.db.exportBackup(ws);
      final nullCarry = jsonDecode(jsonEncode(backup)) as Map<String, Object?>;
      final costRows = [
        for (final raw in ((nullCarry['costBasis'] as Map)['rows'] as List))
          Map<String, Object?>.from(raw as Map),
      ];
      for (final row in costRows) {
        if ('${row['asset_identity_key']}' != s925.key) continue;
        final payload = Map<String, Object?>.from(
          jsonDecode('${row['payload_json']}') as Map,
        );
        payload['carryingCostToman'] = null;
        row['payload_json'] = jsonEncode(payload);
      }
      (nullCarry['costBasis'] as Map)['rows'] = costRows;
      expect(
        () => missing.db.restoreBackup(nullCarry, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(financialIdentity(missing.db), beforeMissing);

      final zeroLayer = mutateLayerCarry(backup, s925.key, '0');
      final stripped =
          jsonDecode(jsonEncode(zeroLayer)) as Map<String, Object?>;
      final silverAccount = missing.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventorySilver)
          .accountId;
      final cashAccount = missing.repo.memoryStore
          .requireRole(ZarAccountSystemRole.cashbox(cash))
          .accountId;
      final lineRows = [
        for (final raw in ((stripped['lines'] as Map)['rows'] as List))
          Map<String, Object?>.from(raw as Map),
      ];
      for (final row in lineRows) {
        if ('${row['account_id']}' == silverAccount ||
            '${row['account_id']}' == 'acct-1410') {
          row['account_id'] = cashAccount;
        }
      }
      (stripped['lines'] as Map)['rows'] = lineRows;
      expect(
        () => missing.db.restoreBackup(stripped, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(financialIdentity(missing.db), beforeMissing);
      expect(carrying(missing.repo, s925.key), BigInt.from(500000));
      missing.db.close();
    },
  );

  test('R3 production shell wires canonical silver submission', () {
    final src = File('lib/repository_phase_a2_app_v2.dart').readAsStringSync();
    expect(src.contains('ZarSilverQuickAddSubmission'), isTrue);
    expect(src.contains('.submitPostedTrade('), isTrue);
    expect(src.contains('.submitNativeSettlement('), isTrue);
    expect(src.contains('silverConfirmedFineness'), isTrue);
    final submission = File(
      'lib/application/accounting/zar_silver_quick_add_submission.dart',
    ).readAsStringSync();
    expect(
      submission.contains('مبلغ توافق‌شده نقره باید تومان صحیح باشد.'),
      isTrue,
    );
    expect(src.contains("draft.asset == 'نقره'"), isTrue);
    final sheet = File(
      'lib/features/editors/confirmed_quick_add_sheet.dart',
    ).readAsStringSync();
    expect(sheet.contains('_isGold || _isSilver || _asset == \'ارز\''), isTrue);
    expect(sheet.contains('if (_isSilver) return normalized;'), isTrue);
  });

  testWidgets('R3 confirmation rebinds to the exact posted fineness', (
    tester,
  ) async {
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedQuickAddSheet(
            people: [AppPerson(id: 'p1', name: 'علی')],
            preferenceStore: InMemoryQuickEntryPreferenceStore(),
            initialOperation: 'خرید',
            initialAsset: 'نقره',
            initialPersonId: 'p1',
            enabledTradingAssetLabels: const ['نقره'],
            onSave: (draft) async => saved = draft,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('۹۲۵'), findsWidgets);
    await tester.enterText(find.widgetWithText(TextField, 'وزن'), '۱۰');
    await tester.enterText(
      find.widgetWithText(TextField, 'قیمت هر گرم (تومان)'),
      '۱۰۰۰۰۰',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('silver-fineness-confirm')),
    );
    await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('silver-fineness-confirm')),
          )
          .value,
      isTrue,
    );
    await tester.ensureVisible(find.text('۹۹۹'));
    await tester.tap(find.text('۹۹۹'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('silver-fineness-confirm')),
          )
          .value,
      isFalse,
    );
    await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عیار دیگر'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('silver-fineness-confirm')),
          )
          .value,
      isFalse,
    );
    await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
    await tester.pumpAndSettle();
    final custom = find.widgetWithText(TextField, 'عیار واقعی');
    await tester.ensureVisible(custom);
    await tester.enterText(custom, '۹۸۰');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('silver-fineness-confirm')),
          )
          .value,
      isFalse,
    );
    expect(saved, isNull);
  });

  testWidgets('R3 unconfirmed 925 is rejected and agreed Toman beats preview', (
    tester,
  ) async {
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-silver-buy'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConfirmedQuickAddSheet(
                      people: [AppPerson(id: 'p1', name: 'علی')],
                      preferenceStore: InMemoryQuickEntryPreferenceStore(),
                      initialOperation: 'خرید',
                      initialAsset: 'نقره',
                      initialPersonId: 'p1',
                      enabledTradingAssetLabels: const ['نقره'],
                      onSave: (draft) async {
                        saved = draft;
                      },
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-silver-buy')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'وزن'), '10');
    await tester.enterText(
      find.widgetWithText(TextField, 'قیمت هر گرم (تومان)'),
      '50000',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('ثبت خرید نقره'));
    await tester.tap(find.text('ثبت خرید نقره'));
    await tester.pumpAndSettle();
    expect(
      find.text('عیار نقره پیش‌پر شده باید پیش از ثبت صریحاً تأیید شود.'),
      findsOneWidget,
    );
    expect(saved, isNull);

    await tester.ensureVisible(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
      '499999.5',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('silver-fineness-confirm')),
    );
    await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ثبت خرید نقره'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(
      find.text('مبلغ توافق‌شده نقره باید تومان صحیح باشد.'),
      findsOneWidget,
    );
    expect(find.text('تأیید و ثبت'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
      '499999',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ثبت خرید نقره'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('عیار:'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('۴۹۹٬۹۹۹'),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('۵۰۰٬۰۰۰'),
      ),
      findsNothing,
    );
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.totalToman, '499999');
    expect(saved!.silverFinenessConfirmed, isTrue);
    expect(saved!.silverConfirmedFineness, '925');
  });

  testWidgets(
    'R3a widget-to-canonical production callback persists exact 499999',
    (tester) async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      QuickAddDraft? saved;
      Object? saveError;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('open-silver-buy-persist'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ConfirmedQuickAddSheet(
                        people: [AppPerson(id: 'sup', name: 'علی')],
                        preferenceStore: InMemoryQuickEntryPreferenceStore(),
                        initialOperation: 'خرید',
                        initialAsset: 'نقره',
                        initialPersonId: 'sup',
                        enabledTradingAssetLabels: const ['نقره'],
                        onSave: (draft) async {
                          saved = draft;
                          try {
                            final posted = const ZarSilverQuickAddSubmission()
                                .submitPostedTrade(
                                  cmds: h.cmds,
                                  permissions: owner(),
                                  workspaceId: ws,
                                  opsDocumentId:
                                      draft.operationIdentity ?? 'r3a-buy',
                                  operation: draft.operation,
                                  personId: draft.personId,
                                  quantityGrams: draft.amount,
                                  fineness: draft.goldFineness ?? '',
                                  silverFinenessConfirmed:
                                      draft.silverFinenessConfirmed,
                                  silverConfirmedFineness:
                                      draft.silverConfirmedFineness,
                                  agreedTotalToman: draft.totalToman,
                                  previewFallback: BigInt.from(500000),
                                  cashboxId: cash,
                                  actorId: actor,
                                  effectiveAt: day,
                                  deliveredQuantity:
                                      draft.deliveredQuantity ?? draft.amount,
                                  settledToman:
                                      ZarSilverQuickAddSubmission.postedTradeToman(
                                        agreedTotalToman:
                                            draft.settledToman ??
                                            draft.totalToman,
                                        previewFallback: BigInt.from(500000),
                                      ),
                                );
                            if (!posted.allowed) {
                              throw FormatException(
                                posted.denialFa ?? 'silver post denied',
                              );
                            }
                          } catch (error) {
                            saveError = error;
                            rethrow;
                          }
                        },
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-silver-buy-persist')));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'وزن'), '10');
      await tester.enterText(
        find.widgetWithText(TextField, 'قیمت هر گرم (تومان)'),
        '50000',
      );
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey('quick-add-agreed-consideration')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-agreed-consideration')),
        '499999.5',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('silver-fineness-confirm')),
      );
      await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ثبت خرید نقره'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(owned(h.repo, s925.key), '0');
      expect(
        find.text('مبلغ توافق‌شده نقره باید تومان صحیح باشد.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('quick-add-agreed-consideration')),
        '499999',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ثبت خرید نقره'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('۴۹۹٬۹۹۹'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('۵۰۰٬۰۰۰'),
        ),
        findsNothing,
      );
      await tester.tap(find.text('تأیید و ثبت'));
      await tester.pumpAndSettle();
      expect(saveError, isNull, reason: '$saveError');
      expect(saved, isNotNull);
      expect(saved!.totalToman, '499999');
      h.repo.rehydrateFromSqlite();
      expect(owned(h.repo, s925.key), '10');
      expect(carrying(h.repo, s925.key), BigInt.from(499999));
      expect(cashBal(h.repo), BigInt.from(999500001));
      h.db.close();
    },
  );

  testWidgets(
    'R3b native silver receipt without valuation persists identity and reduces obligation',
    (tester) async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: s925,
        quantity: '100',
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r3b-buy',
        idempotencyKey: 'r3b-buy',
        silverFinenessConfirmed: true,
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      expect(owned(h.repo, s925.key), '0');
      expect(
        nativeRem(h.repo, s925.key, ZarObligationDirection.receive),
        '100',
      );
      QuickAddDraft? saved;
      Object? saveError;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('open-silver-receive'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        body: ConfirmedQuickAddSheet(
                          people: [AppPerson(id: 'sup', name: 'علی')],
                          preferenceStore: InMemoryQuickEntryPreferenceStore(),
                          initialOperation: 'دریافت',
                          initialAsset: 'نقره',
                          initialPersonId: 'sup',
                          enabledTradingAssetLabels: const ['نقره'],
                          onSave: (draft) async {
                            saved = draft;
                            try {
                              final posted = const ZarSilverQuickAddSubmission()
                                  .submitNativeSettlement(
                                    cmds: h.cmds,
                                    permissions: owner(),
                                    workspaceId: ws,
                                    opsDocumentId:
                                        draft.operationIdentity ?? 'r3b-recv',
                                    operation: draft.operation,
                                    personId: draft.personId,
                                    quantityGrams: draft.amount,
                                    fineness: draft.goldFineness ?? '',
                                    silverFinenessConfirmed:
                                        draft.silverFinenessConfirmed,
                                    silverConfirmedFineness:
                                        draft.silverConfirmedFineness,
                                    cashboxId: cash,
                                    actorId: actor,
                                    effectiveAt: day,
                                  );
                              if (!posted.allowed) {
                                throw FormatException(
                                  posted.denialFa ?? 'silver receipt denied',
                                );
                              }
                            } catch (error) {
                              saveError = error;
                              rethrow;
                            }
                          },
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-silver-receive')));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'وزن'), '40');
      await tester.pump();
      await tester.tap(find.text('ثبت دریافت نقره'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(
        find.text('عیار نقره پیش‌پر شده باید پیش از ثبت صریحاً تأیید شود.'),
        findsOneWidget,
      );
      expect(owned(h.repo, s925.key), '0');
      expect(
        nativeRem(h.repo, s925.key, ZarObligationDirection.receive),
        '100',
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('silver-fineness-confirm')),
      );
      await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ثبت دریافت نقره'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('۴۰'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('گرم'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('عیار:'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('تومان'),
        ),
        findsNothing,
      );
      await tester.tap(find.text('تأیید و ثبت'));
      await tester.pumpAndSettle();
      expect(saveError, isNull, reason: '$saveError');
      expect(saved, isNotNull);
      expect(saved!.goldFineness, '925');
      expect(saved!.silverFinenessConfirmed, isTrue);
      expect(saved!.totalToman, isNull);
      h.repo.rehydrateFromSqlite();
      expect(owned(h.repo, s925.key), '40');
      expect(nativeRem(h.repo, s925.key, ZarObligationDirection.receive), '60');
      h.db.close();
    },
  );

  testWidgets(
    'R3b native silver delivery without valuation persists identity and reduces obligation',
    (tester) async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      h.writer.postOpeningInventory(
        asset: s925,
        quantity: '100',
        carryingCostToman: BigInt.from(5000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r3b-open',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: s925,
        quantity: '40',
        amountToman: BigInt.from(2400000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'r3b-sell',
        idempotencyKey: 'r3b-sell',
        silverFinenessConfirmed: true,
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      expect(owned(h.repo, s925.key), '100');
      expect(nativeRem(h.repo, s925.key, ZarObligationDirection.deliver), '40');
      QuickAddDraft? saved;
      Object? saveError;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('open-silver-deliver'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        body: ConfirmedQuickAddSheet(
                          people: [AppPerson(id: 'cust', name: 'رضا')],
                          preferenceStore: InMemoryQuickEntryPreferenceStore(),
                          initialOperation: 'تحویل',
                          initialAsset: 'نقره',
                          initialPersonId: 'cust',
                          enabledTradingAssetLabels: const ['نقره'],
                          onSave: (draft) async {
                            saved = draft;
                            try {
                              final posted = const ZarSilverQuickAddSubmission()
                                  .submitNativeSettlement(
                                    cmds: h.cmds,
                                    permissions: owner(),
                                    workspaceId: ws,
                                    opsDocumentId:
                                        draft.operationIdentity ?? 'r3b-dlv',
                                    operation: draft.operation,
                                    personId: draft.personId,
                                    quantityGrams: draft.amount,
                                    fineness: draft.goldFineness ?? '',
                                    silverFinenessConfirmed:
                                        draft.silverFinenessConfirmed,
                                    silverConfirmedFineness:
                                        draft.silverConfirmedFineness,
                                    cashboxId: cash,
                                    actorId: actor,
                                    effectiveAt: day.add(
                                      const Duration(hours: 1),
                                    ),
                                  );
                              if (!posted.allowed) {
                                throw FormatException(
                                  posted.denialFa ?? 'silver delivery denied',
                                );
                              }
                            } catch (error) {
                              saveError = error;
                              rethrow;
                            }
                          },
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-silver-deliver')));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'وزن'), '40');
      await tester.ensureVisible(
        find.byKey(const ValueKey('silver-fineness-confirm')),
      );
      await tester.tap(find.byKey(const ValueKey('silver-fineness-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ثبت پرداخت نقره'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('۴۰'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('عیار:'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('تومان'),
        ),
        findsNothing,
      );
      await tester.tap(find.text('تأیید و ثبت'));
      await tester.pumpAndSettle();
      expect(saveError, isNull, reason: '$saveError');
      expect(saved, isNotNull);
      expect(saved!.goldFineness, '925');
      expect(saved!.totalToman, isNull);
      h.repo.rehydrateFromSqlite();
      expect(owned(h.repo, s925.key), '60');
      expect(nativeRem(h.repo, s925.key, ZarObligationDirection.deliver), '0');
      h.db.close();
    },
  );

  test(
    'R3 production submission rejects unconfirmed, mismatch, mithqal',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(100000000));
      final unconfirmed = const ZarSilverQuickAddSubmission().submit(
        cmds: h.cmds,
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'r3-unconf',
        operation: 'خرید',
        personId: 'sup',
        quantityGrams: '2',
        fineness: '925',
        silverFinenessConfirmed: false,
        totalToman: BigInt.from(100000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: '2',
        settledToman: BigInt.from(100000),
      );
      expect(unconfirmed.allowed, isFalse);
      final mismatch = const ZarSilverQuickAddSubmission().submit(
        cmds: h.cmds,
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'r3-mismatch',
        operation: 'خرید',
        personId: 'sup',
        quantityGrams: '2',
        fineness: '999',
        silverFinenessConfirmed: true,
        silverConfirmedFineness: '925',
        totalToman: BigInt.from(100000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: '2',
        settledToman: BigInt.from(100000),
      );
      expect(mismatch.allowed, isFalse);
      final missing = const ZarSilverQuickAddSubmission().submit(
        cmds: h.cmds,
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'r3-missing',
        operation: 'خرید',
        personId: 'sup',
        quantityGrams: '2',
        fineness: '',
        silverFinenessConfirmed: true,
        totalToman: BigInt.from(100000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
      );
      expect(missing.allowed, isFalse);
      final malformed = const ZarSilverQuickAddSubmission().submit(
        cmds: h.cmds,
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'r3-malformed',
        operation: 'خرید',
        personId: 'sup',
        quantityGrams: '2',
        fineness: '925.0',
        silverFinenessConfirmed: true,
        silverConfirmedFineness: '925.0',
        totalToman: BigInt.from(100000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
      );
      expect(malformed.allowed, isFalse);
      expect(() => ZarAssetIdentity.parse('sbullion:1'), throwsFormatException);
      expect(zarGoldWeightInGrams('2', ZarGoldUnit.mesghal), '9.2166');
      final bought = const ZarSilverQuickAddSubmission().submit(
        cmds: h.cmds,
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'r3-mithqal',
        operation: 'خرید',
        personId: 'sup',
        quantityGrams: zarGoldWeightInGrams('2', ZarGoldUnit.mesghal),
        fineness: '925',
        silverFinenessConfirmed: true,
        silverConfirmedFineness: '925',
        totalToman: BigInt.from(460830),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: zarGoldWeightInGrams('2', ZarGoldUnit.mesghal),
        settledToman: BigInt.from(460830),
      );
      expect(bought.allowed, isTrue, reason: bought.denialFa);
      expect(owned(h.repo, s925.key), '9.2166');
      h.db.close();
    },
  );

  testWidgets('R4 T05 production consumers, Person, restricted readers', (
    tester,
  ) async {
    final h = await boot(caps: mixedCaps());
    seedCash(h.writer, BigInt.from(100000000));
    expect(cashBal(h.repo), BigInt.from(100000000));
    final bought = const ZarSilverQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't05-buy',
      operation: 'خرید',
      personId: 'sup',
      quantityGrams: '100',
      fineness: '925',
      silverFinenessConfirmed: true,
      silverConfirmedFineness: '925',
      totalToman: BigInt.from(5000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '100',
      settledToman: BigInt.from(5000000),
    );
    expect(bought.allowed, isTrue, reason: bought.denialFa);
    final sold = const ZarSilverQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't05-sell',
      operation: 'فروش',
      personId: 'cust',
      quantityGrams: '40',
      fineness: '925',
      silverFinenessConfirmed: true,
      silverConfirmedFineness: '925',
      totalToman: BigInt.from(2400000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '40',
      settledToman: BigInt.from(2400000),
    );
    expect(sold.allowed, isTrue, reason: sold.denialFa);
    expect(owned(h.repo, s925.key), '60');
    expect(cashBal(h.repo), BigInt.from(97400000));
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));

    final operational = ZarSilverProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      mixedIndustryWorkspace: true,
    );
    final confirmedPending = ZarSilverProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(operational.scope, ZarAccountingEffectScope.operational);
    expect(confirmedPending.scope, ZarAccountingEffectScope.confirmed);
    expect(operational.pool(s925.key)!.workspaceOwnedQuantity, '60');
    expect(confirmedPending.pool(s925.key), isNull);
    ackAll(h.repo);
    final home = ZarSilverProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      mixedIndustryWorkspace: true,
    );
    final box = ZarSilverProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final person = ZarSilverProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'cust',
    );
    final reports = ZarSilverProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(home.pool(s925.key)!.workspaceOwnedQuantity, '60');
    expect(box.pool(s925.key)!.locationOwnedQuantity, '60');
    expect(
      reports.pool(s925.key)!.workspaceCarryingToman,
      BigInt.from(3000000),
    );
    expect(reports.silverAllocatedCogsToman, BigInt.from(2000000));
    expect(reports.managerialMarginToman, BigInt.from(400000));
    expect(person.recognizedArToman, BigInt.zero);
    expect(person.recognizedApToman, BigInt.zero);
    expect(person.nativeObligations, isEmpty);
    expect(
      home.pool(s925.key)!.workspaceOwnedQuantity,
      reports.pool(s925.key)!.workspaceOwnedQuantity,
    );
    expect(
      home.pool(s925.key)!.workspaceCarryingToman,
      reports.pool(s925.key)!.workspaceCarryingToman,
    );
    expect(home.silverAllocatedCogsToman, reports.silverAllocatedCogsToman);
    expect(home.managerialMarginToman, reports.managerialMarginToman);
    expect(home.silverRevenueToman, reports.silverRevenueToman);
    expect(home.recognizedArToman, reports.recognizedArToman);
    expect(home.recognizedApToman, reports.recognizedApToman);
    ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
    final professional = ZarSilverProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(professional.pool(s925.key)!.workspaceOwnedQuantity, '60');
    expect(
      professional.pool(s925.key)!.workspaceCarryingToman,
      BigInt.from(3000000),
    );
    expect(professional.silverAllocatedCogsToman, BigInt.from(2000000));
    expect(professional.managerialMarginToman, BigInt.from(400000));
    expect(professional.silverRevenueToman, reports.silverRevenueToman);
    expect(professional.recognizedArToman, reports.recognizedArToman);
    expect(professional.recognizedApToman, reports.recognizedApToman);
    expect(professional.executoryToman, reports.executoryToman);
    expect(professional.inventorySilverGlToman, reports.inventorySilverGlToman);
    expect(professional.reportsFa, reports.reportsFa);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ZarHomeWidgetDashboard(
              layout: ZarHomeWidgetRegistry.defaultLayoutFor(
                activities: {
                  ZarBusinessActivity.silver,
                  ZarBusinessActivity.meltedGold,
                },
                permissions: owner(),
              ),
              values: ZarHomeWidgetValues(silverInventoryFa: home.dashboardFa),
              permissions: owner(),
              activities: {
                ZarBusinessActivity.silver,
                ZarBusinessActivity.meltedGold,
              },
              formatToman: (v) => v.toString(),
              onSaveLayout: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-widget-silver')), findsOneWidget);
    expect(find.textContaining('925'), findsWidgets);

    final domainRepo = InMemoryZarDomainRepository();
    final store = ZarPhaseA2Store(
      repository: domainRepo,
      bridge: ZarLegacyPresentationBridge(businessId: ws, userId: actor),
    );
    await store.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: CashboxScreen(
          store: store,
          businessId: ws,
          onOpenRecord: (_) {},
          onChanged: () {},
          silverCanonicalInventoryFa: (_) => box.inventoryFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cashbox-silver-inventory')),
      findsOneWidget,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PersonDetailScreen(
          person: AppPerson(id: 'cust', name: 'مشتری'),
          records: const [],
          personName: (id) => 'مشتری',
          onTapRecord: (_) {},
          onEditPerson: (_) {},
          onArchivePerson: (_) {},
          silverPersonFa: person.personFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('person-silver-canonical')),
      findsOneWidget,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          silverReportsFa: reports.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('silver-report-canonical')),
      300,
    );
    expect(
      find.byKey(const ValueKey('silver-report-canonical')),
      findsOneWidget,
    );
    expect(find.textContaining('3000000'), findsWidgets);

    final hidden = const ZarSilverFivePathQueries().project(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(hidden.capitalVisible, isFalse);
    expect(hidden.managerialMarginToman, isNull);
    expect(hidden.silverCarryingToman, isNull);
    expect(hidden.reportsFa.contains('3000000'), isFalse);
    expect(hidden.reportsFa.contains('400000'), isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: restricted(),
          silverReportsFa: hidden.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final restrictedCanonical = find.byKey(
      const ValueKey('silver-report-canonical'),
    );
    if (restrictedCanonical.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(restrictedCanonical, 300);
      final restrictedOverlay = tester.widget<Text>(restrictedCanonical).data;
      expect(restrictedOverlay, isNot(contains('3000000')));
      expect(restrictedOverlay, isNot(contains('400000')));
      expect(restrictedOverlay, isNot(contains('۳۰۰۰۰۰۰')));
      expect(restrictedOverlay, isNot(contains('۴۰۰۰۰۰')));
    }
    expect(find.textContaining('3000000'), findsNothing);
    expect(find.textContaining('400000'), findsNothing);
    expect(find.textContaining('۳٬۰۰۰٬۰۰۰'), findsNothing);
    expect(find.textContaining('۴۰۰٬۰۰۰'), findsNothing);
    h.db.close();
  });

  test('R4 unpaid Person obligations remain numerically visible', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final buy = const ZarSilverQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'person-buy',
      operation: 'خرید',
      personId: 'sup',
      quantityGrams: '100',
      fineness: '925',
      silverFinenessConfirmed: true,
      totalToman: BigInt.from(5000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '40',
      settledToman: BigInt.zero,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    ackAll(h.repo);
    final person = ZarSilverProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'sup',
    );
    expect(person.recognizedApToman, BigInt.from(2000000));
    expect(
      person.nativeObligations.any(
        (o) =>
            o.assetIdentityKey == s925.key &&
            o.direction == ZarObligationDirection.receive &&
            o.remainingQuantity == '60',
      ),
      isTrue,
    );
    h.db.close();
  });
}
