import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/domain/zar_id_generator.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../accounting/e1_c5_parity_support.dart';

/// E2-A final residual — PRD-04/08/09/10/11, MIX-01.
/// E2-A remains NOT ACCEPTED pending independent review.
void main() {
  const eurQty = '1000';
  final eurCarrying = BigInt.from(60000000);
  const usdQty = '200';
  final usdCarrying = BigInt.from(12000000);
  const goldQty = '10';
  final goldCarrying = BigInt.from(50000000);
  final expectedBook = BigInt.from(122000000);

  const bOpenEurQty = '500';
  final bOpenEurCarrying = BigInt.from(30000000);
  const bSellQty = '50';
  final bSellAmount = BigInt.from(3500000);
  const bPartialDelivery = '20';
  const bRemainingAfterPartial = '30';
  const bOwnedAfterSale = '450';
  final bCarryingAfterSale = BigInt.from(27000000);
  final bCogs = BigInt.from(3000000);
  final bGrossProfit = BigInt.from(500000);
  final bAssetsEquity = BigInt.from(30500000); // 27M inv + 3.5M AR

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository bootLedger({
    required ZarAccountingSqlite db,
    required String workspaceId,
    required String actorId,
    List<String> cashboxes = const ['cash-a'],
  }) {
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: cashboxes, actorId: actorId);
    return repo;
  }

  ZarLocalIndustryTradingAuthority authorityFor(
    ZarSqliteIndustryConfigurationRepository conf,
  ) =>
      ZarLocalIndustryTradingAuthority(
        loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
      );

  ZarFinancialCommands cmdsFor(
    ZarPersistentAccountingRepository repo,
    ZarSqliteIndustryConfigurationRepository conf,
  ) =>
      ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
        industryAuthority: authorityFor(conf),
      );

  /// Memory semantic compare (not claimed as complete durable DB rows).
  Map<String, Object?> memorySemanticFingerprint(ZarAccountingLedgerStore store) {
    final snap = store.exportSnapshot();
    return {
      'journals': snap['journals'],
      'events': snap['events'],
      'obligations': snap['obligations'],
      'fulfilments': snap['fulfilments'],
      'costLayers': snap['costLayers'],
      'receipts': snap['receipts'],
      'movements': snap['movements'],
    };
  }

  /// File-backed durable accounting rows (E1-C5 helper).
  String durableDbCanonical(ZarAccountingSqlite db, String workspaceId) =>
      e1c5DurableCanonical(db, workspaceId);

  ZarInventoryValuationRow? invRow(
    ZarAccountingReports reports,
    String assetKey,
  ) {
    for (final r in reports.inventoryValuation().rows) {
      if (r.asset.key == assetKey) return r;
    }
    return null;
  }

  ZarWorkspaceCapabilities fxEurCaps({
    required bool eurEnabled,
    List<String> order = const ['currency:EUR'],
  }) {
    final ids = <ZarAssetIdentity>[
      if (eurEnabled) ZarAssetIdentity.currency('EUR'),
    ];
    if (ids.isEmpty) {
      // Keep at least one activity-compatible empty trading set is invalid for
      // currencyFx shops in some paths — use USD placeholder when EUR disabled.
      return ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('USD')],
          defaultTradingAssetKey: 'currency:USD',
          displayOrderKeys: const ['currency:USD'],
        ),
        historicallySeenAssetKeys: const {'currency:EUR'},
      );
    }
    return ZarWorkspaceCapabilities(
      enabledActivities: {ZarBusinessActivity.currencyFx},
      tradingAssets: ZarEnabledTradingAssets(
        identities: ids,
        defaultTradingAssetKey: 'currency:EUR',
        displayOrderKeys: order,
      ),
    );
  }

  group('unit — mock SharedPreferences (not durable-disk evidence)', () {
    test('mock repository roundtrip is labeled unit-only', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = ZarMockSharedPreferencesIndustryConfigurationRepository(
        prefs: await SharedPreferences.getInstance(),
      );
      final caps = ZarWorkspaceCapabilities.currencyUsdOnly();
      expect(await repo.saveWorkspaceCapabilities('ws-mock', caps), isTrue);
      final loaded = await repo.loadWorkspaceCapabilities('ws-mock');
      expect(loaded!.isCurrencyFocused, isTrue);
    });
  });

  group('strict validation', () {
    test('constructor rejects duplicate identities and order keys', () {
      expect(
        () => ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('USD'),
            ZarAssetIdentity.currency('USD'),
          ],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('USD')],
          displayOrderKeys: const ['currency:USD', 'currency:USD'],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('USD')],
          displayOrderKeys: const ['currency:EUR'],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ZarEnabledTradingAssets.fromMap({
          'identities': ['not-an-asset'],
          'displayOrderKeys': <String>[],
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('63 combinations; forms never prefill outside eligible candidates', () {
      var count = 0;
      for (final combo in ZarBusinessActivityCore.nonemptyCombinations()) {
        count++;
        final caps = ZarWorkspaceCapabilities(
          enabledActivities: combo,
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              ZarAssetIdentity.currency('USD'),
              ZarAssetIdentity.gold(fineness: '750'),
            ],
            defaultTradingAssetKey: 'currency:USD',
            displayOrderKeys: const ['currency:USD', 'gold:750'],
          ),
        );
        final profile = ZarBusinessProfile(
          workspaceId: 'ws-d',
          capabilities: caps,
          userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        );
        final snap = ZarOperationalCapabilityQuery.resolve(profile);
        final eligible = snap.newTradingAssetCandidates.map((a) => a.key).toSet();
        if (snap.tradeFormBuy.prefilledAsset != null) {
          expect(eligible.contains(snap.tradeFormBuy.prefilledAsset!.key), isTrue);
        }
        if (snap.tradeFormSell.prefilledAsset != null) {
          expect(eligible.contains(snap.tradeFormSell.prefilledAsset!.key), isTrue);
        }
        if (!combo.any(ZarFeatureRegistry.isActivityReady)) {
          expect(snap.availableNewTradingOperations, isEmpty);
          expect(snap.tradeFormBuy.terminologyTag, 'unavailable');
        }
      }
      expect(count, 63);
    });
  });

  group('authorized application mutation path + SQLite isolation', () {
    test('member/foreign/wrong-user/revoked leave durable config unchanged', () async {
      final dir = Directory.systemTemp.createTempSync('e2a-authz');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      final db = ZarAccountingSqlite.openFile(path);
      const ws = 'ws-auth';
      const otherWs = 'ws-other-auth';
      const ownerId = 'owner-1';
      const memberId = 'member-1';
      bootLedger(db: db, workspaceId: ws, actorId: ownerId);
      final otherRepo = bootLedger(db: db, workspaceId: otherWs, actorId: 'owner-2');
      ZarCanonicalLiveWriter(otherRepo).postOpeningInventory(
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '5',
        carryingCostToman: BigInt.from(100),
        cashboxId: 'cash-a',
        actorId: 'owner-2',
        effectiveAt: DateTime.utc(2026, 12, 14),
        idempotencyKey: 'other-usd',
      );
      final otherBefore = durableDbCanonical(db, otherWs);

      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final cmds = ZarIndustryConfigurationCommands(repository: conf);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: ownerId,
        workspaceId: ws,
      );
      final member = ZarUserPermissionSnapshot.fromMembership(
        userId: memberId,
        workspaceId: ws,
        expectedWorkspaceId: ws,
        role: 'member',
        isActiveMember: true,
      );
      final initial = ZarWorkspaceCapabilities.currencyUsdOnly();
      final saved = await cmds.saveWorkspaceCapabilities(
        workspaceId: ws,
        actorId: ownerId,
        trustedPermissions: owner,
        capabilities: initial,
        boundUserId: ownerId,
      );
      expect(saved.allowed, isTrue);
      final before = jsonEncode((await conf.loadWorkspaceCapabilities(ws))!.toMap());

      final deniedMember = await cmds.saveWorkspaceCapabilities(
        workspaceId: ws,
        actorId: memberId,
        trustedPermissions: member,
        capabilities: ZarWorkspaceCapabilities.meltedGoldOnly(),
        boundUserId: ownerId,
      );
      expect(deniedMember.allowed, isFalse);

      final deniedForeign = await cmds.saveWorkspaceCapabilities(
        workspaceId: ws,
        actorId: ownerId,
        trustedPermissions: ZarUserPermissionSnapshot.localOwner(
          userId: ownerId,
          workspaceId: otherWs,
        ),
        capabilities: ZarWorkspaceCapabilities.meltedGoldOnly(),
        boundUserId: ownerId,
      );
      expect(deniedForeign.allowed, isFalse);

      final deniedRevoked = await cmds.disableAssetForNewTrading(
        workspaceId: ws,
        actorId: ownerId,
        trustedPermissions: ZarUserPermissionSnapshot.denied(ownerId),
        current: initial,
        assetKey: 'currency:USD',
        boundUserId: ownerId,
      );
      expect(deniedRevoked.allowed, isFalse);

      final deniedPrefs = await cmds.saveUserPreferences(
        workspaceId: ws,
        actorUserId: 'intruder',
        trustedPermissions: owner,
        preferences: ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
        capabilities: initial,
      );
      expect(deniedPrefs.allowed, isFalse);

      expect(
        jsonEncode((await conf.loadWorkspaceCapabilities(ws))!.toMap()),
        before,
      );
      expect(durableDbCanonical(db, otherWs), otherBefore);
      db.close();
      dir.deleteSync(recursive: true);
    });
  });

  group('real disk-backed configuration persistence', () {
    test('close DB file, reopen; full config semantics + ledger', () async {
      final dir = Directory.systemTemp.createTempSync('e2a-ind-disk');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      const ws = 'ws-disk';
      const actor = 'owner-disk';
      final at = DateTime.utc(2026, 12, 14, 12);

      final db1 = ZarAccountingSqlite.openFile(path);
      final repo1 = bootLedger(db: db1, workspaceId: ws, actorId: actor);
      ZarCanonicalLiveWriter(repo1).postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        carryingCostToman: BigInt.from(1000),
        cashboxId: 'cash-a',
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'disk-eur',
      );
      final conf1 = ZarSqliteIndustryConfigurationRepository(db1);
      final cmds = ZarIndustryConfigurationCommands(repository: conf1);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      var caps = ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR', 'currency:USD'],
        ),
      );
      caps = caps.withAccountingHistory(
        ZarIndustryTradingEligibility.accountingObservedAssetKeys(
          repo1.memoryStore,
        ),
      );
      caps = caps.disableNewTradingButKeepHistory('currency:EUR');
      final saved = await cmds.saveWorkspaceCapabilities(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: owner,
        capabilities: caps,
        boundUserId: actor,
      );
      expect(saved.allowed, isTrue);
      expect(industryCapabilitiesSemanticallyEqual(saved.value!, caps), isTrue);
      final ux = ZarUserExperiencePreferences(
        experienceMode: ZarAccountingUiMode.professional,
        defaultBuyAssetKey: 'currency:USD',
      );
      final pref = await cmds.saveUserPreferences(
        workspaceId: ws,
        actorUserId: actor,
        trustedPermissions: owner,
        preferences: ux,
        capabilities: caps,
      );
      expect(pref.allowed, isTrue);
      final durableBefore = durableDbCanonical(db1, ws);
      db1.close();

      final db2 = ZarAccountingSqlite.openFile(path);
      final conf2 = ZarSqliteIndustryConfigurationRepository(db2);
      final loadedCaps = await conf2.loadWorkspaceCapabilities(ws);
      final loadedUx = await conf2.loadUserPreferences(
        workspaceId: ws,
        userId: actor,
      );
      expect(
        loadedCaps!.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')),
        isFalse,
      );
      expect(loadedCaps.tradingAssets.defaultTradingAssetKey, isNull);
      expect(loadedCaps.tradingAssets.displayOrderKeys, ['currency:USD']);
      expect(
        loadedCaps.tradingAssets.isEnabled(ZarAssetIdentity.currency('USD')),
        isTrue,
      );
      expect(loadedUx.experienceMode, ZarAccountingUiMode.professional);

      final repo2 = ZarPersistentAccountingRepository(db: db2, workspaceId: ws);
      repo2.bootstrapLab(cashboxIds: const ['cash-a'], actorId: actor);
      expect(durableDbCanonical(db2, ws), durableBefore);
      db2.close();
      dir.deleteSync(recursive: true);
    });

    test('storage-write failure is not reported as success', () async {
      final dir = Directory.systemTemp.createTempSync('e2a-fail-write');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      final db = ZarAccountingSqlite.openFile(path);
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      expect(
        () => conf.saveWorkspaceCapabilities(
          '',
          ZarWorkspaceCapabilities.currencyUsdOnly(),
        ),
        throwsA(isA<FormatException>()),
      );
      db.close();
      // Closed connection: catch path returns false (no success).
      expect(
        await conf.saveWorkspaceCapabilities(
          'ws-x',
          ZarWorkspaceCapabilities.currencyUsdOnly(),
        ),
        isFalse,
      );
      dir.deleteSync(recursive: true);
    });
  });

  group('non-bypassable local industry authority', () {
    test('purchase/sale: restricted, omitted, stale, foreign, malformed, re-enable, delivery',
        () async {
      final dir = Directory.systemTemp.createTempSync('e2a-bypass');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      final db = ZarAccountingSqlite.openFile(path);
      const ws = 'ws-bypass';
      const actor = 'owner-byp';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 14, 8);
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final writer = ZarCanonicalLiveWriter(repo);
      final cmds = cmdsFor(repo, conf);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final cfgCmds = ZarIndustryConfigurationCommands(repository: conf);

      writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '100',
        carryingCostToman: BigInt.from(6000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'byp-open',
      );

      final enabled = fxEurCaps(eurEnabled: true);
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: enabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );

      final sellOk = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'c1',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        amountToman: BigInt.from(700000),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 1)),
        tradeId: 't-ok',
        idempotencyKey: 'byp-sell-ok',
      );
      expect(sellOk.allowed, isTrue);
      final obl = sellOk.value!.obligationsCreated.firstWhere(
        (o) => o.direction == ZarObligationDirection.deliver,
      );

      final disabled = enabled.disableNewTradingButKeepHistory('currency:EUR');
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: disabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final beforeReject = durableDbCanonical(db, ws);

      // 1) restricted current config
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 's1',
              asset: ZarAssetIdentity.currency('EUR'),
              quantity: '1',
              amountToman: BigInt.from(10),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 2)),
              tradeId: 't-d1',
              idempotencyKey: 'byp-d1',
            )
            .denialCode,
        'industry_asset_unavailable',
      );
      expect(
        cmds
            .postSaleAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 'c2',
              asset: ZarAssetIdentity.currency('EUR'),
              quantity: '1',
              amountToman: BigInt.from(10),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 3)),
              tradeId: 't-d2',
              idempotencyKey: 'byp-d2',
            )
            .denialCode,
        'industry_asset_unavailable',
      );

      // 2) omitted profile cannot bypass (param ignored)
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 's2',
              asset: ZarAssetIdentity.currency('EUR'),
              quantity: '1',
              amountToman: BigInt.from(10),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 4)),
              tradeId: 't-omit',
              idempotencyKey: 'byp-omit',
            )
            .allowed,
        isFalse,
      );

      // 3) stale enabled profile cannot bypass
      final staleEnabled = ZarBusinessProfile(
        workspaceId: ws,
        capabilities: enabled,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      expect(
        cmds
            .postSaleAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 'c3',
              asset: ZarAssetIdentity.currency('EUR'),
              quantity: '1',
              amountToman: BigInt.from(10),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 5)),
              tradeId: 't-stale',
              idempotencyKey: 'byp-stale',
              industryProfile: staleEnabled,
            )
            .allowed,
        isFalse,
      );

      // 4) foreign-workspace profile ignored; authoritative still denies
      final foreign = ZarBusinessProfile(
        workspaceId: 'ws-foreign',
        capabilities: enabled,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 's3',
              asset: ZarAssetIdentity.currency('EUR'),
              quantity: '1',
              amountToman: BigInt.from(10),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 6)),
              tradeId: 't-foreign',
              idempotencyKey: 'byp-foreign',
              industryProfile: foreign,
            )
            .allowed,
        isFalse,
      );

      expect(durableDbCanonical(db, ws), beforeReject);

      // 5) malformed authoritative config → fail closed
      db.saveIndustryConfig(ws, {
        'enabledActivities': ['notARealActivity'],
        'tradingAssets': {
          'identities': ['currency:USD'],
          'defaultTradingAssetKey': 'currency:USD',
          'displayOrderKeys': ['currency:USD'],
        },
      });
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 's4',
              asset: ZarAssetIdentity.currency('USD'),
              quantity: '1',
              amountToman: BigInt.from(10),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 7)),
              tradeId: 't-mal',
              idempotencyKey: 'byp-mal',
            )
            .denialCode,
        'industry_config_unavailable',
      );

      // Restore restricted-but-valid then re-enable EUR
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: disabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final reEnabled = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR', 'currency:USD'],
        ),
        historicallySeenAssetKeys: disabled.historicallySeenAssetKeys,
      );
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: reEnabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: owner,
              workspaceId: ws,
              personId: 's5',
              asset: ZarAssetIdentity.currency('EUR'),
              quantity: '1',
              amountToman: BigInt.from(70000),
              actorId: actor,
              effectiveAt: at.add(const Duration(minutes: 8)),
              tradeId: 't-re',
              idempotencyKey: 'byp-re',
            )
            .allowed,
        isTrue,
      );

      // Re-disable then delivery of existing obligation still succeeds
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: disabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final dlv = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: obl.obligationId,
        quantity: obl.remainingQuantity,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 9)),
        transferControl: true,
        idempotencyKey: 'byp-dlv',
      );
      expect(dlv.allowed, isTrue);

      // Idempotent replay of accepted sale is not a new economic txn
      final replay = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'c1',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        amountToman: BigInt.from(700000),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 1)),
        tradeId: 't-ok',
        idempotencyKey: 'byp-sell-ok',
      );
      expect(replay.allowed, isTrue);

      db.close();
      dir.deleteSync(recursive: true);
    });
  });

  group('Fixture A — zero financial effects with file-backed SQLite', () {
    test('authorized config ops leave durable DB rows + reports unchanged', () async {
      final dir = Directory.systemTemp.createTempSync('e2a-fa');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      const ws = 'ws-e2a-a';
      const actor = 'owner-a';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 1, 10);
      final db = ZarAccountingSqlite.openFile(path);
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final w = ZarCanonicalLiveWriter(repo);
      w.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: eurQty,
        carryingCostToman: eurCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'a-eur',
      );
      w.postOpeningInventory(
        asset: ZarAssetIdentity.currency('USD'),
        quantity: usdQty,
        carryingCostToman: usdCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 1)),
        idempotencyKey: 'a-usd',
      );
      w.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: goldQty,
        carryingCostToman: goldCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 2)),
        unit: 'g',
        idempotencyKey: 'a-gold',
      );

      void assertBooks(ZarAccountingLedgerStore store) {
        final r = ZarAccountingReports(store);
        expect(r.trialBalance().isBalanced, isTrue);
        expect(r.balanceSheet().totalAssets, expectedBook);
        expect(r.balanceSheet().totalLiabilities, BigInt.zero);
        expect(r.balanceSheet().totalEquity, expectedBook);
        expect(r.profitAndLoss().revenue, BigInt.zero);
        expect(r.profitAndLoss().cogs, BigInt.zero);
        expect(r.profitAndLoss().netProfit, BigInt.zero);
        expect(invRow(r, 'currency:EUR')!.ownedQuantity, eurQty);
        expect(invRow(r, 'currency:EUR')!.carryingCostToman, eurCarrying);
        expect(invRow(r, 'currency:USD')!.ownedQuantity, usdQty);
        expect(invRow(r, 'currency:USD')!.carryingCostToman, usdCarrying);
        expect(invRow(r, 'gold:750')!.ownedQuantity, goldQty);
        expect(invRow(r, 'gold:750')!.carryingCostToman, goldCarrying);
      }

      assertBooks(repo.memoryStore);
      final beforeDurable = durableDbCanonical(db, ws);
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final cfgCmds = ZarIndustryConfigurationCommands(repository: conf);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      var caps = ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
            ZarAssetIdentity.gold(fineness: '750'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const [
            'currency:EUR',
            'currency:USD',
            'gold:750',
          ],
        ),
      );
      caps = caps.withAccountingHistory(
        ZarIndustryTradingEligibility.accountingObservedAssetKeys(
          repo.memoryStore,
        ),
      );
      caps = caps.disableNewTradingButKeepHistory('currency:EUR');
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: caps,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      expect(durableDbCanonical(db, ws), beforeDurable);
      assertBooks(repo.memoryStore);
      expect(invRow(ZarAccountingReports(repo.memoryStore), 'currency:EUR')!
          .carryingCostToman, eurCarrying);

      caps = caps.copyWith(
        enabledActivities: {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
          ZarBusinessActivity.silver,
        },
        tradingAssets: caps.tradingAssets.copyWith(
          displayOrderKeys: const ['gold:750', 'currency:USD'],
        ),
      );
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: caps,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      expect(
        (await cfgCmds.saveUserPreferences(
          workspaceId: ws,
          actorUserId: actor,
          trustedPermissions: owner,
          preferences: ZarUserExperiencePreferences(
            experienceMode: ZarAccountingUiMode.professional,
          ),
          capabilities: caps,
        )).allowed,
        isTrue,
      );
      expect(durableDbCanonical(db, ws), beforeDurable);

      db.close();
      final db2 = ZarAccountingSqlite.openFile(path);
      final repo2 = ZarPersistentAccountingRepository(db: db2, workspaceId: ws);
      repo2.bootstrapLab(cashboxIds: const ['cash-a'], actorId: actor);
      expect(durableDbCanonical(db2, ws), beforeDurable);
      assertBooks(repo2.memoryStore);

      final conf2 = ZarSqliteIndustryConfigurationRepository(db2);
      final cfg2 = ZarIndustryConfigurationCommands(repository: conf2);
      final reloaded = await conf2.loadWorkspaceCapabilities(ws);
      final reEnabled = reloaded!.copyWith(
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
            ZarAssetIdentity.gold(fineness: '750'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const [
            'currency:EUR',
            'currency:USD',
            'gold:750',
          ],
        ),
      );
      expect(
        (await cfg2.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: reEnabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      expect(durableDbCanonical(db2, ws), beforeDurable);
      assertBooks(repo2.memoryStore);
      db2.close();
      dir.deleteSync(recursive: true);
    });
  });

  group('Fixture B — application command boundary + bypass + isolation', () {
    test('deny buy/sale incl. bypass; settle delivery; exact P&L + AR; other WS intact',
        () async {
      final dir = Directory.systemTemp.createTempSync('e2a-fb');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      const ws = 'ws-e2a-b';
      const otherWs = 'ws-e2a-b-other';
      const actor = 'owner-b';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 2, 9);
      final db = ZarAccountingSqlite.openFile(path);
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final other = bootLedger(db: db, workspaceId: otherWs, actorId: 'owner-o');
      ZarCanonicalLiveWriter(other).postOpeningInventory(
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '99',
        carryingCostToman: BigInt.from(9900),
        cashboxId: cash,
        actorId: 'owner-o',
        effectiveAt: at,
        idempotencyKey: 'other-open-usd',
      );
      final otherBefore = durableDbCanonical(db, otherWs);

      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final cmds = cmdsFor(repo, conf);
      final writer = ZarCanonicalLiveWriter(repo);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final cfgCmds = ZarIndustryConfigurationCommands(repository: conf);

      writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: bOpenEurQty,
        carryingCostToman: bOpenEurCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'b-open-eur',
      );

      final enabled = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('EUR')],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR'],
        ),
      ).withAccountingHistory(
        ZarIndustryTradingEligibility.accountingObservedAssetKeys(
          repo.memoryStore,
        ),
      );
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: enabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );

      final sell = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-b',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: bSellQty,
        amountToman: bSellAmount,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 5)),
        tradeId: 't-eur-sell',
        idempotencyKey: 'b-sell',
      );
      expect(sell.allowed, isTrue);
      final deliverObl = sell.value!.obligationsCreated.firstWhere(
        (o) =>
            o.assetIdentity.key == 'currency:EUR' &&
            o.direction == ZarObligationDirection.deliver,
      );
      expect(deliverObl.remainingQuantity, bSellQty);

      final dlv1 = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: deliverObl.obligationId,
        quantity: bPartialDelivery,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 10)),
        transferControl: true,
        idempotencyKey: 'b-dlv-partial',
      );
      expect(dlv1.allowed, isTrue);
      expect(
        repo.memoryStore.obligations[deliverObl.obligationId]!.remainingQuantity,
        bRemainingAfterPartial,
      );

      final disabled = enabled.disableNewTradingButKeepHistory('currency:EUR');
      final beforeDisable = durableDbCanonical(db, ws);
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: disabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      expect(durableDbCanonical(db, ws), beforeDisable);

      final deniedBuy = cmds.postPurchaseAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'sup-b',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 15)),
        tradeId: 't-eur-buy-denied',
        idempotencyKey: 'b-buy-denied',
      );
      final deniedSell = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-b2',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 16)),
        tradeId: 't-eur-sell-denied',
        idempotencyKey: 'b-sell-denied',
      );
      final deniedOmit = cmds.postPurchaseAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'sup-b2',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 17)),
        tradeId: 't-omit',
        idempotencyKey: 'b-omit',
      );
      final stale = ZarBusinessProfile(
        workspaceId: ws,
        capabilities: enabled,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      final deniedStale = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-b3',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 18)),
        tradeId: 't-stale',
        idempotencyKey: 'b-stale',
        industryProfile: stale,
      );
      expect(deniedBuy.allowed, isFalse);
      expect(deniedSell.allowed, isFalse);
      expect(deniedOmit.allowed, isFalse);
      expect(deniedStale.allowed, isFalse);
      expect(durableDbCanonical(db, ws), beforeDisable);

      final dlv2 = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: deliverObl.obligationId,
        quantity: bRemainingAfterPartial,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 20)),
        transferControl: true,
        idempotencyKey: 'b-dlv-rest',
      );
      expect(dlv2.allowed, isTrue);
      expect(
        repo.memoryStore.obligations[deliverObl.obligationId]!.remainingQuantity,
        '0',
      );

      final r = ZarAccountingReports(repo.memoryStore);
      expect(invRow(r, 'currency:EUR')!.ownedQuantity, bOwnedAfterSale);
      expect(invRow(r, 'currency:EUR')!.carryingCostToman, bCarryingAfterSale);
      expect(r.profitAndLoss().revenue, bSellAmount);
      expect(r.profitAndLoss().cogs, bCogs);
      expect(r.profitAndLoss().grossProfit, bGrossProfit);
      expect(r.profitAndLoss().netProfit, bGrossProfit);
      expect(r.balanceSheet().totalLiabilities, BigInt.zero);
      expect(r.balanceSheet().totalAssets, bAssetsEquity);
      expect(r.balanceSheet().totalEquity, bAssetsEquity);

      final bal = const ZarCanonicalCustomerBalance().project(
        store: repo.memoryStore,
        personId: 'cust-b',
        scope: ZarAccountingEffectScope.operational,
      );
      expect(bal.receivableToman, bSellAmount);

      expect(durableDbCanonical(db, otherWs), otherBefore);
      expect(
        invRow(ZarAccountingReports(other.memoryStore), 'currency:USD')!
            .ownedQuantity,
        '99',
      );

      // Memory fingerprint remains useful semantic aid (not durable-row claim).
      expect(memorySemanticFingerprint(repo.memoryStore), isNotEmpty);

      db.close();
      dir.deleteSync(recursive: true);
    });
  });

  group('Quick Add industry enforcement (actual postQuickAdd path)', () {
    test('disabled EUR Quick Add denied; opsWriter skipped; USD ok; delivery ok; re-enable',
        () async {
      final dir = Directory.systemTemp.createTempSync('e2a-qa');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      final db = ZarAccountingSqlite.openFile(path);
      const ws = 'ws-qa';
      const actor = 'owner-qa';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 14, 15);
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final cmds = cmdsFor(repo, conf);
      final writer = ZarCanonicalLiveWriter(repo);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final cfgCmds = ZarIndustryConfigurationCommands(repository: conf);

      writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '100',
        carryingCostToman: BigInt.from(6000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'qa-open-eur',
      );
      writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '50',
        carryingCostToman: BigInt.from(3000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(seconds: 1)),
        idempotencyKey: 'qa-open-usd',
      );

      final enabled = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR', 'currency:USD'],
        ),
      ).withAccountingHistory(
        ZarIndustryTradingEligibility.accountingObservedAssetKeys(
          repo.memoryStore,
        ),
      );
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: enabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );

      // Seed a sale+partial delivery while EUR enabled so later obligation settle works.
      final seedSale = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-qa',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        amountToman: BigInt.from(700000),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 1)),
        tradeId: 'qa-seed-sell',
        idempotencyKey: 'qa-seed-sell',
      );
      expect(seedSale.allowed, isTrue);
      final seedObl = seedSale.value!.obligationsCreated.firstWhere(
        (o) => o.direction == ZarObligationDirection.deliver,
      );

      final disabled = enabled.disableNewTradingButKeepHistory('currency:EUR');
      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: disabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final before = durableDbCanonical(db, ws);
      var opsInvoked = false;

      ZarFinancialCommandResult<ZarQuickAddPostingSummary> qa({
        required String op,
        required String code,
        required String opsId,
        String delivered = '',
        BigInt? settled,
      }) =>
          cmds.postQuickAdd(
            permissions: owner,
            workspaceId: ws,
            opsDocumentId: opsId,
            operation: op,
            assetLabel: 'ارز',
            personId: 'p-qa',
            amount: '1',
            currencyCode: code,
            goldFineness: null,
            totalToman: BigInt.from(100000),
            cashboxId: cash,
            actorId: actor,
            effectiveAt: at.add(const Duration(minutes: 5)),
            deliveredQuantity: delivered,
            settledToman: settled,
            opsWriter: () => opsInvoked = true,
          );

      final buyDenied = qa(op: 'خرید', code: 'EUR', opsId: 'qa-buy-eur');
      expect(buyDenied.allowed, isFalse);
      expect(buyDenied.denialCode, 'industry_asset_unavailable');
      expect(opsInvoked, isFalse);

      final sellDenied = qa(op: 'فروش', code: 'EUR', opsId: 'qa-sell-eur');
      expect(sellDenied.allowed, isFalse);
      expect(opsInvoked, isFalse);

      final combinedDenied = qa(
        op: 'فروش',
        code: 'EUR',
        opsId: 'qa-combo-eur',
        delivered: '1',
        settled: BigInt.from(100000),
      );
      expect(combinedDenied.allowed, isFalse);
      expect(opsInvoked, isFalse);
      expect(durableDbCanonical(db, ws), before);

      final usdOk = qa(op: 'فروش', code: 'USD', opsId: 'qa-sell-usd');
      expect(usdOk.allowed, isTrue);
      expect(opsInvoked, isTrue);

      final afterUsd = durableDbCanonical(db, ws);
      expect(afterUsd != before, isTrue);

      final dlv = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: seedObl.obligationId,
        quantity: seedObl.remainingQuantity,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 10)),
        transferControl: true,
        idempotencyKey: 'qa-dlv-existing',
      );
      expect(dlv.allowed, isTrue);

      // Disable USD then exact agreement-only replay of prior USD sale succeeds
      // without opsWriter (complete identical replay under restriction).
      expect(
        (await cfgCmds.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          assetKey: 'currency:USD',
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final beforeUsdReplay = durableDbCanonical(db, ws);
      opsInvoked = false;
      final replayUsd = cmds.postQuickAdd(
        permissions: owner,
        workspaceId: ws,
        opsDocumentId: 'qa-sell-usd',
        operation: 'فروش',
        assetLabel: 'ارز',
        personId: 'p-qa',
        amount: '1',
        currencyCode: 'USD',
        goldFineness: null,
        totalToman: BigInt.from(100000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 5)),
        opsWriter: () => opsInvoked = true,
      );
      expect(replayUsd.allowed, isTrue);
      expect(opsInvoked, isFalse);
      expect(durableDbCanonical(db, ws), beforeUsdReplay);

      expect(
        (await cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: enabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      opsInvoked = false;
      final reBuy = qa(op: 'خرید', code: 'EUR', opsId: 'qa-rebuy-eur');
      expect(reBuy.allowed, isTrue);
      expect(opsInvoked, isTrue);

      db.close();
      dir.deleteSync(recursive: true);
    });

    test('shell source keeps cmds.postQuickAdd as Quick Add boundary', () {
      final src = File('lib/repository_phase_a2_app_v2.dart').readAsStringSync();
      expect(src.contains('cmds.postQuickAdd'), isTrue);
      expect(src.contains('industryAuthority: _localIndustryTradingAuthority()'), isTrue);
      expect(src.contains('!posted.allowed'), isTrue);
    });
  });

  group('disableAsset authorization + authoritative config', () {
    test('owner disable; member/revoked/foreign/unsupported denied; stale cannot restore',
        () async {
      final dir = Directory.systemTemp.createTempSync('e2a-dis');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      final db = ZarAccountingSqlite.openFile(path);
      const ws = 'ws-dis';
      const actor = 'owner-dis';
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final cfg = ZarIndustryConfigurationCommands(repository: conf);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        carryingCostToman: BigInt.from(10),
        cashboxId: 'cash-a',
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 12, 14),
        idempotencyKey: 'dis-open',
      );
      final financeBefore = durableDbCanonical(db, ws);

      final both = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR', 'currency:USD'],
        ),
      );
      expect(
        (await cfg.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: both,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );

      // 1) Owner disables active EUR.
      final disabled = await cfg.disableAssetForNewTrading(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: owner,
        assetKey: 'currency:EUR',
        boundUserId: actor,
      );
      expect(disabled.allowed, isTrue);
      expect(
        disabled.value!.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')),
        isFalse,
      );
      final restricted = disabled.value!;
      final configBefore = jsonEncode(restricted.toMap());

      // 2–5) Denied actors — including absent-asset branch.
      final member = ZarUserPermissionSnapshot.fromMembership(
        userId: 'member-1',
        workspaceId: ws,
        expectedWorkspaceId: ws,
        role: 'member',
        isActiveMember: true,
      );
      expect(
        (await cfg.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: 'member-1',
          trustedPermissions: member,
          assetKey: 'currency:GBP',
          boundUserId: actor,
          current: both,
        )).allowed,
        isFalse,
      );
      expect(
        (await cfg.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: ZarUserPermissionSnapshot.denied(actor),
          assetKey: 'currency:GBP',
          boundUserId: actor,
        )).allowed,
        isFalse,
      );
      expect(
        (await cfg.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: ZarUserPermissionSnapshot.localOwner(
            userId: actor,
            workspaceId: 'ws-other',
          ),
          assetKey: 'currency:GBP',
          boundUserId: actor,
        )).allowed,
        isFalse,
      );
      expect(
        (await cfg.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: 'viewer-1',
          trustedPermissions: ZarUserPermissionSnapshot.fromMembership(
            userId: 'viewer-1',
            workspaceId: ws,
            expectedWorkspaceId: ws,
            role: 'viewer',
            isActiveMember: true,
          ),
          assetKey: 'currency:GBP',
          boundUserId: actor,
        )).allowed,
        isFalse,
      );

      expect(
        jsonEncode((await conf.loadWorkspaceCapabilities(ws))!.toMap()),
        configBefore,
      );
      expect(durableDbCanonical(db, ws), financeBefore);

      // 6) Stale caller snapshot must not restore EUR while disabling USD.
      final staleBoth = both;
      final afterStale = await cfg.disableAssetForNewTrading(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: owner,
        assetKey: 'currency:USD',
        boundUserId: actor,
        current: staleBoth,
      );
      expect(afterStale.allowed, isTrue);
      expect(
        afterStale.value!.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')),
        isFalse,
      );
      expect(
        afterStale.value!.tradingAssets.isEnabled(ZarAssetIdentity.currency('USD')),
        isFalse,
      );

      // Authorized absent-asset no-op does not invent history keys.
      final histBefore = afterStale.value!.historicallySeenAssetKeys;
      final noop = await cfg.disableAssetForNewTrading(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: owner,
        assetKey: 'currency:JPY',
        boundUserId: actor,
      );
      expect(noop.allowed, isTrue);
      expect(noop.value!.historicallySeenAssetKeys, histBefore);
      expect(durableDbCanonical(db, ws), financeBefore);

      db.close();
      dir.deleteSync(recursive: true);
    });
  });

  group('compound Quick Add exact replay identity', () {
    int pendingOutboxCount(ZarAccountingSqlite db) {
      final rows = db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      );
      return rows.first['c'] as int;
    }

    int dealCount(ZarAccountingSqlite db) {
      final rows = db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_deals',
      );
      return rows.first['c'] as int;
    }

    String dealsCanonical(ZarAccountingSqlite db) {
      final rows = db.rawDatabase.select(
        'SELECT id, type, total_toman, currency_code, currency_minor_units '
        'FROM zar_deals ORDER BY id',
      );
      return jsonEncode([
        for (final r in rows)
          {
            'id': r['id'],
            'type': r['type'],
            'total_toman': r['total_toman'],
            'currency_code': r['currency_code'],
            'currency_minor_units': r['currency_minor_units'],
          },
      ]);
    }

    Map<String, int> ledgerCounts(ZarAccountingLedgerStore store) => {
          'events': store.events.length,
          'journals': store.journals.length,
          'movements': store.movements.length,
          'obligations': store.obligations.length,
        };

    void expectFrozen({
      required ZarAccountingSqlite db,
      required ZarPersistentAccountingRepository repo,
      required String ws,
      required String durable,
      required int outbox,
      required int deals,
      required String dealsCanon,
      required Map<String, int> counts,
      required bool opsInvoked,
    }) {
      expect(opsInvoked, isFalse);
      expect(durableDbCanonical(db, ws), durable);
      expect(pendingOutboxCount(db), outbox);
      expect(dealCount(db), deals);
      expect(dealsCanonical(db), dealsCanon);
      expect(ledgerCounts(repo.memoryStore), counts);
    }

    Future<void> runExactIdentityMatrix({
      required String sideLabel,
      required String operation,
      required String personId,
      required bool isBuy,
    }) async {
      final dir = Directory.systemTemp.createTempSync('e2a-cmp-$sideLabel');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      var db = await ZarAccountingSqlite.openUnifiedFile(path);
      const ws = 'ws-compound';
      const actor = 'owner-c';
      const cash = 'main';
      final at = DateTime.utc(2026, 12, 14, 18);
      final effective = at.add(const Duration(minutes: 1));

      ZarPersistentAccountingRepository openRepo(ZarAccountingSqlite database) {
        final r = ZarPersistentAccountingRepository(
          db: database,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        // bootstrapLab hydrates from SQLite when accounts already exist.
        r.bootstrapLab(cashboxIds: const [cash], actorId: actor);
        return r;
      }

      var repo = openRepo(db);
      db.rawDatabase.execute(
        '''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('$personId', 'P', 0, 1, 1, '$actor')
''',
      );
      var conf = ZarSqliteIndustryConfigurationRepository(db);
      var cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
        ),
      );
      final writer = ZarCanonicalLiveWriter(repo);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final cfg = ZarIndustryConfigurationCommands(repository: conf);

      writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '200',
        carryingCostToman: BigInt.from(12000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'cmp-open-$sideLabel',
      );

      final enabled = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('EUR')],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR'],
        ),
      ).withAccountingHistory(const ['currency:EUR']);
      expect(
        (await cfg.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: enabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );

      void Function() opsWriterFor(String opsId) => () {
            repo.insertOpsDealRaw(
              id: opsId,
              businessId: ws,
              type: isBuy ? 'buy' : 'sell',
              personId: personId,
              assetType: 'currency',
              currencyCode: 'EUR',
              currencyMinorUnits: 1000,
              currencyMinorUnitScale: 2,
              pricingKind: 'currency',
              totalToman: 700000,
              dealAtMicros: 1,
              status: 'active',
              createdBy: actor,
              createdAtMicros: 1,
              updatedAtMicros: 1,
              cashboxId: cash,
            );
          };

      ZarFinancialCommandResult<ZarQuickAddPostingSummary> qa({
        required String opsId,
        String delivered = '',
        BigInt? settled,
        BigInt? total,
        String amount = '10',
        required void Function() onOps,
      }) =>
          cmds.postQuickAdd(
            permissions: owner,
            workspaceId: ws,
            opsDocumentId: opsId,
            operation: operation,
            assetLabel: 'ارز',
            personId: personId,
            amount: amount,
            currencyCode: 'EUR',
            goldFineness: null,
            totalToman: total ?? BigInt.from(700000),
            cashboxId: cash,
            actorId: actor,
            effectiveAt: effective,
            deliveredQuantity: delivered,
            settledToman: settled,
            opsWriter: onOps,
          );

      Future<void> disableEur() async {
        expect(
          (await cfg.disableAssetForNewTrading(
            workspaceId: ws,
            actorId: actor,
            trustedPermissions: owner,
            assetKey: 'currency:EUR',
            boundUserId: actor,
          )).allowed,
          isTrue,
        );
      }

      Future<void> enableEur() async {
        expect(
          (await cfg.saveWorkspaceCapabilities(
            workspaceId: ws,
            actorId: actor,
            trustedPermissions: owner,
            capabilities: enabled,
            boundUserId: actor,
          )).allowed,
          isTrue,
        );
      }

      // --- Agreement-only → identical replay ---
      var ops = false;
      final agree = qa(opsId: 'cmp-agree', onOps: () {
        ops = true;
        opsWriterFor('cmp-agree')();
      });
      expect(agree.allowed, isTrue, reason: '$sideLabel agree');
      expect(ops, isTrue);
      expect(agree.value!.receipts, hasLength(1));
      expect(agree.value!.receipts.single.replayed, isFalse);
      expect(dealCount(db), 1);
      final tradeObl = agree.value!.receipts.single.obligationsCreated
          .firstWhere(
            (o) =>
                o.assetIdentity.key == 'currency:EUR' &&
                o.direction ==
                    (isBuy
                        ? ZarObligationDirection.receive
                        : ZarObligationDirection.deliver),
          );

      await disableEur();
      var durable = durableDbCanonical(db, ws);
      var outbox = pendingOutboxCount(db);
      var deals = dealCount(db);
      var dealsCanon = dealsCanonical(db);
      var counts = ledgerCounts(repo.memoryStore);

      ops = false;
      final replayAgree = qa(opsId: 'cmp-agree', onOps: () {
        ops = true;
        opsWriterFor('cmp-agree-dup')();
      });
      expect(replayAgree.allowed, isTrue, reason: '$sideLabel agree replay');
      expect(replayAgree.value!.receipts.single.replayed, isTrue);
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // --- Agreement-only → added delivery / prepay|advance ---
      for (final case_ in <({String label, String d, BigInt? s})>[
        (label: 'add-delivery', d: '10', s: null),
        (
          label: 'add-money',
          d: '',
          s: BigInt.from(100000),
        ),
      ]) {
        ops = false;
        final ext = qa(
          opsId: 'cmp-agree',
          delivered: case_.d,
          settled: case_.s,
          onOps: () {
            ops = true;
            opsWriterFor('cmp-agree-ext')();
          },
        );
        expect(ext.allowed, isFalse, reason: '$sideLabel ${case_.label}');
        expect(ext.denialCode, 'industry_compound_conflict');
        expectFrozen(
          db: db,
          repo: repo,
          ws: ws,
          durable: durable,
          outbox: outbox,
          deals: deals,
          dealsCanon: dealsCanon,
          counts: counts,
          opsInvoked: ops,
        );
      }

      // --- Full compound → identical replay; subset rejected ---
      await enableEur();
      ops = false;
      final compound = qa(
        opsId: 'cmp-full',
        delivered: '10',
        settled: BigInt.from(700000),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-full')();
        },
      );
      expect(compound.allowed, isTrue, reason: '$sideLabel full');
      expect(ops, isTrue);
      expect(compound.value!.receipts.length, greaterThan(1));
      expect(dealCount(db), 2);

      await disableEur();
      durable = durableDbCanonical(db, ws);
      outbox = pendingOutboxCount(db);
      deals = dealCount(db);
      dealsCanon = dealsCanonical(db);
      counts = ledgerCounts(repo.memoryStore);

      ops = false;
      final replayFull = qa(
        opsId: 'cmp-full',
        delivered: '10',
        settled: BigInt.from(700000),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-full-dup')();
        },
      );
      expect(replayFull.allowed, isTrue, reason: '$sideLabel full replay');
      expect(replayFull.value!.receipts.every((r) => r.replayed), isTrue);
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // Subset: agreement-only against full compound (review counterexample).
      ops = false;
      final subset = qa(
        opsId: 'cmp-full',
        onOps: () {
          ops = true;
          opsWriterFor('cmp-full-subset')();
        },
      );
      expect(subset.allowed, isFalse, reason: '$sideLabel full→subset');
      expect(subset.denialCode, 'industry_compound_conflict');
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // Changed delivery quantity / settlement amount under same child keys.
      for (final case_ in <({String label, String d, BigInt? s})>[
        (label: 'qty-change', d: '9', s: BigInt.from(700000)),
        (label: 'settle-change', d: '10', s: BigInt.from(500000)),
      ]) {
        ops = false;
        final bad = qa(
          opsId: 'cmp-full',
          delivered: case_.d,
          settled: case_.s,
          onOps: () {
            ops = true;
            opsWriterFor('cmp-full-bad')();
          },
        );
        expect(bad.allowed, isFalse, reason: '$sideLabel ${case_.label}');
        expect(bad.denialCode, 'industry_compound_conflict');
        expectFrozen(
          db: db,
          repo: repo,
          ws: ws,
          durable: durable,
          outbox: outbox,
          deals: deals,
          dealsCanon: dealsCanon,
          counts: counts,
          opsInvoked: ops,
        );
      }

      // --- Prepayment/advance → agreement-only subset ---
      await enableEur();
      ops = false;
      final moneyOnly = qa(
        opsId: 'cmp-money',
        settled: BigInt.from(100000),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-money')();
        },
      );
      expect(moneyOnly.allowed, isTrue, reason: '$sideLabel money');
      expect(ops, isTrue);

      await disableEur();
      durable = durableDbCanonical(db, ws);
      outbox = pendingOutboxCount(db);
      deals = dealCount(db);
      dealsCanon = dealsCanonical(db);
      counts = ledgerCounts(repo.memoryStore);

      ops = false;
      final moneySubset = qa(
        opsId: 'cmp-money',
        onOps: () {
          ops = true;
          opsWriterFor('cmp-money-subset')();
        },
      );
      expect(moneySubset.allowed, isFalse, reason: '$sideLabel money→subset');
      expect(moneySubset.denialCode, 'industry_compound_conflict');
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // Identical money compound replay still allowed.
      ops = false;
      final moneyReplay = qa(
        opsId: 'cmp-money',
        settled: BigInt.from(100000),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-money-dup')();
        },
      );
      expect(moneyReplay.allowed, isTrue, reason: '$sideLabel money replay');
      expect(moneyReplay.value!.receipts.every((r) => r.replayed), isTrue);
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // --- Delivery → substituted prepayment/advance ---
      await enableEur();
      ops = false;
      final dlvOnly = qa(
        opsId: 'cmp-dlv',
        delivered: '10',
        onOps: () {
          ops = true;
          opsWriterFor('cmp-dlv')();
        },
      );
      expect(dlvOnly.allowed, isTrue, reason: '$sideLabel dlv');
      expect(ops, isTrue);

      await disableEur();
      durable = durableDbCanonical(db, ws);
      outbox = pendingOutboxCount(db);
      deals = dealCount(db);
      dealsCanon = dealsCanonical(db);
      counts = ledgerCounts(repo.memoryStore);

      ops = false;
      final substituted = qa(
        opsId: 'cmp-dlv',
        settled: BigInt.from(100000),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-dlv-sub')();
        },
      );
      expect(substituted.allowed, isFalse, reason: '$sideLabel dlv→money');
      expect(substituted.denialCode, 'industry_compound_conflict');
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // Root amount change under restriction (same key set, different FP).
      ops = false;
      final fpConflict = qa(
        opsId: 'cmp-agree',
        total: BigInt.from(999999),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-agree-fp')();
        },
      );
      expect(fpConflict.allowed, isFalse, reason: '$sideLabel fp conflict');
      expect(fpConflict.denialCode, 'industry_compound_conflict');
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      // Explicit fulfillment of existing agreement obligation after disable.
      final rem = repo.memoryStore.obligations[tradeObl.obligationId]!;
      expect(rem.remainingQuantity, '10');
      final explicit = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: tradeObl.obligationId,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 20)),
        transferControl: true,
        settleAmountToman: BigInt.from(700000),
        settleCashboxId: cash,
        idempotencyKey: 'cmp-explicit-dlv-$sideLabel',
      );
      expect(explicit.allowed, isTrue, reason: '$sideLabel explicit dlv');
      expect(
        repo.memoryStore.obligations[tradeObl.obligationId]!.remainingQuantity,
        '0',
      );

      // Re-enable → legitimate fresh trade.
      await enableEur();
      final outboxBeforeFresh = pendingOutboxCount(db);
      ops = false;
      final fresh = qa(
        opsId: 'cmp-fresh',
        onOps: () {
          ops = true;
          opsWriterFor('cmp-fresh')();
        },
      );
      expect(fresh.allowed, isTrue, reason: '$sideLabel fresh');
      expect(ops, isTrue);
      expect(fresh.value!.receipts.single.replayed, isFalse);
      expect(pendingOutboxCount(db), greaterThan(outboxBeforeFresh));
      expect(dealCount(db), greaterThan(deals));

      // SQLite close/reopen: exact full-compound replay still frozen.
      // (Not claimed as full OS/device restart.)
      await disableEur();
      durable = durableDbCanonical(db, ws);
      outbox = pendingOutboxCount(db);
      deals = dealCount(db);
      dealsCanon = dealsCanonical(db);
      await db.closeAsync();

      db = await ZarAccountingSqlite.openUnifiedFile(path);
      repo = openRepo(db);
      conf = ZarSqliteIndustryConfigurationRepository(db);
      cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
        ),
      );
      counts = ledgerCounts(repo.memoryStore);
      ops = false;
      final reopenReplay = qa(
        opsId: 'cmp-full',
        delivered: '10',
        settled: BigInt.from(700000),
        onOps: () {
          ops = true;
          opsWriterFor('cmp-full-reopen')();
        },
      );
      expect(reopenReplay.allowed, isTrue, reason: '$sideLabel reopen replay');
      expect(reopenReplay.value!.receipts.every((r) => r.replayed), isTrue);
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      ops = false;
      final reopenSubset = qa(
        opsId: 'cmp-full',
        onOps: () {
          ops = true;
          opsWriterFor('cmp-full-reopen-subset')();
        },
      );
      expect(reopenSubset.allowed, isFalse, reason: '$sideLabel reopen subset');
      expect(reopenSubset.denialCode, 'industry_compound_conflict');
      expectFrozen(
        db: db,
        repo: repo,
        ws: ws,
        durable: durable,
        outbox: outbox,
        deals: deals,
        dealsCanon: dealsCanon,
        counts: counts,
        opsInvoked: ops,
      );

      await db.closeAsync();
    }

    test('SELL exact compound identity matrix + SQLite reopen', () async {
      await runExactIdentityMatrix(
        sideLabel: 'sell',
        operation: 'فروش',
        personId: 'cust-c',
        isBuy: false,
      );
    });

    test('BUY exact compound identity matrix + SQLite reopen', () async {
      await runExactIdentityMatrix(
        sideLabel: 'buy',
        operation: 'خرید',
        personId: 'sup-c',
        isBuy: true,
      );
    });

    test('opsDocumentId namespace rejects colon; zarNewId never emits colon', () async {
      for (var i = 0; i < 32; i++) {
        expect(zarNewId('n'), isNot(contains(':')));
        expect(zarNewId('deal'), isNot(contains(':')));
      }
      expect(
        () => ZarQuickAddCompoundPlanner.rootFor('deal:with:colon'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ZarQuickAddCompoundPlanner.rootFor(''),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ZarQuickAddCompoundPlanner.persistedKeys(
          ZarAccountingLedgerStore(workspaceId: 'ws-ns'),
          'id:bad',
        ),
        throwsA(isA<FormatException>()),
      );

      final db = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(() async => db.closeAsync());
      const ws = 'ws-ns-gate';
      const actor = 'owner-ns';
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
        enqueueOutbox: true,
      )..bootstrapLab(cashboxIds: const ['main'], actorId: actor);
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
        ),
      );
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final denied = cmds.postQuickAdd(
        permissions: owner,
        workspaceId: ws,
        opsDocumentId: 'ops:with:colon',
        operation: 'فروش',
        assetLabel: 'ارز',
        personId: 'p-ns',
        amount: '1',
        currencyCode: 'USD',
        goldFineness: null,
        totalToman: BigInt.from(1000),
        cashboxId: 'main',
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 12, 14, 20),
        opsWriter: () {},
      );
      expect(denied.allowed, isFalse);
      expect(denied.denialCode, 'domain_rejected');
      expect(denied.denialFa, contains('دو نقطه'));
    });
  });
}
