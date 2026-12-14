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

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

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
      expect(ZarAssetIdentity.parse('mgold:sku:ring750'), id);
    });

    test('existing melted FX silver coin identity regression', () {
      expect(ZarAssetIdentity.parse('gold:750').key, 'gold:750');
      expect(ZarAssetIdentity.parse('currency:USD').key, 'currency:USD');
      expect(ZarAssetIdentity.parse('silver:925').key, 'silver:925');
      expect(ZarAssetIdentity.parse('coin:emami').key, 'coin:emami');
      expect(
        ZarAssetIdentity.parse('mgold:piece:pA').isMeltedGold,
        isFalse,
      );
      expect(ZarAssetIdentity.parse('gold:750').isManufacturedGold, isFalse);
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
        () => ZarAssetIdentity.parse('mgold:other:x'),
        throwsFormatException,
      );
      expect(
        () => ZarAssetIdentity.manufacturedPiece('bad:id'),
        throwsFormatException,
      );
      expect(
        () => ZarAssetIdentity.manufacturedPiece(''),
        throwsFormatException,
      );
      expect(
        () => ZarAssetIdentity.manufacturedSku('x:y'),
        throwsFormatException,
      );
    });

    test('never silently coerces manufactured to gold:750', () {
      expect(
        () => ZarAssetIdentity.parse('mgold:piece:pA').key.startsWith('gold:'),
        isNot(throwsA(anything)),
      );
      expect(
        ZarAssetIdentity.parse('mgold:piece:pA').key.startsWith('gold:'),
        isFalse,
      );
      expect(
        ZarAssetIdentity.parse('mgold:piece:pA').key,
        isNot(startsWith('gold:')),
      );
    });
  });

  group('E2-B1 piece contract', () {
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

    test('exact pure-metal calculation', () {
      expect(
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '4.000',
          fineness: '750',
        ),
        ZarExactDecimal.parse('3').toString(),
      );
      expect(
        ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '10.000',
          fineness: '740',
        ),
        ZarExactDecimal.parse('7.4').toString(),
      );
    });

    test('invalid gross/non-metal/net weights', () {
      expect(
        () => validPiece(g: '5.000', s: '5.000', n: '0'),
        throwsFormatException,
      );
      expect(
        () => validPiece(g: '5.000', s: '1.000', n: '3.000'),
        throwsFormatException,
      );
      expect(() => validPiece(n: '-1'), throwsFormatException);
    });

    test('invalid fineness', () {
      expect(() => validPiece(f: '0'), throwsFormatException);
      expect(() => validPiece(f: '1001'), throwsFormatException);
      expect(() => validPiece(f: '-10'), throwsFormatException);
    });

    test('fractional and invalid counts', () {
      expect(() => validPiece(count: 0), throwsFormatException);
      expect(() => validPiece(count: 2), throwsFormatException);
      expect(
        () => ZarManufacturedPieceRecord(
          workspaceId: 'ws-a',
          identity: ZarAssetIdentity.manufacturedSku('sku1'),
          pieceCount: 0,
          grossGrams: '5.000',
          nonMetalGrams: '1.000',
          netAlloyGrams: '4.000',
          fineness: '750',
          pureMetalGrams: '3',
          ownership: ZarOwnershipKind.owned,
          cashboxId: 'main',
          skuId: 'sku1',
        ),
        throwsFormatException,
      );
    });

    test('sealed attribute mutation rejected', () {
      final a = validPiece();
      final b = validPiece(f: '740');
      expect(() => a.assertSealedUnchanged(b), throwsFormatException);
    });

    test('wrong ownership / location still require fields', () {
      expect(() => validPiece(cashboxId: ''), throwsFormatException);
      final custody = validPiece(ownership: ZarOwnershipKind.consignment);
      expect(custody.ownership, ZarOwnershipKind.consignment);
    });
  });

  group('E2-B1 eligibility isolation', () {
    test('manufactured vs melted eligibility isolation', () {
      final meltedOnly = {ZarBusinessActivity.meltedGold};
      final manufacturedOnly = {ZarBusinessActivity.manufacturedGold};
      expect(
        ZarIndustryTradingEligibility.assetCompatibleWithOperational(
          ZarAssetIdentity.gold(fineness: '750'),
          meltedOnly,
        ),
        isTrue,
      );
      expect(
        ZarIndustryTradingEligibility.assetCompatibleWithOperational(
          ZarAssetIdentity.gold(fineness: '750'),
          manufacturedOnly,
        ),
        isFalse,
      );
      expect(
        ZarIndustryTradingEligibility.assetCompatibleWithOperational(
          ZarAssetIdentity.manufacturedPiece('pA'),
          manufacturedOnly,
        ),
        isTrue,
      );
      expect(
        ZarIndustryTradingEligibility.assetCompatibleWithOperational(
          ZarAssetIdentity.manufacturedPiece('pA'),
          meltedOnly,
        ),
        isFalse,
      );
    });

    test('disabled capability / readiness not promoted', () {
      expect(
        ZarFeatureRegistry.activityReadiness(
          ZarBusinessActivity.manufacturedGold,
        ),
        ZarCapabilityReadiness.undeveloped,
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
      expect(
        eligible.any((a) => a.isManufacturedGold),
        isFalse,
        reason: 'undeveloped manufacturedGold must not unlock mgold trading',
      );
      expect(
        eligible.any((a) => a.key == 'gold:750'),
        isTrue,
        reason: 'melted remains operational when ready',
      );
    });
  });

  group('E2-B1 premature financial posting rejection', () {
    Future<({ZarPersistentAccountingRepository repo, ZarFinancialCommands cmds})>
        _harness() async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-a',
        enqueueOutbox: false,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
      final cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
      );
      return (repo: repo, cmds: cmds);
    }

    Map<String, int> _durableCounts(ZarPersistentAccountingRepository repo) {
      final s = repo.memoryStore;
      return {
        'events': s.events.length,
        'journals': s.journals.length,
        'movements': s.movements.length,
        'obligations': s.obligations.length,
      };
    }

    test('purchase/sale/quick-add manufactured denied; durable equality',
        () async {
      final h = await _harness();
      final before = _durableCounts(h.repo);
      final perms = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final asset = ZarAssetIdentity.manufacturedPiece('pA');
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
      expect(_durableCounts(h.repo), before);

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
      expect(_durableCounts(h.repo), before);

      // Engine path also rejects parsed mgold identity.
      expect(
        () => ZarAssetPostingValidation.requireValidPostingQuantity(
          asset: asset,
          quantity: '4.000',
          unitLabel: 'gram',
        ),
        throwsFormatException,
      );
      expect(_durableCounts(h.repo), before);
      await h.repo.db.closeAsync();
    });

    test('melted gold posting still available under foundation', () async {
      final h = await _harness();
      final perms = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final buy = h.cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'sup-1',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10.000',
        amountToman: BigInt.from(30000000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 14),
        tradeId: 't-melt-1',
      );
      expect(buy.allowed, isTrue);
      expect(h.repo.memoryStore.events, isNotEmpty);
      await h.repo.db.closeAsync();
    });
  });

  group('E2-B1 persistence / hydration / reopen', () {
    test('round-trip SQLite reopen + duplicate + cross-workspace + authz',
        () async {
      final dir = await Directory.systemTemp.createTemp('e2b1-mgold-');
      final path = '${dir.path}/acct.db';
      final piece = ZarManufacturedPieceRecord(
        workspaceId: 'ws-a',
        identity: ZarAssetIdentity.manufacturedPiece('pPersist'),
        pieceCount: 1,
        grossGrams: '5.000',
        nonMetalGrams: '1.000',
        netAlloyGrams: '4.000',
        fineness: '750',
        pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '4.000',
          fineness: '750',
        ),
        ownership: ZarOwnershipKind.owned,
        cashboxId: 'main',
        productLabel: 'ring',
      );
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final member = ZarUserPermissionSnapshot.fromMembership(
        userId: 'mem-1',
        workspaceId: 'ws-a',
        expectedWorkspaceId: 'ws-a',
        role: 'member',
        isActiveMember: true,
      );
      final foreign = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-b',
      );

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarManufacturedCatalogRepository(db, workspaceId: 'ws-a');
        final saved = repo.create(
          record: piece,
          actorId: 'owner-1',
          trustedPermissions: owner,
        );
        expect(saved.identity.key, 'mgold:piece:pPersist');
        expect(
          () => repo.create(
            record: piece,
            actorId: 'owner-1',
            trustedPermissions: owner,
          ),
          throwsFormatException,
        );
        expect(
          () => repo.create(
            record: piece,
            actorId: 'mem-1',
            trustedPermissions: member,
          ),
          throwsFormatException,
        );
        expect(
          () => repo.create(
            record: piece,
            actorId: 'owner-1',
            trustedPermissions: foreign,
          ),
          throwsFormatException,
        );
        // Direct DB API still rejects malformed identity before write.
        expect(
          () => db.insertManufacturedCatalogRow(
            workspaceId: 'ws-a',
            identityKey: 'mgold:piece:bad:id',
            payload: const {},
            actorId: 'owner-1',
            sealedAt: DateTime.utc(2026, 12, 14),
          ),
          throwsFormatException,
        );
        await db.closeAsync();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarManufacturedCatalogRepository(db, workspaceId: 'ws-a');
        final loaded = repo.read(
          identityKey: 'mgold:piece:pPersist',
          actorId: 'owner-1',
          trustedPermissions: owner,
        );
        expect(loaded, isNotNull);
        expect(loaded!.grossGrams, '5.000');
        expect(loaded.netAlloyGrams, '4.000');
        expect(loaded.fineness, '750');
        expect(loaded.pureMetalGrams, piece.pureMetalGrams);
        expect(loaded.cashboxId, 'main');
        expect(loaded.ownership, ZarOwnershipKind.owned);
        final otherWs = ZarManufacturedCatalogRepository(
          db,
          workspaceId: 'ws-b',
        );
        expect(
          otherWs.read(
            identityKey: 'mgold:piece:pPersist',
            actorId: 'owner-x',
            trustedPermissions: ZarUserPermissionSnapshot.localOwner(
              userId: 'owner-x',
              workspaceId: 'ws-b',
            ),
          ),
          isNull,
        );
        await db.closeAsync();
      }

      await dir.delete(recursive: true);
    });

    test('authority rejects unauthorized mutation without partial persist',
        () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarManufacturedCatalogRepository(db, workspaceId: 'ws-a');
      final denied = ZarUserPermissionSnapshot.denied('nobody');
      final piece = ZarManufacturedPieceRecord(
        workspaceId: 'ws-a',
        identity: ZarAssetIdentity.manufacturedPiece('pDeny'),
        pieceCount: 1,
        grossGrams: '5.000',
        nonMetalGrams: '1.000',
        netAlloyGrams: '4.000',
        fineness: '750',
        pureMetalGrams: '3',
        ownership: ZarOwnershipKind.owned,
        cashboxId: 'main',
      );
      expect(
        () => repo.create(
          record: piece,
          actorId: 'nobody',
          trustedPermissions: denied,
        ),
        throwsFormatException,
      );
      expect(db.loadManufacturedCatalog('ws-a'), isEmpty);
      await db.closeAsync();
    });
  });
}
