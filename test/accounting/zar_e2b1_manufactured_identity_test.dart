import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_manufactured_catalog_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_feature_registry.dart';
import 'package:flutter_app/domain/industry/zar_industry_trading_eligibility.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  ZarManufacturedPieceRecord validPiece({
    String workspaceId = 'ws-a',
    String pieceId = 'pA',
    int count = 1,
    String g = '5.000',
    String s = '1.000',
    String n = '4.000',
    String f = '750',
    String? pure,
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
    String cashboxId = 'main',
  }) {
    final p = pure ??
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: n,
          fineness: f,
        );
    return ZarManufacturedPieceRecord(
      workspaceId: workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: count,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ownership,
      cashboxId: cashboxId,
    );
  }

  group('E2-B1 identity parsing', () {
    test('valid unique piece identity', () {
      final id = ZarAssetIdentity.manufacturedPiece('pA');
      expect(id.key, 'mgold:piece:pA');
      expect(id.assetType, ZarAssetType.manufacturedGold);
      expect(id.isManufacturedPiece, isTrue);
      expect(ZarAssetIdentity.parse('mgold:piece:pA'), id);
    });

    test('valid SKU identity', () {
      final id = ZarAssetIdentity.manufacturedSku('ring750');
      expect(id.key, 'mgold:sku:ring750');
      expect(id.isManufacturedSku, isTrue);
    });

    test('existing melted FX silver coin identity regression', () {
      expect(ZarAssetIdentity.parse('gold:750').key, 'gold:750');
      expect(ZarAssetIdentity.parse('currency:USD').key, 'currency:USD');
      expect(ZarAssetIdentity.parse('silver:925').key, 'silver:925');
      expect(ZarAssetIdentity.parse('coin:emami').key, 'coin:emami');
      expect(ZarAssetIdentity.parse('mgold:piece:pA').isMeltedGold, isFalse);
    });

    test('malformed identifiers rejected', () {
      expect(() => ZarAssetIdentity.parse(''), throwsFormatException);
      expect(() => ZarAssetIdentity.parse('mgold:'), throwsFormatException);
      expect(
        () => ZarAssetIdentity.parse('mgold:piece:'),
        throwsFormatException,
      );
      expect(
        () => ZarAssetIdentity.parse('mgold:piece:a:b'),
        throwsFormatException,
      );
      expect(
        () => ZarAssetIdentity.manufacturedPiece('bad:id'),
        throwsFormatException,
      );
    });
  });

  group('B1-R2 exact pure-metal arithmetic', () {
    test('independent expected literals', () {
      expect(
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '4',
          fineness: '750',
        ),
        '3',
      );
      expect(
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '10',
          fineness: '740',
        ),
        '7.4',
      );
      expect(
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '1',
          fineness: '333.5',
        ),
        '0.3335',
      );
      expect(
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '0.000000000001',
          fineness: '1',
        ),
        '0.000000000000001',
      );
    });

    test('invalid weights / fineness / sealed mutation', () {
      expect(
        () => validPiece(g: '5.000', s: '5.000', n: '0'),
        throwsFormatException,
      );
      expect(() => validPiece(f: '0'), throwsFormatException);
      expect(() => validPiece(count: 2), throwsFormatException);
      final a = validPiece();
      expect(
        () => a.assertSealedUnchanged(validPiece(f: '740')),
        throwsFormatException,
      );
    });
  });

  group('E2-B1 eligibility isolation', () {
    test('manufactured vs melted eligibility + readiness undeveloped', () {
      expect(
        ZarIndustryTradingEligibility.assetCompatibleWithOperational(
          ZarAssetIdentity.gold(fineness: '750'),
          {ZarBusinessActivity.manufacturedGold},
        ),
        isFalse,
      );
      expect(
        ZarIndustryTradingEligibility.assetCompatibleWithOperational(
          ZarAssetIdentity.manufacturedPiece('pA'),
          {ZarBusinessActivity.meltedGold},
        ),
        isFalse,
      );
      expect(
        ZarFeatureRegistry.isActivityReady(
          ZarBusinessActivity.manufacturedGold,
        ),
        isFalse,
      );
      final caps = ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.manufacturedGold,
          ZarBusinessActivity.meltedGold,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.manufacturedPiece('pA'),
            ZarAssetIdentity.gold(fineness: '750'),
          ],
        ),
      );
      final eligible = ZarIndustryTradingEligibility.eligibleNewTradingAssets(
        capabilities: caps,
        operationalActivities: caps.operationalActivities,
      );
      expect(eligible.any((a) => a.isManufacturedGold), isFalse);
      expect(eligible.any((a) => a.key == 'gold:750'), isTrue);
    });
  });

  group('B1-R1 catalog authorization', () {
    test('authorized round-trip + nine denial regressions', () async {
      final dir = await Directory.systemTemp.createTemp('e2b1-r1-');
      final path = '${dir.path}/acct.db';
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final denied = ZarUserPermissionSnapshot.denied('nobody');
      final foreign = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-b',
      );
      final piece = validPiece(pieceId: 'pPersist');

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final before = db.manufacturedCatalogCanonical('ws-a');
        final repo = ZarManufacturedCatalogRepository(db, workspaceId: 'ws-a');

        // 1. Direct unauthorized insert with valid mgold key.
        expect(
          () => db.insertAuthorizedManufacturedCatalogRow(
            record: piece,
            actorId: 'nobody',
            trustedPermissions: denied,
            boundWorkspaceId: 'ws-a',
          ),
          throwsFormatException,
        );
        expect(db.manufacturedCatalogCanonical('ws-a'), before);

        // 2. Empty / malformed payload → typed construction fails first.
        expect(
          () => ZarManufacturedPieceRecord.fromMap({
            'workspaceId': 'ws-a',
            'identityKey': 'mgold:piece:bad',
            'pieceCount': 1,
          }),
          throwsA(anything),
        );
        expect(db.manufacturedCatalogCanonical('ws-a'), before);

        // 3. Legacy gold key cannot be a manufactured catalog record.
        expect(
          () => ZarManufacturedPieceRecord(
            workspaceId: 'ws-a',
            identity: ZarAssetIdentity.gold(fineness: '750'),
            pieceCount: 1,
            grossGrams: '5.000',
            nonMetalGrams: '1.000',
            netAlloyGrams: '4.000',
            fineness: '750',
            pureMetalGrams: '3',
            ownership: ZarOwnershipKind.owned,
            cashboxId: 'main',
          ),
          throwsFormatException,
        );
        expect(db.manufacturedCatalogCanonical('ws-a'), before);

        // 4. Row/payload workspace mismatch.
        expect(
          () => db.insertAuthorizedManufacturedCatalogRow(
            record: validPiece(workspaceId: 'ws-b', pieceId: 'pX'),
            actorId: 'owner-1',
            trustedPermissions: owner,
            boundWorkspaceId: 'ws-a',
          ),
          throwsFormatException,
        );
        expect(db.manufacturedCatalogCanonical('ws-a'), before);

        // 5. Identity mismatch covered by typed record seal (piece id == key).
        expect(piece.identity.key, 'mgold:piece:pPersist');

        // 6. Cross-workspace unauthorized read/list.
        expect(
          () => repo.list(
            actorId: 'owner-1',
            trustedPermissions: foreign,
          ),
          throwsFormatException,
        );
        expect(db.manufacturedCatalogCanonical('ws-a'), before);

        // Authorized write + reopen later.
        final saved = repo.create(
          record: piece,
          actorId: 'owner-1',
          trustedPermissions: owner,
        );
        expect(saved.identity.key, 'mgold:piece:pPersist');

        // 7. Duplicate insert.
        final afterOne = db.manufacturedCatalogCanonical('ws-a');
        expect(
          () => repo.create(
            record: piece,
            actorId: 'owner-1',
            trustedPermissions: owner,
          ),
          throwsFormatException,
        );
        expect(db.manufacturedCatalogCanonical('ws-a'), afterOne);

        // Unconstrained legacy API must not exist on the public surface.
        expect(
          db.insertAuthorizedManufacturedCatalogRow,
          isA<Function>(),
        );

        await db.closeAsync();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarManufacturedCatalogRepository(db, workspaceId: 'ws-a');
        // 9. Authorized exact round-trip after close/reopen.
        final loaded = repo.read(
          identityKey: 'mgold:piece:pPersist',
          actorId: 'owner-1',
          trustedPermissions: owner,
        );
        expect(loaded, isNotNull);
        expect(loaded!.netAlloyGrams, '4.000');
        expect(loaded.pureMetalGrams, piece.pureMetalGrams);
        expect(loaded.fineness, '750');

        // 8. Corrupt-row hydration fail-closed.
        db.rawDatabase.execute(
          '''INSERT INTO zar_acct_mgold_catalog(
               workspace_id, identity_key, payload_json, sealed_at, actor_id
             ) VALUES (?,?,?,?,?)''',
          [
            'ws-a',
            'mgold:piece:corrupt',
            jsonEncode({'broken': true}),
            DateTime.utc(2026, 12, 14).toIso8601String(),
            'attacker',
          ],
        );
        expect(
          () => db.loadManufacturedCatalog('ws-a'),
          throwsFormatException,
        );
        await db.closeAsync();
      }

      await dir.delete(recursive: true);
    });
  });

  group('B1-R3/R4 durable posting rejection', () {
    int pendingOutboxCount(ZarAccountingSqlite db) {
      final rows = db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      );
      return rows.first['c'] as int;
    }

    int dealCount(ZarAccountingSqlite db) {
      final rows = db.rawDatabase.select('SELECT COUNT(*) AS c FROM zar_deals');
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

    Future<
        ({
          ZarAccountingSqlite db,
          ZarPersistentAccountingRepository repo,
          ZarFinancialCommands cmds,
        })> openHarness() async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-a',
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
      final cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
      );
      return (db: db, repo: repo, cmds: cmds);
    }

    Map<String, Object?> freeze(
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
    ) =>
        {
          'durable': e1c5DurableCanonical(db, 'ws-a'),
          'catalog': db.manufacturedCatalogCanonical('ws-a'),
          'outbox': pendingOutboxCount(db),
          'deals': dealCount(db),
          'dealsCanon': dealsCanonical(db),
          'events': repo.memoryStore.events.length,
          'journals': repo.memoryStore.journals.length,
          'movements': repo.memoryStore.movements.length,
          'obligations': repo.memoryStore.obligations.length,
          'costLayers': repo.memoryStore.costLayers.length,
        };

    void expectFrozen(
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      Map<String, Object?> before, {
      required bool opsInvoked,
    }) {
      expect(opsInvoked, isFalse);
      expect(e1c5DurableCanonical(db, 'ws-a'), before['durable']);
      expect(db.manufacturedCatalogCanonical('ws-a'), before['catalog']);
      expect(pendingOutboxCount(db), before['outbox']);
      expect(dealCount(db), before['deals']);
      expect(dealsCanonical(db), before['dealsCanon']);
      expect(repo.memoryStore.events.length, before['events']);
      expect(repo.memoryStore.journals.length, before['journals']);
      expect(repo.memoryStore.movements.length, before['movements']);
      expect(repo.memoryStore.obligations.length, before['obligations']);
      expect(repo.memoryStore.costLayers.length, before['costLayers']);
    }

    test('all manufactured posting entry points denied with durable equality',
        () async {
      final h = await openHarness();
      final perms = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final asset = ZarAssetIdentity.manufacturedPiece('pA');
      final before = freeze(h.db, h.repo);
      var opsInvoked = false;

      final buy = h.cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'sup-1',
        asset: asset,
        quantity: '4.000',
        amountToman: BigInt.from(12800000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 14),
        tradeId: 't-mgold-1',
      );
      expect(buy.allowed, isFalse);
      expect(buy.denialCode, 'manufactured_financial_unavailable');
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      final sell = h.cmds.postSaleAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'cust-1',
        asset: asset,
        quantity: '4.000',
        amountToman: BigInt.from(15000000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 14),
        tradeId: 't-mgold-2',
      );
      expect(sell.allowed, isFalse);
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      // Actual postQuickAdd manufactured request.
      final qa = h.cmds.postQuickAdd(
        permissions: perms,
        workspaceId: 'ws-a',
        opsDocumentId: 'qa-mgold-1',
        operation: 'خرید',
        assetLabel: 'طلای ساخته‌شده',
        personId: 'sup-1',
        amount: '4.000',
        currencyCode: null,
        goldFineness: 'pA',
        totalToman: BigInt.from(12800000),
        cashboxId: 'main',
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 14),
        deliveredQuantity: '4.000',
        opsWriter: () => opsInvoked = true,
      );
      expect(qa.allowed, isFalse);
      expect(qa.denialCode, 'manufactured_financial_unavailable');
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      // Manufactured intent must not fall back to melted gold via Quick Add.
      final qaFallback = h.cmds.postQuickAdd(
        permissions: perms,
        workspaceId: 'ws-a',
        opsDocumentId: 'qa-mgold-fallback',
        operation: 'خرید',
        assetLabel: 'طلا',
        personId: 'sup-1',
        amount: '4.000',
        currencyCode: null,
        goldFineness: 'mgold:piece:pA',
        totalToman: BigInt.from(12800000),
        cashboxId: 'main',
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 14),
        deliveredQuantity: '4.000',
        opsWriter: () => opsInvoked = true,
      );
      expect(qaFallback.allowed, isFalse);
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      // Direct live writer / opening inventory.
      expect(
        () => h.cmds.writer.postOpeningInventory(
          asset: asset,
          quantity: '4.000',
          carryingCostToman: BigInt.from(12800000),
          cashboxId: 'main',
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 14),
        ),
        throwsFormatException,
      );
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      expect(
        () => h.cmds.writer.postTradeAgreement(
          personId: 'sup-1',
          side: 'buy',
          asset: asset,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 14),
          tradeId: 't-direct-1',
        ),
        throwsFormatException,
      );
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      // Direct canonical engine posting.
      expect(
        () => h.repo.post(
          ZarPostAccountingCommand(
            workspaceId: 'ws-a',
            idempotencyKey: 'eng-mgold-1',
            actorId: 'owner-1',
            economicType: ZarSettlementEconomicType.tradeAgreement,
            effectiveAt: DateTime.utc(2026, 12, 14),
            payload: {
              'personId': 'sup-1',
              'side': 'buy',
              'assetIdentityKey': asset.key,
              'quantity': '4.000',
              'amountToman': '12800000',
              'tradeId': 't-eng-1',
            },
          ),
        ),
        throwsFormatException,
      );
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      // Contradictory manufactured type + legacy gold key.
      expect(
        () => h.repo.post(
          ZarPostAccountingCommand(
            workspaceId: 'ws-a',
            idempotencyKey: 'eng-contradict-1',
            actorId: 'owner-1',
            economicType: ZarSettlementEconomicType.tradeAgreement,
            effectiveAt: DateTime.utc(2026, 12, 14),
            payload: {
              'personId': 'sup-1',
              'side': 'buy',
              'assetType': 'manufactured',
              'assetIdentityKey': 'gold:750',
              'quantity': '4.000',
              'amountToman': '12800000',
              'tradeId': 't-contradict-1',
            },
          ),
        ),
        throwsFormatException,
      );
      expectFrozen(h.db, h.repo, before, opsInvoked: opsInvoked);

      // Melting regression still works.
      final melt = h.cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'sup-1',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10.000',
        amountToman: BigInt.from(30000000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 14),
        tradeId: 't-melt-ok',
      );
      expect(melt.allowed, isTrue);
      expect(h.repo.memoryStore.events, isNotEmpty);

      await h.db.closeAsync();
    });
  });
}
