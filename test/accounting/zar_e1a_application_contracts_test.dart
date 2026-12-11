import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_business_profile.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-A independent acceptance fixtures via application contracts.
/// Expected values are precomputed — not derived from the engine under test.
void main() {
  const ws = 'ws-e1a';
  const actor = 'owner-e1a';
  const cash = 'cash-e1a';
  final day = DateTime.utc(2026, 9, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

  group('A. partial purchase via application contracts', () {
    test(
      'buy 100g/1B; receive 40g; pay 300M → inv 40, carry 400M, AP 100M, '
      'exec 600M, remain 700M, no profit',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final queries = const ZarFinancialQueries();
        final gold = ZarAssetIdentity.gold(fineness: '750');

        final buy = cmds.postPurchaseAgreement(
          personId: 'sup-1',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-buy-100',
          idempotencyKey: 'e1a-a-trade',
        );
        final goldObl = buy.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        cmds.postDelivery(
          obligationId: goldObl.obligationId,
          quantity: '40',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'e1a-a-dlv',
        );
        cmds.postPayment(
          personId: 'sup-1',
          cashboxId: cash,
          amountToman: BigInt.from(300000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          idempotencyKey: 'e1a-a-pay',
        );

        final pos = queries.projectPurchasePosition(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'sup-1',
          tradeId: 't-buy-100',
          asset: gold,
          cashboxId: cash,
        );
        expect(pos.authority, ZarFinancialAuthorityKind.canonical);
        expect(pos.hasValue, isTrue);
        final p = pos.value!;
        expect(p.inventoryQuantity, '40');
        expect(p.carryingCostToman, BigInt.from(400000000));
        expect(p.recognizedPayableToman, BigInt.from(100000000));
        expect(p.unexecutedContractualToman, BigInt.from(600000000));
        expect(p.totalRemainingPaymentToman, BigInt.from(700000000));
        expect(p.periodProfitToman, BigInt.zero);
      },
    );
  });

  group('B. confirmed vs operational receivable', () {
    test(
      'confirmed AR 100M + provisional collect 40M → conf 100 / ops 60; '
      'rejected does not reduce',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
        final rev =
            store.requireRole(ZarAccountSystemRole.revenueSales).accountId;
        final cashAcct =
            store.requireRole(ZarAccountSystemRole.cashbox(cash)).accountId;

        void inject({
          required String eventId,
          required String sync,
          required List<ZarJournalLine> lines,
          required ZarSettlementEconomicType type,
        }) {
          store.events[eventId] = ZarAccountingEvent(
            eventId: eventId,
            workspaceId: ws,
            idempotencyKey: eventId,
            economicType: type,
            effectiveAt: day,
            createdAt: day,
            actorId: actor,
            payloadFingerprint: 'fp-$eventId',
          );
          store.eventSyncStatus[eventId] = sync;
          store.journals['j-$eventId'] = ZarJournalEntry(
            journalId: 'j-$eventId',
            workspaceId: ws,
            eventId: eventId,
            documentNumber: 'D-$eventId',
            effectiveAt: day,
            createdAt: day,
            periodId: store.openPeriod!.periodId,
            status: ZarJournalStatus.posted,
            policyVersion: store.policy.version,
            actorId: actor,
            lines: lines,
          );
        }

        inject(
          eventId: 'ar-open',
          sync: ZarAccountingLedgerStore.syncAcknowledged,
          type: ZarSettlementEconomicType.delivery,
          lines: [
            ZarJournalLine(
              lineId: 'ar1',
              accountId: ar,
              debitToman: BigInt.from(100000000),
              creditToman: BigInt.zero,
              personId: 'cust-b',
            ),
            ZarJournalLine(
              lineId: 'ar2',
              accountId: rev,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(100000000),
            ),
          ],
        );
        inject(
          eventId: 'col-prov',
          sync: ZarAccountingLedgerStore.syncProvisional,
          type: ZarSettlementEconomicType.collection,
          lines: [
            ZarJournalLine(
              lineId: 'c1',
              accountId: cashAcct,
              debitToman: BigInt.from(40000000),
              creditToman: BigInt.zero,
              cashboxId: cash,
            ),
            ZarJournalLine(
              lineId: 'c2',
              accountId: ar,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(40000000),
              personId: 'cust-b',
            ),
          ],
        );
        inject(
          eventId: 'col-rej',
          sync: ZarAccountingLedgerStore.syncRejected,
          type: ZarSettlementEconomicType.collection,
          lines: [
            ZarJournalLine(
              lineId: 'r1',
              accountId: cashAcct,
              debitToman: BigInt.from(10000000),
              creditToman: BigInt.zero,
              cashboxId: cash,
            ),
            ZarJournalLine(
              lineId: 'r2',
              accountId: ar,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(10000000),
              personId: 'cust-b',
            ),
          ],
        );

        final scopes = const ZarFinancialQueries().projectReceivableScopes(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'cust-b',
        );
        expect(scopes.authority, ZarFinancialAuthorityKind.canonical);
        expect(scopes.value!.confirmedToman, BigInt.from(100000000));
        expect(scopes.value!.operationalToman, BigInt.from(60000000));
      },
    );
  });

  group('C. foundation enabled but canonical unavailable', () {
    test('no legacy substitution; explicit unavailable; no fabricated profit',
        () {
      ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
      final queries = const ZarFinancialQueries();

      final cash = queries.projectCashbox(
        foundationEnabled: true,
        accountingRepo: null,
        cashboxId: 'main',
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(cash.authority, ZarFinancialAuthorityKind.unavailable);
      expect(cash.hasValue, isFalse);
      expect(cash.value, isNull);

      final summary = queries.getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: null,
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: ws,
        ),
        cashboxId: 'main',
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(summary.authority, ZarFinancialAuthorityKind.unavailable);
      expect(summary.value, isNull);
      expect(summary.reasonFa, isNotEmpty);

      final pos = queries.projectPurchasePosition(
        foundationEnabled: true,
        accountingRepo: null,
        personId: 'x',
        tradeId: 't',
        asset: ZarAssetIdentity.gold(fineness: '750'),
      );
      expect(pos.isUnavailable, isTrue);
      expect(pos.value, isNull);
    });
  });

  group('D. permissions via application commands', () {
    test(
      'unauthorized manual JE denied; cross-workspace denied; '
      'Simple/Pro does not elevate; bit alone ≠ full JE product',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final member = ZarUserPermissionSnapshot.fromMembership(
          userId: 'u-mem',
          workspaceId: ws,
          expectedWorkspaceId: ws,
          role: 'member',
          isActiveMember: true,
        );
        expect(member.canPostManualJournal, isFalse);

        final denied = ZarFinancialCommands.assertManualJournalAllowed(
          permissions: member,
          workspaceId: ws,
          uiMode: ZarAccountingUiMode.professional,
          profile: ZarBusinessProfile.meltedGoldSimple(workspaceId: ws),
        );
        expect(denied.allowed, isFalse);
        expect(denied.denialCode, 'manual_journal_denied');

        final cross = ZarUserPermissionSnapshot.fromMembership(
          userId: 'u-x',
          workspaceId: 'other',
          expectedWorkspaceId: ws,
          role: 'owner',
          isActiveMember: true,
        );
        final crossGate = ZarFinancialCommands.assertWorkspaceAccess(
          permissions: cross,
          workspaceId: ws,
        );
        expect(crossGate.allowed, isFalse);
        expect(crossGate.denialCode, 'cross_workspace');

        final owner = ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: ws,
        );
        // Permission bit is necessary but not proof of full manual JE product.
        expect(owner.canPostManualJournal, isTrue);
        expect(
          ZarFinancialCommands.assertManualJournalAllowed(
            permissions: owner,
            workspaceId: ws,
            uiMode: ZarAccountingUiMode.simple,
          ).allowed,
          isTrue,
        );

        final journals = repo.memoryStore.journals.values.toList();
        if (journals.isNotEmpty) {
          final result = cmds.postManualJournalReversal(
            permissions: member,
            workspaceId: ws,
            original: journals.first,
            actorId: 'u-mem',
            effectiveAt: day,
            idempotencyKey: 'e1a-d-denied',
            uiMode: ZarAccountingUiMode.professional,
          );
          expect(result.allowed, isFalse);
          expect(result.value, isNull);
        }
      },
    );
  });

  group('authority matrix', () {
    test('production defaults resolve to legacy', () {
      ZarAccountingFeatureFlags.resetToSafeDefaults();
      expect(ZarAccountingFeatureFlags.foundationEnabled, isFalse);
      expect(
        ZarFinancialAuthority.fromFlags(canonicalReady: false),
        ZarFinancialAuthorityKind.legacy,
      );
      expect(
        ZarFinancialAuthority.fromFlags(canonicalReady: true),
        ZarFinancialAuthorityKind.legacy,
      );
    });
  });
}
