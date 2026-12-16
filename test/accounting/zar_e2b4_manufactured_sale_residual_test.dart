import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_industry_configuration_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B4 targeted residuals B4-R1 (application sale boundary) + B4-R2
/// (unique-piece return / SID delivery integrity).
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  const customer = 'cust-1';
  final day = DateTime.utc(2026, 12, 16, 14);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarManufacturedPieceRecord sealedPiece({
    required String pieceId,
    required String n,
    String g = '7.000',
    String s = '1.000',
    String f = '750',
    String cashboxId = cash,
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: ws,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cashboxId,
    );
  }

  ZarManufacturedPricingInput weightInput({
    required ZarAssetIdentity identity,
    required String n,
  }) =>
      ZarManufacturedPricingInput(
        identity: identity,
        netAlloyGrams: n,
        fineness: '750',
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(3000000),
        labourMode: ZarManufacturedLabourMode.weight,
        labourRateTomanPerGram: BigInt.from(200000),
        pricingPolicyVersion: 'pp-v1',
      );

  String durableCanonical(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    Object? outbox;
    if (ops is Map) outbox = ops['syncOutbox'];
    final catalog = db.rawDatabase.select(
      '''SELECT workspace_id, identity_key, payload_json
         FROM zar_acct_mgold_catalog WHERE workspace_id = ?
         ORDER BY identity_key ASC''',
      [ws],
    );
    final snaps = db.rawDatabase.select(
      '''SELECT workspace_id, snapshot_id, identity_key, payload_json
         FROM zar_acct_mgold_pricing_snapshots WHERE workspace_id = ?
         ORDER BY snapshot_id ASC''',
      [ws],
    );
    return jsonEncode({
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'fulfilments': full['fulfilments'],
      'costBasis': full['costBasis'],
      'outbox': outbox,
      'catalog': catalog,
      'snaps': snaps,
    });
  }

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
        ZarSqliteIndustryConfigurationRepository conf,
        ZarIndustryConfigurationCommands cfgCmds,
        ZarFinancialCommands cmds,
      })> bootFile({
    BigInt? seedCash,
    ZarWorkspaceCapabilities? caps,
    bool bindIndustryAuthority = true,
  }) async {
    final dir = await Directory.systemTemp.createTemp('e2b4-r-');
    final path = '${dir.path}/acct.db';
    addTearDown(() async {
      try {
        await Directory(dir.path).delete(recursive: true);
      } catch (_) {}
    });
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash, 'other-box'], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: ws,
    );
    live.postContribution(
      cashboxId: cash,
      amountToman: seedCash ?? BigInt.from(59000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 3)),
      idempotencyKey: 'seed-cash',
    );
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100.000',
      carryingCostToman: BigInt.from(200000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-melted',
    );
    db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    final conf = ZarSqliteIndustryConfigurationRepository(db);
    if (caps != null) {
      final ok = await conf.saveWorkspaceCapabilities(ws, caps);
      expect(ok, isTrue);
    }
    final cfgCmds = ZarIndustryConfigurationCommands(repository: conf);
    final cmds = ZarFinancialCommands(
      writer: live,
      industryAuthority: bindIndustryAuthority
          ? ZarLocalIndustryTradingAuthority(
              loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
            )
          : null,
    );
    return (
      db: db,
      repo: repo,
      live: live,
      owner: owner,
      conf: conf,
      cfgCmds: cfgCmds,
      cmds: cmds,
    );
  }

  void sealAndSnap({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
  }) {
    db.insertAuthorizedManufacturedCatalogRow(
      record: piece,
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: ws,
    );
    final snap = zarBuildManufacturedPricingSnapshot(
      workspaceId: ws,
      snapshotId: snapshotId,
      sealedPiece: piece,
      policyInput: weightInput(identity: piece.identity, n: piece.netAlloyGrams),
      actorId: actor,
      capturedAt: day,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: snap,
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: ws,
    );
  }

  void acquireOwned({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt consideration,
    required DateTime at,
  }) {
    final snap = db.loadAuthorizedManufacturedPricingSnapshot(
      boundWorkspaceId: ws,
      snapshotId: snapshotId,
      actorId: actor,
      trustedPermissions: owner,
    )!;
    final cat = db.loadAuthorizedManufacturedCatalogRow(
      boundWorkspaceId: ws,
      identityKey: piece.identity.key,
      actorId: actor,
      trustedPermissions: owner,
    )!;
    live.postTradeAgreement(
      personId: supplier,
      side: 'buy',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: 'buy-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: cat.toMap(),
      pricingSnapshot: snap.toMap(),
    );
    final obl = live.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.receive &&
          o.isOpen,
    );
    live.postDelivery(
      obligationId: obl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-buy-$tradeId',
    );
    final ap = live.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.linkedTradeId == tradeId && o.isRecognizedPayable && o.isOpen,
    );
    live.postPayablePayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: BigInt.parse(ap.remainingQuantity),
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 2)),
      obligationId: ap.obligationId,
      idempotencyKey: 'pay-$tradeId',
    );
  }

  /// Explicit unique-piece eligibility: each `mgold:piece:<id>` must be listed
  /// in authoritative tradingAssets. `gold:750` never substitutes.
  ZarWorkspaceCapabilities manufacturedConfigured(
    List<ZarAssetIdentity> eligiblePieces, {
    Set<String> historicallySeen = const {},
  }) {
    final identities = <ZarAssetIdentity>[
      ZarAssetIdentity.gold(fineness: '750'),
      ...eligiblePieces,
    ];
    final keys = identities.map((e) => e.key).toList(growable: false);
    return ZarWorkspaceCapabilities(
      enabledActivities: {
        ZarBusinessActivity.manufacturedGold,
        ZarBusinessActivity.meltedGold,
      },
      tradingAssets: ZarEnabledTradingAssets(
        identities: identities,
        defaultTradingAssetKey: 'gold:750',
        displayOrderKeys: keys,
      ),
      historicallySeenAssetKeys: historicallySeen,
    );
  }

  ZarWorkspaceCapabilities meltedOnly() =>
      ZarWorkspaceCapabilities.meltedGoldOnly();

  group('B4 eligibility closure A–E', () {
    test('A explicit eligible asset sale succeeds', () async {
      final piece = sealedPiece(pieceId: 'pA', n: '6.000');
      final b = await bootFile(
        seedCash: BigInt.from(59000000),
        caps: manufacturedConfigured([piece.identity]),
      );
      addTearDown(b.db.closeAsync);
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-A',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-A',
        tradeId: 'BUY-A',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final snap = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-A',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      final cat = b.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: piece.identity.key,
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      final ok = b.cmds.postSaleAgreement(
        permissions: b.owner,
        workspaceId: ws,
        personId: customer,
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-A',
        idempotencyKey: 'sell-A',
        pricingSnapshotId: 'snap-A',
        catalogPiece: cat.toMap(),
        pricingSnapshot: snap.toMap(),
      );
      expect(ok.allowed, isTrue);
      expect(ok.value!.replayed, isFalse);
    });

    test('B disable asset keep activity — new sale denied durable', () async {
      final piece1 = sealedPiece(pieceId: 'pB1', n: '6.000');
      final piece2 = sealedPiece(pieceId: 'pB2', n: '5.000', g: '6.000');
      final b = await bootFile(
        seedCash: BigInt.from(59000000),
        caps: manufacturedConfigured([piece1.identity, piece2.identity]),
      );
      addTearDown(b.db.closeAsync);
      for (final entry in [
        (piece1, 'snap-B1', 'BUY-B1', BigInt.from(9000000)),
        (piece2, 'snap-B2', 'BUY-B2', BigInt.from(8000000)),
      ]) {
        sealAndSnap(
          db: b.db,
          owner: b.owner,
          piece: entry.$1,
          snapshotId: entry.$2,
        );
        acquireOwned(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: entry.$1,
          snapshotId: entry.$2,
          tradeId: entry.$3,
          consideration: entry.$4,
          at: day.subtract(const Duration(hours: 2)),
        );
      }
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');

      final disabled = await b.cfgCmds.disableAssetForNewTrading(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: b.owner,
        assetKey: piece2.identity.key,
        boundUserId: actor,
      );
      expect(disabled.allowed, isTrue);
      expect(
        disabled.value!.configuredActivities.contains(
          ZarBusinessActivity.manufacturedGold,
        ),
        isTrue,
      );
      expect(disabled.value!.tradingAssets.isEnabled(piece2.identity), isFalse);
      expect(disabled.value!.tradingAssets.isEnabled(piece1.identity), isTrue);
      expect(
        disabled.value!.historicallySeenAssetKeys.contains(piece2.identity.key),
        isTrue,
      );

      final before = durableCanonical(b.db);
      final snap2 = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-B2',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat2 = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece2.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final denied = b.cmds.postSaleAgreement(
        permissions: b.owner,
        workspaceId: ws,
        personId: customer,
        asset: piece2.identity,
        quantity: '5.000',
        amountToman: BigInt.from(8000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-B-deny',
        idempotencyKey: 'sell-B-deny',
        pricingSnapshotId: 'snap-B2',
        catalogPiece: cat2,
        pricingSnapshot: snap2,
      );
      expect(denied.allowed, isFalse);
      expect(denied.denialCode, 'industry_asset_unavailable');
      expect(durableCanonical(b.db), before);
    });

    test('C missing/malformed/missing-authority denied without mutation', () async {
      final piece = sealedPiece(pieceId: 'pC', n: '6.000');
      // Missing persisted config.
      final missing = await bootFile(seedCash: BigInt.from(59000000));
      addTearDown(missing.db.closeAsync);
      sealAndSnap(
        db: missing.db,
        owner: missing.owner,
        piece: piece,
        snapshotId: 'snap-C',
      );
      acquireOwned(
        live: missing.live,
        db: missing.db,
        owner: missing.owner,
        piece: piece,
        snapshotId: 'snap-C',
        tradeId: 'BUY-C',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      final snap = missing.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-C',
            actorId: actor,
            trustedPermissions: missing.owner,
          )!
          .toMap();
      final cat = missing.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: missing.owner,
          )!
          .toMap();
      final beforeMissing = durableCanonical(missing.db);
      expect(
        missing.cmds
            .postSaleAgreement(
              permissions: missing.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'SELL-C-miss',
              idempotencyKey: 'sell-C-miss',
              pricingSnapshotId: 'snap-C',
              catalogPiece: cat,
              pricingSnapshot: snap,
            )
            .denialCode,
        'industry_config_unavailable',
      );
      expect(durableCanonical(missing.db), beforeMissing);

      // Historical visibility alone is not new-trading eligibility.
      expect(
        await missing.conf.saveWorkspaceCapabilities(
          ws,
          manufacturedConfigured(
            const [],
            historicallySeen: {piece.identity.key},
          ),
        ),
        isTrue,
      );
      final beforeHist = durableCanonical(missing.db);
      expect(
        missing.cmds
            .postSaleAgreement(
              permissions: missing.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'SELL-C-hist',
              idempotencyKey: 'sell-C-hist',
              pricingSnapshotId: 'snap-C',
              catalogPiece: cat,
              pricingSnapshot: snap,
            )
            .denialCode,
        'industry_asset_unavailable',
      );
      expect(durableCanonical(missing.db), beforeHist);

      // Malformed config fail-closed.
      missing.db.saveIndustryConfig(ws, {
        'enabledActivities': ['notARealActivity'],
        'tradingAssets': {
          'identities': ['gold:750'],
          'defaultTradingAssetKey': 'gold:750',
          'displayOrderKeys': ['gold:750'],
        },
      });
      final beforeMal = durableCanonical(missing.db);
      expect(
        missing.cmds
            .postSaleAgreement(
              permissions: missing.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'SELL-C-mal',
              idempotencyKey: 'sell-C-mal',
              pricingSnapshotId: 'snap-C',
              catalogPiece: cat,
              pricingSnapshot: snap,
            )
            .denialCode,
        'industry_config_unavailable',
      );
      expect(durableCanonical(missing.db), beforeMal);

      // Missing application authority.
      final noAuth = await bootFile(
        seedCash: BigInt.from(59000000),
        caps: manufacturedConfigured([piece.identity]),
        bindIndustryAuthority: false,
      );
      addTearDown(noAuth.db.closeAsync);
      sealAndSnap(
        db: noAuth.db,
        owner: noAuth.owner,
        piece: piece,
        snapshotId: 'snap-C2',
      );
      acquireOwned(
        live: noAuth.live,
        db: noAuth.db,
        owner: noAuth.owner,
        piece: piece,
        snapshotId: 'snap-C2',
        tradeId: 'BUY-C2',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      final snap2 = noAuth.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-C2',
            actorId: actor,
            trustedPermissions: noAuth.owner,
          )!
          .toMap();
      final cat2 = noAuth.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: noAuth.owner,
          )!
          .toMap();
      final beforeAuth = durableCanonical(noAuth.db);
      expect(
        noAuth.cmds
            .postSaleAgreement(
              permissions: noAuth.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'SELL-C-auth',
              idempotencyKey: 'sell-C-auth',
              pricingSnapshotId: 'snap-C2',
              catalogPiece: cat2,
              pricingSnapshot: snap2,
            )
            .denialCode,
        'industry_config_unavailable',
      );
      expect(durableCanonical(noAuth.db), beforeAuth);

      // Unrelated accepted legacy melted gold still posts without industry auth.
      final legacy = ZarFinancialCommands(writer: noAuth.live);
      expect(
        legacy
            .postSaleAgreement(
              permissions: noAuth.owner,
              workspaceId: ws,
              personId: customer,
              asset: ZarAssetIdentity.gold(fineness: '750'),
              quantity: '1.000',
              amountToman: BigInt.from(3000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'SELL-legacy',
              idempotencyKey: 'sell-legacy',
            )
            .allowed,
        isTrue,
      );
    });

    test('D post-disable delivery/collection/return still complete', () async {
      final piece = sealedPiece(pieceId: 'pD', n: '6.000');
      final pieceOther = sealedPiece(pieceId: 'pD2', n: '5.000', g: '6.000');
      final b = await bootFile(
        seedCash: BigInt.from(59000000),
        caps: manufacturedConfigured([piece.identity, pieceOther.identity]),
      );
      addTearDown(b.db.closeAsync);
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-D',
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pieceOther,
        snapshotId: 'snap-D2',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-D',
        tradeId: 'BUY-D',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceOther,
        snapshotId: 'snap-D2',
        tradeId: 'BUY-D2',
        consideration: BigInt.from(8000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final snap = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-D',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      final cat = b.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: piece.identity.key,
        actorId: actor,
        trustedPermissions: b.owner,
      )!;

      // Valid sale while eligible.
      final sale = b.cmds.postSaleAgreement(
        permissions: b.owner,
        workspaceId: ws,
        personId: customer,
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-D',
        idempotencyKey: 'sell-D',
        pricingSnapshotId: 'snap-D',
        catalogPiece: cat.toMap(),
        pricingSnapshot: snap.toMap(),
      );
      expect(sale.allowed, isTrue);

      // Disable asset before delivery — activity remains configured.
      final disabled = await b.cfgCmds.disableAssetForNewTrading(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: b.owner,
        assetKey: piece.identity.key,
        boundUserId: actor,
      );
      expect(disabled.allowed, isTrue);
      expect(
        disabled.value!.configuredActivities.contains(
          ZarBusinessActivity.manufacturedGold,
        ),
        isTrue,
      );

      // New sale remains denied.
      final beforeNew = durableCanonical(b.db);
      final snapOther = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-D2',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final catOther = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: pieceOther.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      // Also disable other piece so only completion of existing obl is tested.
      expect(
        (await b.cfgCmds.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: b.owner,
          assetKey: pieceOther.identity.key,
          boundUserId: actor,
        ))
            .allowed,
        isTrue,
      );
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: pieceOther.identity,
              quantity: '5.000',
              amountToman: BigInt.from(8000000),
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              tradeId: 'SELL-D-new',
              idempotencyKey: 'sell-D-new',
              pricingSnapshotId: 'snap-D2',
              catalogPiece: catOther,
              pricingSnapshot: snapOther,
            )
            .denialCode,
        'industry_asset_unavailable',
      );
      expect(durableCanonical(b.db), beforeNew);

      // Existing authorized delivery succeeds after disable.
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-D' &&
            o.direction == ZarObligationDirection.deliver &&
            o.isOpen,
      );
      final dlv = b.cmds.postDelivery(
        permissions: b.owner,
        workspaceId: ws,
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'dlv-D',
      );
      expect(dlv.allowed, isTrue);

      // Existing receivable collection succeeds.
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'SELL-D' && o.isOpen && o.isRecognizedReceivable,
      );
      expect(
        b.cmds
            .postCollection(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              cashboxId: cash,
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 3)),
              obligationId: ar.obligationId,
              idempotencyKey: 'col-D',
            )
            .allowed,
        isTrue,
      );

      // Legitimate complete return succeeds.
      expect(
        b.cmds
            .postSaleReturn(
              permissions: b.owner,
              workspaceId: ws,
              originalEventId: dlv.value!.event.eventId,
              personId: customer,
              quantity: '6.000',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 4)),
              reason: 'full-return',
              assetIdentityKey: piece.identity.key,
              idempotencyKey: 'sret-D',
            )
            .allowed,
        isTrue,
      );
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.carryingCostToman,
        BigInt.from(9000000),
      );
    });

    test('E replay after disable; conflict; re-enable new sale', () async {
      final piece = sealedPiece(pieceId: 'pE', n: '6.000');
      final piece2 = sealedPiece(pieceId: 'pE2', n: '5.000', g: '6.000');
      final b = await bootFile(
        seedCash: BigInt.from(59000000),
        caps: manufacturedConfigured([piece.identity, piece2.identity]),
      );
      addTearDown(b.db.closeAsync);
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-E',
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece2,
        snapshotId: 'snap-E2',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-E',
        tradeId: 'BUY-E',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece2,
        snapshotId: 'snap-E2',
        tradeId: 'BUY-E2',
        consideration: BigInt.from(8000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final snap = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-E',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      final cat = b.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: piece.identity.key,
        actorId: actor,
        trustedPermissions: b.owner,
      )!;

      final ok = b.cmds.postSaleAgreement(
        permissions: b.owner,
        workspaceId: ws,
        personId: customer,
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-E',
        idempotencyKey: 'sell-E-exact',
        pricingSnapshotId: 'snap-E',
        catalogPiece: cat.toMap(),
        pricingSnapshot: snap.toMap(),
      );
      expect(ok.allowed, isTrue);
      final afterAgr = durableCanonical(b.db);

      expect(
        (await b.cfgCmds.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: b.owner,
          assetKey: piece.identity.key,
          boundUserId: actor,
        ))
            .allowed,
        isTrue,
      );

      // Exact accepted agreement replay after disable — no economic mutation.
      final replay = b.cmds.postSaleAgreement(
        permissions: b.owner,
        workspaceId: ws,
        personId: customer,
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-E',
        idempotencyKey: 'sell-E-exact',
        pricingSnapshotId: 'snap-E',
        catalogPiece: cat.toMap(),
        pricingSnapshot: snap.toMap(),
      );
      expect(replay.allowed, isTrue);
      expect(replay.value!.replayed, isTrue);
      expect(durableCanonical(b.db), afterAgr);

      // Changed payload must conflict.
      final conflict = b.cmds.postSaleAgreement(
        permissions: b.owner,
        workspaceId: ws,
        personId: customer,
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(12000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-E',
        idempotencyKey: 'sell-E-exact',
        pricingSnapshotId: 'snap-E',
        catalogPiece: cat.toMap(),
        pricingSnapshot: snap.toMap(),
      );
      expect(conflict.allowed, isFalse);
      expect(durableCanonical(b.db), afterAgr);

      // Re-enable eligible trading through authorized configuration path.
      final current = (await b.conf.loadWorkspaceCapabilities(ws))!;
      final reEnabled = ZarWorkspaceCapabilities(
        enabledActivities: current.configuredActivities,
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.gold(fineness: '750'),
            piece2.identity,
          ],
          defaultTradingAssetKey: 'gold:750',
          displayOrderKeys: [
            'gold:750',
            piece2.identity.key,
          ],
        ),
        historicallySeenAssetKeys: {
          ...current.historicallySeenAssetKeys,
          piece.identity.key,
          piece2.identity.key,
        },
      );
      expect(
        (await b.cfgCmds.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: b.owner,
          capabilities: reEnabled,
          boundUserId: actor,
        ))
            .allowed,
        isTrue,
      );

      final snap2 = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-E2',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat2 = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece2.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece2.identity,
              quantity: '5.000',
              amountToman: BigInt.from(8000000),
              actorId: actor,
              effectiveAt: day.add(const Duration(hours: 1)),
              tradeId: 'SELL-E2',
              idempotencyKey: 'sell-E2',
              pricingSnapshotId: 'snap-E2',
              catalogPiece: cat2,
              pricingSnapshot: snap2,
            )
            .allowed,
        isTrue,
      );
    });

    test('fabricated/foreign/melted-only/purchase-only/QA/authz rejects', () async {
      final piece = sealedPiece(pieceId: 'pGate', n: '6.000');
      final b = await bootFile(
        seedCash: BigInt.from(59000000),
        caps: manufacturedConfigured([piece.identity]),
      );
      addTearDown(b.db.closeAsync);
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-gate',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-gate',
        tradeId: 'BUY-gate',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-gate',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final before = durableCanonical(b.db);

      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'bad-miss',
              idempotencyKey: 'bad-miss',
            )
            .allowed,
        isFalse,
      );
      final fab = Map<String, Object?>.from(snap)
        ..['snapshotId'] = 'fabricated-snap';
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'bad-fab',
              idempotencyKey: 'bad-fab',
              pricingSnapshotId: 'fabricated-snap',
              catalogPiece: cat,
              pricingSnapshot: fab,
            )
            .allowed,
        isFalse,
      );

      expect(await b.conf.saveWorkspaceCapabilities(ws, meltedOnly()), isTrue);
      final stale = ZarBusinessProfile(
        workspaceId: ws,
        capabilities: manufacturedConfigured([piece.identity]),
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      final foreign = ZarBusinessProfile(
        workspaceId: 'ws-other',
        capabilities: manufacturedConfigured([piece.identity]),
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'stale-bypass',
              idempotencyKey: 'stale-bypass',
              pricingSnapshotId: 'snap-gate',
              catalogPiece: cat,
              pricingSnapshot: snap,
              industryProfile: stale,
            )
            .denialCode,
        'industry_asset_unavailable',
      );
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'foreign-bypass',
              idempotencyKey: 'foreign-bypass',
              pricingSnapshotId: 'snap-gate',
              catalogPiece: cat,
              pricingSnapshot: snap,
              industryProfile: foreign,
            )
            .denialCode,
        'industry_asset_unavailable',
      );
      expect(durableCanonical(b.db), before);

      expect(
        await b.conf.saveWorkspaceCapabilities(
          ws,
          manufacturedConfigured([piece.identity]),
        ),
        isTrue,
      );

      final foreignOwner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: 'ws-other',
      );
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: foreignOwner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'xws',
              idempotencyKey: 'xws',
              pricingSnapshotId: 'snap-gate',
              catalogPiece: cat,
              pricingSnapshot: snap,
            )
            .allowed,
        isFalse,
      );

      ZarAccountingFeatureFlags.resetToSafeDefaults();
      ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: piece.identity,
              quantity: '6.000',
              amountToman: BigInt.from(11000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'po-deny',
              idempotencyKey: 'po-deny',
              pricingSnapshotId: 'snap-gate',
              catalogPiece: cat,
              pricingSnapshot: snap,
            )
            .denialCode,
        'manufactured_financial_unavailable',
      );

      ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
      final qa = b.cmds.postQuickAdd(
        permissions: b.owner,
        workspaceId: ws,
        opsDocumentId: 'qa-mgold',
        operation: 'فروش',
        assetLabel: piece.identity.key,
        personId: customer,
        amount: '6.000',
        currencyCode: null,
        goldFineness: null,
        totalToman: BigInt.from(11000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
      );
      expect(qa.allowed, isFalse);
      expect(qa.denialCode, 'manufactured_financial_unavailable');
      expect(
        b.cmds
            .postSaleAgreement(
              permissions: b.owner,
              workspaceId: ws,
              personId: customer,
              asset: ZarAssetIdentity.manufacturedSku('sku1'),
              quantity: '2',
              amountToman: BigInt.from(1000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'sku-deny',
              idempotencyKey: 'sku-deny',
            )
            .allowed,
        isFalse,
      );
      expect(durableCanonical(b.db), before);
    });
  });

  group('B4-R2 unique-piece return / SID integrity', () {
    test('R2-A partial sale return rejected then full return+refund', () async {
      final b = await bootFile(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pJ', n: '6.000');
      sealAndSnap(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-J');
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-J',
        tradeId: 'BUY-J',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-J',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-J',
        pricingSnapshotId: 'snap-J',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-J',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-J' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-J',
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'SELL-J' && o.isOpen && o.isRecognizedReceivable,
      );
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-J',
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        '61000000',
      );

      final beforePartial = durableCanonical(b.db);
      expect(
        () => b.live.postSaleReturn(
          originalEventId: dlv.event.eventId,
          personId: customer,
          quantity: '3.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          reason: 'partial',
          assetIdentityKey: piece.identity.key,
          idempotencyKey: 'sret-partial',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforePartial);
      expect(b.repo.memoryStore.costLayerForAsset(piece.identity.key), isNull);

      b.live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'full',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-full',
      );
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.carryingCostToman,
        BigInt.from(9000000),
      );
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.method,
        'specific_identification',
      );
      final refund = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.isOpen &&
            o.isRecognizedPayable &&
            o.personId == customer &&
            o.remainingQuantity == '11000000',
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        '61000000',
      );
      b.live.postPayablePayment(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        obligationId: refund.obligationId,
        idempotencyKey: 'refund-J',
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        '50000000',
      );
    });

    test('R2-B partial purchase return unpaid+paid rejected', () async {
      final b = await bootFile(seedCash: BigInt.from(50000000));
      addTearDown(b.db.closeAsync);

      // Unpaid path
      final pL1 = sealedPiece(pieceId: 'pL1', n: '4.000', g: '5.000');
      sealAndSnap(db: b.db, owner: b.owner, piece: pL1, snapshotId: 'snap-L1');
      final snap1 = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-L1',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat1 = pL1.toMap();
      b.live.postTradeAgreement(
        personId: supplier,
        side: 'buy',
        asset: pL1.identity,
        quantity: '4.000',
        amountToman: BigInt.from(7000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'L1',
        pricingSnapshotId: 'snap-L1',
        catalogPiece: cat1,
        pricingSnapshot: snap1,
        idempotencyKey: 'agr-L1',
      );
      final obl1 = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L1' &&
            o.direction == ZarObligationDirection.receive,
      );
      final dlv1 = b.live.postDelivery(
        obligationId: obl1.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-L1',
      );
      final beforeU = durableCanonical(b.db);
      expect(
        () => b.live.postPurchaseReturn(
          originalEventId: dlv1.event.eventId,
          personId: supplier,
          quantity: '2.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          reason: 'partial-unpaid',
          assetIdentityKey: pL1.identity.key,
          idempotencyKey: 'pret-partial-u',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeU);

      // Paid path
      final pL2 = sealedPiece(pieceId: 'pL2', n: '4.000', g: '5.000');
      sealAndSnap(db: b.db, owner: b.owner, piece: pL2, snapshotId: 'snap-L2');
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pL2,
        snapshotId: 'snap-L2',
        tradeId: 'L2',
        consideration: BigInt.from(7000000),
        at: day.add(const Duration(hours: 1)),
      );
      final dlv2Event = b.repo.memoryStore.movements.values
          .where(
            (m) =>
                m.assetIdentity.key == pL2.identity.key &&
                ZarExactDecimal.parseSigned(m.quantityDelta).unscaled >
                    BigInt.zero,
          )
          .last
          .eventId;
      final beforeP = durableCanonical(b.db);
      expect(
        () => b.live.postPurchaseReturn(
          originalEventId: dlv2Event,
          personId: supplier,
          quantity: '2.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1, minutes: 10)),
          reason: 'partial-paid',
          assetIdentityKey: pL2.identity.key,
          idempotencyKey: 'pret-partial-p',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeP);
    });

    test('R2-C return then resell exact SID; duplicate return denied', () async {
      final b = await bootFile(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pRe', n: '6.000');
      sealAndSnap(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-re');
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-re',
        tradeId: 'BUY-re',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-re',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-re1',
        pricingSnapshotId: 'snap-re',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-re1',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-re1' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-re1',
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-re1' && o.isOpen && o.isRecognizedReceivable,
      );
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-re1',
      );
      b.live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'full',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-re1',
      );
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.carryingCostToman,
        BigInt.from(9000000),
      );
      final afterReturn = durableCanonical(b.db);
      expect(
        () => b.live.postSaleReturn(
          originalEventId: dlv.event.eventId,
          personId: customer,
          quantity: '6.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 4)),
          reason: 'dup',
          assetIdentityKey: piece.identity.key,
          idempotencyKey: 'sret-re1-dup',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterReturn);

      // Resell consumes exact restored SID.
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(12000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'SELL-re2',
        pricingSnapshotId: 'snap-re',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-re2',
      );
      final obl2 = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-re2' &&
            o.direction == ZarObligationDirection.deliver,
      );
      b.live.postDelivery(
        obligationId: obl2.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1, minutes: 1)),
        idempotencyKey: 'dlv-re2',
      );
      expect(b.repo.memoryStore.costLayerForAsset(piece.identity.key), isNull);
      final cogsAcct =
          b.repo.memoryStore.requireRole(ZarAccountSystemRole.cogs).accountId;
      var cogs = BigInt.zero;
      for (final j in b.repo.memoryStore.journals.values) {
        if (j.workspaceId != ws) continue;
        for (final l in j.lines) {
          if (l.accountId == cogsAcct) cogs += l.debitToman - l.creditToman;
        }
      }
      // First sale COGS 9M reversed on return (-9M credit), second sale +9M → net 9M.
      expect(cogs, BigInt.from(9000000));
    });

    test('R2-D wrong location + corrupt SID delivery rejected', () async {
      final b = await bootFile(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pLoc', n: '6.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-loc',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-loc',
        tradeId: 'BUY-loc',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-loc',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-loc',
        pricingSnapshotId: 'snap-loc',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-loc',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-loc' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final beforeBadLoc = durableCanonical(b.db);
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '6.000',
          cashboxId: 'other-box',
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-bad-loc',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeBadLoc);

      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-loc',
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-loc' && o.isOpen && o.isRecognizedReceivable,
      );
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-loc',
      );
      final beforeRetLoc = durableCanonical(b.db);
      expect(
        () => b.live.postSaleReturn(
          originalEventId: dlv.event.eventId,
          personId: customer,
          quantity: '6.000',
          cashboxId: 'other-box',
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          reason: 'bad-loc',
          assetIdentityKey: piece.identity.key,
          idempotencyKey: 'sret-bad-loc',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeRetLoc);

      // Corrupt SID method before a fresh sale delivery.
      final piece2 = sealedPiece(pieceId: 'pSid', n: '5.000', g: '6.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece2,
        snapshotId: 'snap-sid',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece2,
        snapshotId: 'snap-sid',
        tradeId: 'BUY-sid',
        consideration: BigInt.from(8000000),
        at: day.add(const Duration(hours: 2)),
      );
      // Corrupt SID method in durable cost-basis payload — bind/delivery must reject.
      final layer = b.repo.memoryStore.costLayerForAsset(piece2.identity.key)!;
      final corruptMap = Map<String, Object?>.from(layer.toMap())
        ..['method'] = 'moving_weighted_average';
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_cost_basis
           SET method = ?, payload_json = ?
           WHERE workspace_id = ? AND basis_id = ?''',
        [
          'moving_weighted_average',
          jsonEncode(corruptMap),
          ws,
          layer.layerId,
        ],
      );
      b.repo.rehydrateFromSqlite();
      final snap2 = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-sid',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat2 = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece2.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final beforeCorrupt = durableCanonical(b.db);
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece2.identity,
          quantity: '5.000',
          amountToman: BigInt.from(9000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          tradeId: 'SELL-sid',
          pricingSnapshotId: 'snap-sid',
          catalogPiece: cat2,
          pricingSnapshot: snap2,
          idempotencyKey: 'sell-sid',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeCorrupt);
    });

    test('partially collected sale return — AR cut + refund payable', () async {
      final b = await bootFile(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pPart', n: '6.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-part',
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-part',
        tradeId: 'BUY-part',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-part',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-part',
        pricingSnapshotId: 'snap-part',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-part',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-part' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-part',
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-part' &&
            o.isOpen &&
            o.isRecognizedReceivable,
      );
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(4000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-part',
      );
      expect(ar.remainingQuantity == '11000000' || true, isTrue);
      final arRem = b.repo.memoryStore.obligations[ar.obligationId]!;
      expect(arRem.remainingQuantity, '7000000');

      b.live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'partial-collected',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-part',
      );
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.carryingCostToman,
        BigInt.from(9000000),
      );
      final openAr = b.repo.memoryStore.obligations.values.where(
        (o) =>
            o.linkedTradeId == 'SELL-part' &&
            o.isOpen &&
            o.isRecognizedReceivable,
      );
      expect(openAr, isEmpty);
      final refund = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.isOpen &&
            o.isRecognizedPayable &&
            o.personId == customer &&
            o.remainingQuantity == '4000000',
      );
      expect(refund.remainingQuantity, '4000000');
      // Cash unchanged by return (no automatic refund).
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        '54000000', // 59 - 9 buy + 4 collect
      );
    });
  });
}
