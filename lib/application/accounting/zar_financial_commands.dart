import '../../domain/accounting/zar_accounting.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/industry/zar_business_profile.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../industry/zar_local_industry_trading_authority.dart';
import 'zar_financial_permission_gate.dart';

/// Denial / success envelope for gated financial commands.
class ZarFinancialCommandResult<T> {
  const ZarFinancialCommandResult._({
    required this.allowed,
    this.value,
    this.denialCode,
    this.denialFa,
  });

  factory ZarFinancialCommandResult.ok(T value) =>
      ZarFinancialCommandResult._(allowed: true, value: value);

  factory ZarFinancialCommandResult.denied({
    required String denialCode,
    required String denialFa,
  }) => ZarFinancialCommandResult._(
    allowed: false,
    denialCode: denialCode,
    denialFa: denialFa,
  );

  final bool allowed;
  final T? value;
  final String? denialCode;
  final String? denialFa;
}

/// Application write ports — wrap existing live writer / Quick Add bridge.
///
/// Every mutating path requires a trusted [ZarUserPermissionSnapshot] for the
/// intended workspace/actor. Domain/server controls remain authoritative.
class ZarFinancialCommands {
  ZarFinancialCommands({
    required this.writer,
    ZarQuickAddCanonicalBridge? quickAdd,
    this.industryAuthority,
    this.coinCatalog,
  }) : quickAdd = quickAdd ?? ZarQuickAddCanonicalBridge(writer);

  final ZarCanonicalLiveWriter writer;
  final ZarQuickAddCanonicalBridge quickAdd;

  /// Local industry authority for configured workspaces. When null, buy/sale
  /// skip industry gating (E1 parity / unconfigured harness). When non-null,
  /// authoritative repository state decides — caller profiles are not trusted.
  final ZarLocalIndustryTradingAuthority? industryAuthority;

  /// When attached, new coin trades require a workspace catalog identity.
  /// Null catalog is fail-closed. Isolated historical C2 fixtures attach
  /// [ZarIsolatedHistoricalC2CoinCatalogCompatibility] explicitly.
  final ZarCoinCatalogAuthority? coinCatalog;

  static ZarFinancialCommandResult<void> assertWorkspaceAccess({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? repositoryWorkspaceId,
  }) => ZarFinancialPermissionGate.requireAccess(
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    repositoryWorkspaceId: repositoryWorkspaceId,
  );

  static ZarFinancialCommandResult<void> assertManualJournalAllowed({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? repositoryWorkspaceId,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) => ZarFinancialPermissionGate.requireAccess(
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    repositoryWorkspaceId: repositoryWorkspaceId,
    requireManualJournal: true,
    uiMode: uiMode,
    profile: profile,
  );

  ZarFinancialCommandResult<void> _gateWrite({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    bool requireManualJournal = false,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) => ZarFinancialPermissionGate.requireAccess(
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    repositoryWorkspaceId: writer.repo.workspaceId,
    requireManualJournal: requireManualJournal,
    uiMode: uiMode,
    profile: profile,
  );

  /// Balance-dependent settlement/allocation against a person requires a
  /// complete canonical person projection. Incomplete history must not mutate
  /// journals / movements / obligations / outbox.
  ///
  /// Independent trade posts (buy/sell without settlement amounts) are not
  /// gated here.
  ZarFinancialCommandResult<void>? _denyIfPersonBalanceIncomplete({
    required String personId,
  }) {
    if (!ZarAccountingFeatureFlags.foundationEnabled) return null;
    if (!writer.repo.isReady) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'person_balance_unavailable',
        denialFa: 'مانده شخص برای تسویه/تخصیص در دسترس نیست.',
      );
    }
    final bal = const ZarCanonicalCustomerBalance().project(
      store: writer.repo.memoryStore,
      personId: personId,
      scope: ZarAccountingEffectScope.operational,
    );
    if (bal.completeness == ZarReportCompleteness.incomplete) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'person_balance_incomplete',
        denialFa:
            bal.completenessNoteFa ??
            'مانده شخص ناقص است؛ تسویه/تخصیص وابسته به مانده مسدود شد.',
      );
    }
    return null;
  }

  /// Direct asset delivery consumes an obligation even without cash settle.
  /// Reject unsafe / rejected / conflict / incomplete targets before mutate.
  /// Known idempotency keys pass through so domain can replay without new effects.
  ZarFinancialCommandResult<void>? _denyIfDeliveryTargetIneligible({
    required String obligationId,
    String? idempotencyKey,
  }) {
    if (!ZarAccountingFeatureFlags.foundationEnabled) return null;
    if (!writer.repo.isReady) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'delivery_target_unavailable',
        denialFa: 'تعهد تحویل برای اعتبارسنجی در دسترس نیست.',
      );
    }
    final store = writer.repo.memoryStore;
    if (idempotencyKey != null &&
        store.idempotencyToEventId.containsKey(idempotencyKey)) {
      // Legitimate identical replay — domain owns fingerprint / no-op semantics.
      return null;
    }
    final obl = store.obligations[obligationId];
    if (obl == null) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'obligation_not_found',
        denialFa: 'تعهد تحویل یافت نشد.',
      );
    }
    if (obl.workspaceId != store.workspaceId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'obligation_workspace_mismatch',
        denialFa: 'تعهد متعلق به workspace دیگری است.',
      );
    }
    final sync = store.eventSyncStatus[obl.eventId];
    if (sync == null ||
        sync == ZarAccountingLedgerStore.syncRejected ||
        sync == ZarAccountingLedgerStore.syncConflict) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'obligation_event_ineligible',
        denialFa: 'رویداد تعهد رد/تعارض/بدون وضعیت است؛ تحویل مجاز نیست.',
      );
    }
    if (!store.isOperationalEvent(obl.eventId)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'obligation_event_ineligible',
        denialFa: 'رویداد تعهد در دامنه عملیاتی نیست.',
      );
    }
    final scoped = ZarObligationScope.remaining(
      store: store,
      obligation: obl,
      scope: ZarAccountingEffectScope.operational,
    );
    if (scoped.isUnsafe) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'obligation_history_incomplete',
        denialFa: scoped.noteFa ?? 'تاریخچه تعهد ناقص است؛ تحویل مسدود شد.',
      );
    }
    if (!scoped.isOpenForScope) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'obligation_not_open',
        denialFa: 'تعهد برای تحویل باز نیست.',
      );
    }
    return null;
  }

  /// Domain validation failures must surface as command denials so callers
  /// never observe partial financial effects after a rejected write.
  /// Exact already-committed replay is resolved before fresh-trade eligibility.
  ZarFinancialCommandResult<ZarPostingReceipt>? _denyIfSilverFinenessUnconfirmed({
    required ZarAssetIdentity asset,
    required bool confirmed,
    String? idempotencyKey,
  }) {
    if (asset.assetType != ZarAssetType.silver) return null;
    if (idempotencyKey != null &&
        writer.repo.isReady &&
        writer.repo.memoryStore.idempotencyToEventId.containsKey(
          idempotencyKey,
        )) {
      return null;
    }
    try {
      ZarSilverIdentityGate.requireConfirmedFineness(
        asset: asset,
        confirmed: confirmed,
      );
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'silver_fineness_unconfirmed',
        denialFa: e.message,
      );
    }
    return null;
  }

  ZarFinancialCommandResult<ZarPostingReceipt>? _denyIfCoinCatalogBlocked({
    required String workspaceId,
    required ZarAssetIdentity asset,
    String? idempotencyKey,
  }) {
    if (asset.assetType != ZarAssetType.coin) return null;
    if (idempotencyKey != null &&
        writer.repo.isReady &&
        writer.repo.memoryStore.idempotencyToEventId.containsKey(
          idempotencyKey,
        )) {
      return null;
    }
    try {
      ZarCoinIdentityGate.requireCatalogForNewTrade(
        asset: asset,
        workspaceId: workspaceId,
        catalog: coinCatalog,
      );
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'coin_identity_rejected',
        denialFa: e.message,
      );
    }
    return null;
  }

  ZarFinancialCommandResult<T> _captureDomainWrite<T>(T Function() run) {
    try {
      return ZarFinancialCommandResult.ok(run());
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: e.message,
      );
    }
  }

  static bool _isBalanceDependentQuickAdd({
    required String operation,
    BigInt? settledToman,
  }) {
    final isSettlement = operation == 'دریافت' || operation == 'تحویل';
    final hasSettlement = settledToman != null && settledToman > BigInt.zero;
    return isSettlement || hasSettlement;
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postManualJournalReversal({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required ZarJournalEntry original,
    required String actorId,
    required DateTime effectiveAt,
    required String idempotencyKey,
    String? reason,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      requireManualJournal: true,
      uiMode: uiMode,
      profile: profile,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    if (original.workspaceId != workspaceId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'cross_workspace',
        denialFa: 'سند متعلق به workspace دیگری است.',
      );
    }
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    if (!ZarAccountingFeatureFlags.foundationEnabled) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'foundation_off',
        denialFa: 'Accounting Core برای سند دستی فعال نیست.',
      );
    }
    try {
      final before = writer.repo.memoryStore.journals.length;
      final receipt = writer.repo.post(
        ZarPostAccountingCommand(
          workspaceId: workspaceId,
          idempotencyKey: idempotencyKey,
          actorId: actorId,
          economicType: ZarSettlementEconomicType.adjustment,
          effectiveAt: effectiveAt,
          payload: {
            'kind': 'journal_reversal',
            'reversesJournalId': original.journalId,
            'documentNumber': 'REV-${original.documentNumber}',
            'memo': reason == null || reason.trim().isEmpty
                ? 'ابطال سند ${original.documentNumber}'
                : 'ابطال سند ${original.documentNumber};reason=${reason.trim()}',
          },
        ),
      );
      assert(writer.repo.memoryStore.journals.length >= before);
      return ZarFinancialCommandResult.ok(receipt);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: e.message,
      );
    }
  }

  /// Authoritative local industry gate. [industryProfileHint] is ignored for
  /// operational permission (may be stale/foreign/omitted).
  ///
  /// Narrow gates: B3 purchase and/or B4 sale/returns — never broad QA alone.
  ZarFinancialCommandResult<void> _denyIfIndustryNewTradingBlocked({
    required String workspaceId,
    required ZarAssetIdentity asset,
    String? idempotencyKey,
    bool allowManufacturedPurchaseReceive = false,
    bool allowManufacturedSaleReturns = false,
  }) {
    if (asset.isManufacturedGold &&
        !ZarAccountingFeatureFlags.manufacturedFinancialPostingEnabled &&
        !(allowManufacturedPurchaseReceive &&
            ZarAccountingFeatureFlags.manufacturedPurchaseReceiveEnabled) &&
        !(allowManufacturedSaleReturns &&
            ZarAccountingFeatureFlags.manufacturedSaleReturnsEnabled)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'manufactured_financial_unavailable',
        denialFa: 'ثبت مالی طلای ساخته‌شده تا پذیرش بستهٔ مالی بعدی مجاز نیست.',
      );
    }
    final b4ManufacturedSalePath =
        asset.isManufacturedGold &&
        allowManufacturedSaleReturns &&
        ZarAccountingFeatureFlags.manufacturedSaleReturnsEnabled;
    if (industryAuthority == null) {
      if (b4ManufacturedSalePath) {
        // Missing bound authority must not reopen an unconfigured legacy path
        // for new manufactured application sales. Isolated canonical fixtures
        // continue to use the live writer directly.
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_config_unavailable',
          denialFa: 'مرجع پیکربندی صنفی برای فروش مصنوعات متصل نیست.',
        );
      }
      // No bound authority → treat as unconfigured harness / E1 fixture path.
      return ZarFinancialCommandResult.ok(null);
    }
    if (idempotencyKey != null &&
        writer.repo.isReady &&
        writer.repo.memoryStore.idempotencyToEventId.containsKey(
          idempotencyKey,
        )) {
      // Already-accepted identical replay is not a new economic transaction.
      return ZarFinancialCommandResult.ok(null);
    }
    // B4 DEV: unique-piece sale uses configured manufactured activity + explicit
    // enabled trading asset without promoting FeatureRegistry readiness or
    // unlocking Quick Add / SKU-WAC.
    if (b4ManufacturedSalePath) {
      return industryAuthority!.denyIfManufacturedDevSaleNotConfigured(
        workspaceId: workspaceId,
        asset: asset,
      );
    }
    return industryAuthority!.denyNewTradingIfRestricted(
      workspaceId: workspaceId,
      asset: asset,
      ledger: writer.repo.isReady ? writer.repo.memoryStore : null,
    );
  }

  ZarAssetIdentity? _meltedAssetForReturnPath({
    required String originalEventId,
    String? assetIdentityKey,
  }) {
    if (assetIdentityKey != null && assetIdentityKey.trim().isNotEmpty) {
      return ZarAssetIdentity.parse(assetIdentityKey.trim());
    }
    if (!writer.repo.isReady) return null;
    final store = writer.repo.memoryStore;
    for (final m in store.movements.values) {
      if (m.eventId != originalEventId) continue;
      return m.assetIdentity;
    }
    return null;
  }

  /// Explicit C3 paths (quote bind or lot bind) require authoritative industry
  /// configuration. Legacy E1 unconfigured harness paths stay unchanged.
  ZarFinancialCommandResult<void> _denyIfExplicitMeltedC3WithoutIndustry({
    required String workspaceId,
    required ZarAssetIdentity asset,
    required bool explicitC3Path,
    String? idempotencyKey,
    bool settlementOrReturn = false,
  }) {
    if (!explicitC3Path || !asset.isMeltedGold) {
      return ZarFinancialCommandResult.ok(null);
    }
    if (idempotencyKey != null &&
        writer.repo.isReady &&
        writer.repo.memoryStore.idempotencyToEventId.containsKey(
          idempotencyKey,
        )) {
      return ZarFinancialCommandResult.ok(null);
    }
    if (industryAuthority == null) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'مرجع پیکربندی صنفی برای مسیر C3 آب‌شده متصل نیست.',
      );
    }
    return industryAuthority!.denyIfMeltedC3NotConfigured(
      workspaceId: workspaceId,
      asset: asset,
      requireEnabledAsset: !settlementOrReturn,
      ledger: writer.repo.isReady ? writer.repo.memoryStore : null,
    );
  }

  bool _originalEventHasC3Binding(String originalEventId) {
    if (!writer.repo.isReady) return false;
    return writer.repo.db
        .loadMeltedLotBindings(writer.repo.workspaceId)
        .any((b) => b.eventId == originalEventId);
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postPurchaseAgreement({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String personId,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    required String tradeId,
    String? idempotencyKey,
    String? pricingSnapshotId,
    Map<String, Object?>? catalogPiece,
    Map<String, Object?>? pricingSnapshot,
    ZarMeltedQuotationEnvelope? acceptedQuotation,
    bool silverFinenessConfirmed = false,
    @Deprecated('Ignored for trading permission; authoritative config is used')
    ZarBusinessProfile? industryProfile,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      profile: industryProfile,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final industryGate = _denyIfIndustryNewTradingBlocked(
      workspaceId: workspaceId,
      asset: asset,
      idempotencyKey: idempotencyKey,
      allowManufacturedPurchaseReceive: true,
    );
    if (!industryGate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: industryGate.denialCode!,
        denialFa: industryGate.denialFa!,
      );
    }
    final c3Industry = _denyIfExplicitMeltedC3WithoutIndustry(
      workspaceId: workspaceId,
      asset: asset,
      explicitC3Path: acceptedQuotation != null,
      idempotencyKey: idempotencyKey,
    );
    if (!c3Industry.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: c3Industry.denialCode!,
        denialFa: c3Industry.denialFa!,
      );
    }
    final coinGate = _denyIfCoinCatalogBlocked(
      workspaceId: workspaceId,
      asset: asset,
      idempotencyKey: idempotencyKey,
    );
    if (coinGate != null) return coinGate;
    final silverGate = _denyIfSilverFinenessUnconfirmed(
      asset: asset,
      confirmed: silverFinenessConfirmed,
      idempotencyKey: idempotencyKey,
    );
    if (silverGate != null) return silverGate;
    if (asset.isManufacturedGold) {
      writer.repo.bindManufacturedAuthSession(permissions);
    }
    return _captureDomainWrite(() {
      Map<String, Object?>? quoteBind;
      if (acceptedQuotation != null) {
        quoteBind = ZarMeltedC3CommandGate.bindAcceptedQuotation(
          quotation: acceptedQuotation,
          asset: asset,
          quantity: quantity,
          amountToman: amountToman,
        );
      }
      return writer.postTradeAgreement(
        personId: personId,
        side: 'buy',
        asset: asset,
        quantity: quantity,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        tradeId: tradeId,
        idempotencyKey: idempotencyKey,
        pricingSnapshotId: pricingSnapshotId,
        catalogPiece: catalogPiece,
        pricingSnapshot: pricingSnapshot,
        meltedQuotationBind: quoteBind,
      );
    });
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postSaleAgreement({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String personId,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    required String tradeId,
    String? idempotencyKey,
    String? pricingSnapshotId,
    Map<String, Object?>? catalogPiece,
    Map<String, Object?>? pricingSnapshot,
    ZarMeltedQuotationEnvelope? acceptedQuotation,
    bool silverFinenessConfirmed = false,
    @Deprecated('Ignored for trading permission; authoritative config is used')
    ZarBusinessProfile? industryProfile,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      profile: industryProfile,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final industryGate = _denyIfIndustryNewTradingBlocked(
      workspaceId: workspaceId,
      asset: asset,
      idempotencyKey: idempotencyKey,
      allowManufacturedSaleReturns: true,
    );
    if (!industryGate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: industryGate.denialCode!,
        denialFa: industryGate.denialFa!,
      );
    }
    final c3Industry = _denyIfExplicitMeltedC3WithoutIndustry(
      workspaceId: workspaceId,
      asset: asset,
      explicitC3Path: acceptedQuotation != null,
      idempotencyKey: idempotencyKey,
    );
    if (!c3Industry.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: c3Industry.denialCode!,
        denialFa: c3Industry.denialFa!,
      );
    }
    final coinGate = _denyIfCoinCatalogBlocked(
      workspaceId: workspaceId,
      asset: asset,
      idempotencyKey: idempotencyKey,
    );
    if (coinGate != null) return coinGate;
    final silverGate = _denyIfSilverFinenessUnconfirmed(
      asset: asset,
      confirmed: silverFinenessConfirmed,
      idempotencyKey: idempotencyKey,
    );
    if (silverGate != null) return silverGate;
    if (asset.isManufacturedGold) {
      writer.repo.bindManufacturedAuthSession(permissions);
    }
    return _captureDomainWrite(() {
      Map<String, Object?>? quoteBind;
      if (acceptedQuotation != null) {
        quoteBind = ZarMeltedC3CommandGate.bindAcceptedQuotation(
          quotation: acceptedQuotation,
          asset: asset,
          quantity: quantity,
          amountToman: amountToman,
        );
      }
      return writer.postTradeAgreement(
        personId: personId,
        side: 'sell',
        asset: asset,
        quantity: quantity,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        tradeId: tradeId,
        idempotencyKey: idempotencyKey,
        meltedQuotationBind: quoteBind,
        pricingSnapshotId: pricingSnapshotId,
        catalogPiece: catalogPiece,
        pricingSnapshot: pricingSnapshot,
      );
    });
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postDelivery({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String obligationId,
    required String quantity,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    bool transferControl = true,
    BigInt? settleAmountToman,
    String? settleCashboxId,
    String? idempotencyKey,
    String? meltedLotId,
    Map<String, Object?>? jewelryAttributes,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final targetGate = _denyIfDeliveryTargetIneligible(
      obligationId: obligationId,
      idempotencyKey: idempotencyKey,
    );
    if (targetGate != null) {
      return ZarFinancialCommandResult.denied(
        denialCode: targetGate.denialCode!,
        denialFa: targetGate.denialFa!,
      );
    }
    if (settleAmountToman != null && settleAmountToman > BigInt.zero) {
      final obl = writer.repo.memoryStore.obligations[obligationId];
      final personId = obl?.personId;
      if (personId != null) {
        final balGate = _denyIfPersonBalanceIncomplete(personId: personId);
        if (balGate != null) {
          return ZarFinancialCommandResult.denied(
            denialCode: balGate.denialCode!,
            denialFa: balGate.denialFa!,
          );
        }
      }
    }
    final oblForC3 = writer.repo.memoryStore.obligations[obligationId];
    if (oblForC3 != null &&
        (meltedLotId != null && meltedLotId.trim().isNotEmpty)) {
      final c3Industry = _denyIfExplicitMeltedC3WithoutIndustry(
        workspaceId: workspaceId,
        asset: oblForC3.assetIdentity,
        explicitC3Path: true,
        idempotencyKey: idempotencyKey,
        settlementOrReturn: false,
      );
      if (!c3Industry.allowed) {
        return ZarFinancialCommandResult.denied(
          denialCode: c3Industry.denialCode!,
          denialFa: c3Industry.denialFa!,
        );
      }
    }
    return _captureDomainWrite(
      () => writer.postDelivery(
        obligationId: obligationId,
        quantity: quantity,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        transferControl: transferControl,
        settleAmountToman: settleAmountToman,
        settleCashboxId: settleCashboxId,
        idempotencyKey: idempotencyKey,
        meltedLotId: meltedLotId,
        jewelryAttributes: jewelryAttributes,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postCollection({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final balGate = _denyIfPersonBalanceIncomplete(personId: personId);
    if (balGate != null) {
      return ZarFinancialCommandResult.denied(
        denialCode: balGate.denialCode!,
        denialFa: balGate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postCollection(
        personId: personId,
        cashboxId: cashboxId,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        obligationId: obligationId,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postPayment({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final balGate = _denyIfPersonBalanceIncomplete(personId: personId);
    if (balGate != null) {
      return ZarFinancialCommandResult.denied(
        denialCode: balGate.denialCode!,
        denialFa: balGate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postPayablePayment(
        personId: personId,
        cashboxId: cashboxId,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        obligationId: obligationId,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  /// Supplier prepay before delivery — creates advance, not recognized AP.
  ZarFinancialCommandResult<ZarPostingReceipt> postSupplierPrepayment({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? tradeId,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postSupplierPrepayment(
        personId: personId,
        cashboxId: cashboxId,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        tradeId: tradeId,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> postQuickAdd({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String assetLabel,
    required String personId,
    required String amount,
    required String? currencyCode,
    required String? goldFineness,
    required BigInt? totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    String? pricingSnapshotId,
    String? meltedLotId,
    ZarMeltedQuotationEnvelope? acceptedQuotation,
    bool silverFinenessConfirmed = false,
    String? jewelryMetalNetGrams,
    String? jewelryStoneCarats,
    String? jewelryMetalFineness,
    String? jewelrySerial,
    String? jewelryCertificate,
    String? jewelrySku,
    bool jewelryCustody = false,
    String? tx16ObligationId,
    String? tx16AgreedRateToman,
    String? tx16AgreedRateAt,
    String? tx16EquivalentToman,
    String? tx16TomanCashAmount,
    String? tx16AgreementEventId,
    bool? tx16ConfirmReceipt,
    void Function()? opsWriter,
    void Function()? beforePost,
    String? debugFailAt,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    if (_isBalanceDependentQuickAdd(
      operation: operation,
      settledToman: settledToman,
    )) {
      final balGate = _denyIfPersonBalanceIncomplete(personId: personId);
      if (balGate != null) {
        return ZarFinancialCommandResult.denied(
          denialCode: balGate.denialCode!,
          denialFa: balGate.denialFa!,
        );
      }
    }

    // New buy/sale Quick Add must honor the same local industry authority as
    // postPurchaseAgreement / postSaleAgreement. Receive/deliver/settlement of
    // existing obligations are not gated as new trading.
    final isBuy = operation == 'خرید';
    final isSell = operation == 'فروش';
    var suppressOpsWriterForCompleteReplay = false;
    Map<String, Object?>? quoteBind;
    if (isBuy || isSell) {
      late final ZarAssetIdentity asset;
      try {
        asset = ZarQuickAddCanonicalBridge.assetFromDraft(
          assetLabel: assetLabel,
          currencyCode: currencyCode,
          goldFineness: goldFineness,
        );
      } on FormatException catch (e) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'domain_rejected',
          denialFa: e.message,
        );
      }
      if (totalToman == null || totalToman <= BigInt.zero) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'domain_rejected',
          denialFa: 'مبلغ معامله برای ثبت مالی الزامی است.',
        );
      }
      if (asset.isJewelryPiece && writer.repo.isReady) {
        final existing = writer.repo.memoryStore.jewelryCatalog.lookup(
          asset.jewelryPieceId ?? '',
        );
        if (existing != null) {
          String keep(String? supplied, String proven, String label) {
            final raw = (supplied ?? '').trim();
            if (raw.isEmpty) return proven;
            if (normalizeDecimal(raw) != normalizeDecimal(proven) &&
                raw != proven) {
              throw FormatException(
                'ویژگی $label قطعه جواهر با منشأ اصلی هم‌خوان نیست.',
              );
            }
            return proven;
          }
          try {
            jewelryMetalNetGrams = keep(
              jewelryMetalNetGrams,
              existing.metalNetGrams,
              'فلز',
            );
            jewelryStoneCarats = keep(
              jewelryStoneCarats,
              existing.stoneCarats,
              'سنگ',
            );
            jewelryMetalFineness = keep(
              jewelryMetalFineness,
              existing.metalFineness,
              'عیار',
            );
          } on FormatException catch (e) {
            return ZarFinancialCommandResult.denied(
              denialCode: 'domain_rejected',
              denialFa: e.message,
            );
          }
        }
      }
      if (asset.isManufacturedGold) {
        writer.repo.bindManufacturedAuthSession(permissions);
      }
      if (acceptedQuotation != null) {
        try {
          quoteBind = ZarMeltedC3CommandGate.bindAcceptedQuotation(
            quotation: acceptedQuotation,
            asset: asset,
            quantity: amount,
            amountToman: totalToman,
          );
        } on FormatException catch (e) {
          return ZarFinancialCommandResult.denied(
            denialCode: 'domain_rejected',
            denialFa: e.message,
          );
        }
      }
      final compound = _evaluateQuickAddCompoundIndustryGate(
        workspaceId: workspaceId,
        asset: asset,
        opsDocumentId: opsDocumentId,
        operation: operation,
        personId: personId,
        amount: amount,
        goldFineness: goldFineness,
        totalToman: totalToman,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        deliveredQuantity: deliveredQuantity,
        settledToman: settledToman,
        pricingSnapshotId: pricingSnapshotId,
        meltedLotId: meltedLotId,
        meltedQuotationBind: quoteBind,
        jewelryMetalNetGrams: jewelryMetalNetGrams,
        jewelryStoneCarats: jewelryStoneCarats,
        jewelryMetalFineness: jewelryMetalFineness,
      );
      if (compound.denial != null) {
        return ZarFinancialCommandResult.denied(
          denialCode: compound.denial!.denialCode!,
          denialFa: compound.denial!.denialFa!,
        );
      }
      suppressOpsWriterForCompleteReplay = compound.completeIdenticalReplay;
      if (!compound.completeIdenticalReplay) {
        final coinGate = _denyIfCoinCatalogBlocked(
          workspaceId: workspaceId,
          asset: asset,
        );
        if (coinGate != null) {
          return ZarFinancialCommandResult.denied(
            denialCode: coinGate.denialCode!,
            denialFa: coinGate.denialFa!,
          );
        }
        final silverGate = _denyIfSilverFinenessUnconfirmed(
          asset: asset,
          confirmed: silverFinenessConfirmed,
        );
        if (silverGate != null) {
          return ZarFinancialCommandResult.denied(
            denialCode: silverGate.denialCode!,
            denialFa: silverGate.denialFa!,
          );
        }
      }
    } else if (operation == 'دریافت' || operation == 'تحویل') {
      final root = ZarQuickAddCompoundPlanner.rootFor(opsDocumentId);
      if (writer.repo.isReady &&
          writer.repo.memoryStore.idempotencyToEventId.containsKey(
            '$root:delivery',
          )) {
        suppressOpsWriterForCompleteReplay = true;
      }
      if (assetLabel == 'جواهر' && writer.repo.isReady) {
        try {
          final asset = ZarQuickAddCanonicalBridge.assetFromDraft(
            assetLabel: assetLabel,
            currencyCode: currencyCode,
            goldFineness: goldFineness,
          );
          final existing = writer.repo.memoryStore.jewelryCatalog.lookup(
            asset.jewelryPieceId ?? '',
          );
          if (existing != null) {
            if ((jewelryMetalNetGrams ?? '').trim().isEmpty) {
              jewelryMetalNetGrams = existing.metalNetGrams;
            }
            if ((jewelryStoneCarats ?? '').trim().isEmpty) {
              jewelryStoneCarats = existing.stoneCarats;
            }
            if ((jewelryMetalFineness ?? '').trim().isEmpty) {
              jewelryMetalFineness = existing.metalFineness;
            }
          }
        } on FormatException catch (e) {
          return ZarFinancialCommandResult.denied(
            denialCode: 'domain_rejected',
            denialFa: e.message,
          );
        }
      }
    }

    return _captureDomainWrite(
      () => quickAdd.postFromQuickAddDraft(
        opsDocumentId: opsDocumentId,
        operation: operation,
        assetLabel: assetLabel,
        personId: personId,
        amount: amount,
        currencyCode: currencyCode,
        goldFineness: goldFineness,
        totalToman: totalToman,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        deliveredQuantity: deliveredQuantity,
        settledToman: settledToman,
        pricingSnapshotId: pricingSnapshotId,
        meltedLotId: meltedLotId,
        meltedQuotationBind: quoteBind,
        jewelryMetalNetGrams: jewelryMetalNetGrams,
        jewelryStoneCarats: jewelryStoneCarats,
        jewelryMetalFineness: jewelryMetalFineness,
        jewelrySerial: jewelrySerial,
        jewelryCertificate: jewelryCertificate,
        jewelrySku: jewelrySku,
        jewelryCustody: jewelryCustody,
        tx16ObligationId: tx16ObligationId,
        tx16AgreedRateToman: tx16AgreedRateToman,
        tx16AgreedRateAt: tx16AgreedRateAt,
        tx16EquivalentToman: tx16EquivalentToman,
        tx16TomanCashAmount: tx16TomanCashAmount,
        tx16AgreementEventId: tx16AgreementEventId,
        tx16ConfirmReceipt: tx16ConfirmReceipt,
        opsWriter: suppressOpsWriterForCompleteReplay ? null : opsWriter,
        beforePost: suppressOpsWriterForCompleteReplay ? null : beforePost,
        debugFailAt: debugFailAt,
      ),
    );
  }

  /// Intended Quick Add buy/sell idempotency keys for this request shape.
  ///
  /// Delegates to [ZarQuickAddCompoundPlanner] so the gate and bridge cannot
  /// diverge on child key selection.
  static List<String> quickAddBuySellIdempotencyKeys({
    required String opsDocumentId,
    required String operation,
    required String deliveredQuantity,
    BigInt? settledToman,
  }) => ZarQuickAddCompoundPlanner.intendedKeysForShape(
    opsDocumentId: opsDocumentId,
    operation: operation,
    deliveredQuantity: deliveredQuantity,
    settledToman: settledToman,
  ).toList(growable: false);

  /// Compound-aware industry decision for Quick Add buy/sale.
  ///
  /// Exact identical replay requires key-set equality against the authoritative
  /// persisted compound for this ops root **and** canonical payload fingerprint
  /// equality per planned command. Subset / superset / substituted-child /
  /// changed-child-payload requests are not identical replays.
  ({ZarFinancialCommandResult<void>? denial, bool completeIdenticalReplay})
  _evaluateQuickAddCompoundIndustryGate({
    required String workspaceId,
    required ZarAssetIdentity asset,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required String amount,
    required String? goldFineness,
    required BigInt totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    required String deliveredQuantity,
    BigInt? settledToman,
    String? pricingSnapshotId,
    String? meltedLotId,
    Map<String, Object?>? meltedQuotationBind,
    String? jewelryMetalNetGrams,
    String? jewelryStoneCarats,
    String? jewelryMetalFineness,
  }) {
    // B5.3: narrow unique-piece Quick Add uses purchase/sale gates — never
    // require the broad manufacturedFinancialPostingEnabled flag. SKU and
    // missing immutable pricing snapshot stay unavailable (B4 residual).
    if (asset.isManufacturedGold) {
      final isBuyOp = operation == 'خرید';
      final isSellOp = operation == 'فروش';
      final purchaseOk =
          ZarAccountingFeatureFlags.manufacturedPurchaseReceiveEnabled ||
          ZarAccountingFeatureFlags.manufacturedFinancialPostingEnabled;
      final saleOk =
          ZarAccountingFeatureFlags.manufacturedSaleReturnsEnabled ||
          ZarAccountingFeatureFlags.manufacturedFinancialPostingEnabled;
      final snapOk = (pricingSnapshotId ?? '').trim().isNotEmpty;
      if (asset.isManufacturedSku ||
          !snapOk ||
          (isBuyOp && !purchaseOk) ||
          (isSellOp && !saleOk) ||
          (!isBuyOp && !isSellOp)) {
        return (
          denial: ZarFinancialCommandResult.denied(
            denialCode: 'manufactured_financial_unavailable',
            denialFa:
                'ثبت مالی طلای ساخته‌شده تا پذیرش بستهٔ مالی بعدی مجاز نیست.',
          ),
          completeIdenticalReplay: false,
        );
      }
    }
    if (industryAuthority == null) {
      return (denial: null, completeIdenticalReplay: false);
    }
    if (!writer.repo.isReady) {
      final industry = industryAuthority!.denyNewTradingIfRestricted(
        workspaceId: workspaceId,
        asset: asset,
        ledger: null,
      );
      return (
        denial: industry.allowed ? null : industry,
        completeIdenticalReplay: false,
      );
    }
    final store = writer.repo.memoryStore;
    late final ZarQuickAddCompoundPlan plan;
    try {
      plan = ZarQuickAddCompoundPlanner.planBuySell(
        opsDocumentId: opsDocumentId,
        operation: operation,
        asset: asset,
        personId: personId,
        amount: amount,
        goldFineness: goldFineness,
        totalToman: totalToman,
        cashboxId: cashboxId,
        deliveredQuantity: deliveredQuantity,
        settledToman: settledToman,
        pricingSnapshotId: pricingSnapshotId,
        meltedLotId: meltedLotId,
        meltedQuotationBind: meltedQuotationBind,
        jewelryAttributes: asset.isJewelryPiece
            ? {
                if ((jewelryMetalNetGrams ?? '').trim().isNotEmpty)
                  'metalNetGrams': jewelryMetalNetGrams!.trim(),
                if ((jewelryStoneCarats ?? '').trim().isNotEmpty)
                  'stoneCarats': jewelryStoneCarats!.trim(),
                if ((jewelryMetalFineness ?? '').trim().isNotEmpty)
                  'metalFineness': jewelryMetalFineness!.trim(),
              }
            : null,
      );
    } on FormatException catch (e) {
      return (
        denial: ZarFinancialCommandResult.denied(
          denialCode: 'domain_rejected',
          denialFa: e.message,
        ),
        completeIdenticalReplay: false,
      );
    }

    final persisted = ZarQuickAddCompoundPlanner.persistedKeys(
      store,
      opsDocumentId,
    );
    final exact = ZarQuickAddCompoundPlanner.isExactIdenticalReplay(
      store: store,
      workspaceId: workspaceId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      plan: plan,
    );
    if (exact) {
      return (denial: null, completeIdenticalReplay: true);
    }

    // Manufactured unique-piece Quick Add uses the same E2-A configured
    // activity + tradingAssets eligibility as B4 DEV sales — without requiring
    // FeatureRegistry readiness promotion.
    // Non-identical requests against an existing compound root are conflicts
    // (subset / extension / changed child) — including when industry still allows.
    if (persisted.isNotEmpty) {
      return (
        denial: ZarFinancialCommandResult.denied(
          denialCode: 'industry_compound_conflict',
          denialFa:
              'درخواست مرکب با معاملهٔ قبلی یکسان نیست؛ تحویل/تسویهٔ جدید تحت محدودیت صنفی مجاز نیست.',
        ),
        completeIdenticalReplay: false,
      );
    }
    final industry = asset.isManufacturedPiece
        ? industryAuthority!.denyIfManufacturedDevSaleNotConfigured(
            workspaceId: workspaceId,
            asset: asset,
          )
        : industryAuthority!.denyNewTradingIfRestricted(
            workspaceId: workspaceId,
            asset: asset,
            ledger: store,
          );
    if (industry.allowed) {
      return (denial: null, completeIdenticalReplay: false);
    }
    return (denial: industry, completeIdenticalReplay: false);
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postSaleReturn({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String originalEventId,
    required String personId,
    required String quantity,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String? assetIdentityKey,
    String? idempotencyKey,
    String? meltedLotId,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final lotTrim = meltedLotId?.trim();
    final implicitC3Return = _originalEventHasC3Binding(originalEventId);
    if ((lotTrim != null && lotTrim.isNotEmpty) || implicitC3Return) {
      final asset = _meltedAssetForReturnPath(
        assetIdentityKey: assetIdentityKey,
        originalEventId: originalEventId,
      );
      if (asset != null) {
        final c3Industry = _denyIfExplicitMeltedC3WithoutIndustry(
          workspaceId: workspaceId,
          asset: asset,
          explicitC3Path: true,
          idempotencyKey: idempotencyKey,
          settlementOrReturn: true,
        );
        if (!c3Industry.allowed) {
          return ZarFinancialCommandResult.denied(
            denialCode: c3Industry.denialCode!,
            denialFa: c3Industry.denialFa!,
          );
        }
      }
    }
    return _captureDomainWrite(
      () => writer.postSaleReturn(
        originalEventId: originalEventId,
        personId: personId,
        quantity: quantity,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        reason: reason,
        assetIdentityKey: assetIdentityKey,
        idempotencyKey: idempotencyKey,
        meltedLotId: meltedLotId,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postPurchaseReturn({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String originalEventId,
    required String personId,
    required String quantity,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String? assetIdentityKey,
    String? idempotencyKey,
    String? meltedLotId,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final lotTrimPr = meltedLotId?.trim();
    final implicitC3PurchaseReturn = _originalEventHasC3Binding(
      originalEventId,
    );
    if ((lotTrimPr != null && lotTrimPr.isNotEmpty) ||
        implicitC3PurchaseReturn) {
      final asset = _meltedAssetForReturnPath(
        assetIdentityKey: assetIdentityKey,
        originalEventId: originalEventId,
      );
      if (asset != null) {
        final c3Industry = _denyIfExplicitMeltedC3WithoutIndustry(
          workspaceId: workspaceId,
          asset: asset,
          explicitC3Path: true,
          idempotencyKey: idempotencyKey,
          settlementOrReturn: true,
        );
        if (!c3Industry.allowed) {
          return ZarFinancialCommandResult.denied(
            denialCode: c3Industry.denialCode!,
            denialFa: c3Industry.denialFa!,
          );
        }
      }
    }
    return _captureDomainWrite(
      () => writer.postPurchaseReturn(
        originalEventId: originalEventId,
        personId: personId,
        quantity: quantity,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        reason: reason,
        assetIdentityKey: assetIdentityKey,
        idempotencyKey: idempotencyKey,
        meltedLotId: meltedLotId,
      ),
    );
  }

  /// Customer advance / prepay before sale delivery — not recognized AR.
  ZarFinancialCommandResult<ZarPostingReceipt> postCustomerAdvance({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? tradeId,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postCustomerAdvance(
        personId: personId,
        cashboxId: cashboxId,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        tradeId: tradeId,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postAgreementCancellation({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String tradeId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postAgreementCancellation(
        tradeId: tradeId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        reason: reason,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postControlledManualJournal({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    required List<Map<String, Object?>> lines,
    String? idempotencyKey,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      requireManualJournal: true,
      uiMode: uiMode,
      profile: profile,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postControlledManualJournal(
        actorId: actorId,
        effectiveAt: effectiveAt,
        reason: reason,
        lines: lines,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  /// Isolated DEV/LAB no-loss fineness transformation. Writer boundary remains
  /// authoritative; this command gate is not sufficient isolation.
  ZarFinancialCommandResult<ZarPostingReceipt>
  postNoLossFinenessTransformation({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String sourceLotId,
    required String destLotId,
    required String sourceAlloyGrams,
    required String destAlloyGrams,
    required String sourceFineness,
    required String destFineness,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String policyId = ZarC4NoLossPolicy.policyId,
    String policyVersion = ZarC4NoLossPolicy.policyVersion,
    String? idempotencyKey,
    Map<String, Object?> extraPayload = const {},
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    if (!ZarC4NoLossPolicy.isDisposableLabWorkspaceId(workspaceId)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'c4_lab_workspace_required',
        denialFa: 'تبدیل عیار C4 فقط در فضای کاری آزمایشگاهی ایزوله مجاز است.',
      );
    }
    return _captureDomainWrite(
      () => writer.postNoLossFinenessTransformation(
        sourceLotId: sourceLotId,
        destLotId: destLotId,
        sourceAlloyGrams: sourceAlloyGrams,
        destAlloyGrams: destAlloyGrams,
        sourceFineness: sourceFineness,
        destFineness: destFineness,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        reason: reason,
        policyId: policyId,
        policyVersion: policyVersion,
        idempotencyKey: idempotencyKey,
        extraPayload: extraPayload,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt>
  reverseNoLossFinenessTransformation({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String originalEventId,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String policyId = ZarC4NoLossPolicy.policyId,
    String policyVersion = ZarC4NoLossPolicy.policyVersion,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    if (!ZarC4NoLossPolicy.isDisposableLabWorkspaceId(workspaceId)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'c4_lab_workspace_required',
        denialFa: 'تبدیل عیار C4 فقط در فضای کاری آزمایشگاهی ایزوله مجاز است.',
      );
    }
    return _captureDomainWrite(
      () => writer.reverseNoLossFinenessTransformation(
        originalEventId: originalEventId,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        reason: reason,
        policyId: policyId,
        policyVersion: policyVersion,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  /// Native or Toman cashbox transfer through the existing live writer.
  ZarFinancialCommandResult<ZarPostingReceipt> postTransfer({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String fromCashboxId,
    required String toCashboxId,
    required String actorId,
    required DateTime effectiveAt,
    BigInt? amountToman,
    ZarAssetIdentity? asset,
    String? quantity,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postTransfer(
        fromCashboxId: fromCashboxId,
        toCashboxId: toCashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        amountToman: amountToman,
        asset: asset,
        quantity: quantity,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postE2h({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required ZarSettlementEconomicType economicType,
    required Map<String, Object?> payload,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    return _captureDomainWrite(
      () => writer.postE2h(
        economicType: economicType,
        payload: payload,
        actorId: actorId,
        effectiveAt: effectiveAt,
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postTx16({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required ZarSettlementEconomicType economicType,
    required Map<String, Object?> payload,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    final gate = _gateWrite(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    final personId = '${payload['personId'] ?? ''}'.trim();
    if (personId.isNotEmpty) {
      final balGate = _denyIfPersonBalanceIncomplete(personId: personId);
      if (balGate != null) {
        return ZarFinancialCommandResult.denied(
          denialCode: balGate.denialCode!,
          denialFa: balGate.denialFa!,
        );
      }
    }
    return _captureDomainWrite(
      () => writer.postTx16(
        economicType: economicType,
        payload: payload,
        actorId: actorId,
        effectiveAt: effectiveAt,
        idempotencyKey: idempotencyKey,
      ),
    );
  }
}
