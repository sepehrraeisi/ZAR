import '../../data/local/zar_persistent_accounting_repository.dart';
import '../zar_id_generator.dart';
import 'zar_accounting.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_asset_identity.dart';

/// Single canonical financial writer for live application integration.
///
/// UI / Quick Add must call this for money effects when foundation is enabled.
/// Operational deal/settlement *documents* may still be saved for presentation,
/// but must not drive cash/AR/AP projectors while legacy financial writers
/// are disabled.
class ZarCanonicalLiveWriter {
  ZarCanonicalLiveWriter(this.repo);

  final ZarPersistentAccountingRepository repo;

  /// Compound posting boundary for Quick Add (trade + delivery/prepay).
  /// Optional [opsWriter] persists the presentation document in the same
  /// SQLite transaction as accounting + outbox.
  List<ZarPostingReceipt> runAtomic(
    void Function(
      ZarPostingReceipt Function(ZarPostAccountingCommand command) postOne,
    )
    body, {
    void Function()? opsWriter,
    void Function()? beforePost,
    String? debugFailAt,
  }) => repo.runAtomic(
    body,
    opsWriter: opsWriter,
    beforePost: beforePost,
    debugFailAt: debugFailAt,
  );

  ZarPostingReceipt postOpeningReceivable({
    required String personId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    return repo.postCustomerOpeningReceivable(
      personId: personId,
      amountToman: amountToman,
      idempotencyKey: idempotencyKey ?? zarNewId('oar'),
      actorId: actorId,
      effectiveAt: effectiveAt,
    );
  }

  ZarPostingReceipt postCollection({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('col'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
          if (obligationId != null) 'obligationId': obligationId,
        },
      ),
    );
  }

  ZarPostingReceipt postDeposit({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('dep'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.deposit,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
        },
      ),
    );
  }

  ZarPostingReceipt postDepositRefund({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('drf'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.depositRefund,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
          if (obligationId != null) 'obligationId': obligationId,
        },
      ),
    );
  }

  ZarPostingReceipt postOpeningPayable({
    required String personId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    return repo.postCustomerOpeningPayable(
      personId: personId,
      amountToman: amountToman,
      idempotencyKey: idempotencyKey ?? zarNewId('oap'),
      actorId: actorId,
      effectiveAt: effectiveAt,
    );
  }

  ZarPostingReceipt postPayablePayment({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('pay'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.payablePayment,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
          if (obligationId != null) 'obligationId': obligationId,
        },
      ),
    );
  }

  ZarPostingReceipt postSupplierPrepayment({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? tradeId,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('spp'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.supplierPrepayment,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
          if (tradeId != null) 'tradeId': tradeId,
        },
      ),
    );
  }

  ZarPostingReceipt postCustomerAdvance({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? tradeId,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('cad'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.customerAdvance,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
          if (tradeId != null) 'tradeId': tradeId,
        },
      ),
    );
  }

  ZarPostingReceipt postExpense({
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('exp'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.expense,
        effectiveAt: effectiveAt,
        payload: {
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
        },
      ),
    );
  }

  /// Owner cash contribution → capital credit (never revenue).
  ZarPostingReceipt postContribution({
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('cont'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.contribution,
        effectiveAt: effectiveAt,
        payload: {
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
        },
      ),
    );
  }

  /// Owner cash withdrawal → drawings debit (never operating expense).
  ZarPostingReceipt postWithdrawal({
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('draw'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.withdrawal,
        effectiveAt: effectiveAt,
        payload: {
          'cashboxId': cashboxId,
          'amountToman': amountToman.toString(),
        },
      ),
    );
  }

  ZarPostingReceipt postTransfer({
    required String fromCashboxId,
    required String toCashboxId,
    required String actorId,
    required DateTime effectiveAt,
    BigInt? amountToman,
    ZarAssetIdentity? asset,
    String? quantity,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('xfer'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.transfer,
        effectiveAt: effectiveAt,
        payload: {
          'fromCashboxId': fromCashboxId,
          'toCashboxId': toCashboxId,
          if (amountToman != null) 'amountToman': amountToman.toString(),
          if (asset != null) 'assetIdentityKey': asset.key,
          if (quantity != null) 'quantity': quantity,
        },
      ),
    );
  }

  ZarPostingReceipt postOpeningInventory({
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt carryingCostToman,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String? unit,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('oinv'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.openingInventory,
        effectiveAt: effectiveAt,
        payload: {
          'assetIdentityKey': asset.key,
          'quantity': quantity,
          'carryingCostToman': carryingCostToman.toString(),
          'cashboxId': cashboxId,
          if (unit != null) 'unit': unit,
        },
      ),
    );
  }

  /// Multi-asset trade agreement (buy/sell). Gold-only fields are optional.
  ///
  /// Manufactured buy (E2-B3) requires [pricingSnapshotId], [catalogPiece], and
  /// [pricingSnapshot] binding maps — commercial preview is not acquisition cost.
  ZarPostingReceipt postTradeAgreement({
    required String personId,
    required String side,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? unit,
    String? tradeId,
    String? dealId,
    String? idempotencyKey,

    /// Legacy gold helpers — only valid for gold assets.
    String? goldGrams,
    String? fineness,
    String? pricingSnapshotId,
    Map<String, Object?>? catalogPiece,
    Map<String, Object?>? pricingSnapshot,
    Map<String, Object?>? meltedQuotationBind,
  }) {
    final qty = quantity.isNotEmpty ? quantity : (goldGrams ?? '');
    if (qty.isEmpty) {
      throw const FormatException('مقدار معامله الزامی است.');
    }
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('trd'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.tradeAgreement,
        effectiveAt: effectiveAt,
        payload: {
          if (meltedQuotationBind != null) ...{
            if (meltedQuotationBind['meltedQuoteId'] != null)
              'meltedQuoteId': meltedQuotationBind['meltedQuoteId'],
            if (meltedQuotationBind['meltedQuoteFingerprint'] != null)
              'meltedQuoteFingerprint':
                  meltedQuotationBind['meltedQuoteFingerprint'],
            if (meltedQuotationBind['agreedConsiderationToman'] != null)
              'agreedConsiderationToman':
                  meltedQuotationBind['agreedConsiderationToman'],
            if (meltedQuotationBind['meltedQuotation'] != null)
              'meltedQuotation': meltedQuotationBind['meltedQuotation'],
          },
          'personId': personId,
          'side': side,
          'assetIdentityKey': asset.key,
          'quantity': qty,
          'amountToman': amountToman.toString(),
          if (unit != null) 'unit': unit,
          if (tradeId != null) 'tradeId': tradeId,
          if (dealId != null) 'dealId': dealId,
          if (fineness != null && asset.key.startsWith('gold:'))
            'fineness': fineness,
          // Keep goldGrams for older PB parity payloads when gold.
          if (asset.key.startsWith('gold:')) 'goldGrams': qty,
          if (pricingSnapshotId != null) 'pricingSnapshotId': pricingSnapshotId,
          if (catalogPiece != null) 'catalogPiece': catalogPiece,
          if (pricingSnapshot != null) 'pricingSnapshot': pricingSnapshot,
          if (asset.isJewelryPiece) 'unit': unit ?? 'piece',
          if (asset.isJewelryPiece && catalogPiece != null) ...{
            if (catalogPiece['metalNetGrams'] != null)
              'metalNetGrams': catalogPiece['metalNetGrams'],
            if (catalogPiece['stoneCarats'] != null)
              'stoneCarats': catalogPiece['stoneCarats'],
            if (catalogPiece['metalFineness'] != null)
              'metalFineness': catalogPiece['metalFineness'],
            if (catalogPiece['cashboxId'] != null)
              'cashboxId': catalogPiece['cashboxId'],
            if (catalogPiece['serial'] != null) 'serial': catalogPiece['serial'],
            if (catalogPiece['certificate'] != null)
              'certificate': catalogPiece['certificate'],
            if (catalogPiece['sku'] != null) 'sku': catalogPiece['sku'],
          },
        },
      ),
    );
  }

  ZarPostingReceipt postDelivery({
    required String obligationId,
    required String quantity,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    bool transferControl = true,
    BigInt? settleAmountToman,
    String? settleCashboxId,
    String? unit,
    String? idempotencyKey,
    String? meltedLotId,
    Map<String, Object?>? jewelryAttributes,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('dlv'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: effectiveAt,
        payload: {
          'obligationId': obligationId,
          'quantity': quantity,
          'cashboxId': cashboxId,
          'transferControl': transferControl,
          if (unit != null) 'unit': unit,
          if (settleAmountToman != null)
            'settleAmountToman': settleAmountToman.toString(),
          if (settleCashboxId != null) 'settleCashboxId': settleCashboxId,
          if (meltedLotId != null && meltedLotId.trim().isNotEmpty)
            'meltedLotId': meltedLotId.trim(),
          if (jewelryAttributes != null) ...jewelryAttributes,
        },
      ),
    );
  }

  ZarPostingReceipt postSaleReturn({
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
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('sret'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.saleReturn,
        effectiveAt: effectiveAt,
        payload: {
          'originalEventId': originalEventId,
          'personId': personId,
          'quantity': quantity,
          'cashboxId': cashboxId,
          'reason': reason,
          if (assetIdentityKey != null) 'assetIdentityKey': assetIdentityKey,
          if (meltedLotId != null && meltedLotId.trim().isNotEmpty)
            'meltedLotId': meltedLotId.trim(),
        },
      ),
    );
  }

  ZarPostingReceipt postPurchaseReturn({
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
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('pret'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.purchaseReturn,
        effectiveAt: effectiveAt,
        payload: {
          'originalEventId': originalEventId,
          'personId': personId,
          'quantity': quantity,
          'cashboxId': cashboxId,
          'reason': reason,
          if (assetIdentityKey != null) 'assetIdentityKey': assetIdentityKey,
          if (meltedLotId != null && meltedLotId.trim().isNotEmpty)
            'meltedLotId': meltedLotId.trim(),
        },
      ),
    );
  }

  ZarPostingReceipt postAgreementCancellation({
    required String tradeId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('cxa'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.agreementCancellation,
        effectiveAt: effectiveAt,
        payload: {
          'tradeId': tradeId,
          'reason': reason,
          'memo': 'cancelTrade=$tradeId;reason=$reason',
        },
      ),
    );
  }

  ZarPostingReceipt postControlledManualJournal({
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    required List<Map<String, Object?>> lines,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('man'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.manualJournal,
        effectiveAt: effectiveAt,
        payload: {
          'reason': reason,
          'lines': lines,
          'memo': 'manual;reason=$reason',
        },
      ),
    );
  }

  ZarPostingReceipt postNoLossFinenessTransformation({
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
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('c4t'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.physicalTransformation,
        effectiveAt: effectiveAt,
        payload: {
          'sourceLotId': sourceLotId,
          'destLotId': destLotId,
          'sourceAlloyGrams': sourceAlloyGrams,
          'destAlloyGrams': destAlloyGrams,
          'sourceFineness': sourceFineness,
          'destFineness': destFineness,
          'cashboxId': cashboxId,
          'reason': reason,
          'policyId': policyId,
          'policyVersion': policyVersion,
          ...extraPayload,
        },
      ),
    );
  }

  ZarPostingReceipt reverseNoLossFinenessTransformation({
    required String originalEventId,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    required String reason,
    String policyId = ZarC4NoLossPolicy.policyId,
    String policyVersion = ZarC4NoLossPolicy.policyVersion,
    String? idempotencyKey,
  }) {
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('c4r'),
        actorId: actorId,
        economicType: ZarSettlementEconomicType.physicalTransformationReversal,
        effectiveAt: effectiveAt,
        payload: {
          'originalEventId': originalEventId,
          'cashboxId': cashboxId,
          'reason': reason,
          'policyId': policyId,
          'policyVersion': policyVersion,
        },
      ),
    );
  }

  ZarPostingReceipt postTx16({
    required ZarSettlementEconomicType economicType,
    required Map<String, Object?> payload,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    ZarTx16Conversion.assertEnabled(actionFa: economicType.name);
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('tx16'),
        actorId: actorId,
        economicType: economicType,
        effectiveAt: effectiveAt,
        payload: payload,
      ),
    );
  }

  ZarPostingReceipt postE2h({
    required ZarSettlementEconomicType economicType,
    required Map<String, Object?> payload,
    required String actorId,
    required DateTime effectiveAt,
    String? idempotencyKey,
  }) {
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    ZarAccountingFeatureFlags.assertBankPosCheckFinancialPostingAllowed(
      actionFa: economicType.name,
    );
    return repo.post(
      ZarPostAccountingCommand(
        workspaceId: repo.workspaceId,
        idempotencyKey: idempotencyKey ?? zarNewId('e2h'),
        actorId: actorId,
        economicType: economicType,
        effectiveAt: effectiveAt,
        payload: payload,
      ),
    );
  }
}
