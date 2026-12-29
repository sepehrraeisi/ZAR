import '../zar_amount_parser.dart';
import 'zar_accounting.dart';
import 'zar_asset_identity.dart';
import 'zar_canonical_live_writer.dart';

/// Result shown to the user after a Simple Mode composite post.
class ZarQuickAddPostingSummary {
  const ZarQuickAddPostingSummary({
    required this.persianLines,
    required this.receipts,
    required this.idempotencyRoot,
  });

  final List<String> persianLines;
  final List<ZarPostingReceipt> receipts;
  final String idempotencyRoot;
}

/// Maps a Quick Add draft into one or more canonical economic commands.
///
/// Called from the real application shell — not from test-only helpers.
class ZarQuickAddCanonicalBridge {
  ZarQuickAddCanonicalBridge(this.writer);

  final ZarCanonicalLiveWriter writer;

  /// Posts financial effects for a confirmed Quick Add draft.
  /// [opsDocumentId] is the presentation deal/settlement id (stable idempotency root).
  ///
  /// Delivery and settlement are independent: empty [deliveredQuantity] never
  /// implies full delivery from a full payment.
  ZarQuickAddPostingSummary postFromQuickAddDraft({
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

    /// Authoritative B2 snapshot for manufactured unique-piece Quick Add.
    String? pricingSnapshotId,

    /// Authoritative C3 lot for melted gold delivery.
    String? meltedLotId,

    /// Accepted melted quotation bind; required on the C5 submission path.
    Map<String, Object?>? meltedQuotationBind,

    /// Runs inside the same SQLite transaction as accounting+outbox.
    void Function()? opsWriter,

    /// Runs after BEGIN and before accounting posts (lot create).
    void Function()? beforePost,
    String? debugFailAt,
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
  }) {
    final settled = settledToman ?? BigInt.zero;
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    if (!ZarAccountingFeatureFlags.foundationEnabled) {
      throw const FormatException('Accounting Core غیرفعال است.');
    }
    if (ZarAccountingFeatureFlags.legacyFinancialWritersActive) {
      throw const FormatException('legacy financial writers باید خاموش باشند.');
    }

    final root = ZarQuickAddCompoundPlanner.rootFor(opsDocumentId);
    final cashbox = cashboxId ?? 'main';

    final isBuy = operation == 'خرید';
    final isSell = operation == 'فروش';
    final isReceive = operation == 'دریافت';
    final isDeliver = operation == 'تحویل';

    if (isReceive && (assetLabel == 'وجه نقد' || currencyCode == 'TOMAN')) {
      final amt = totalToman ?? BigInt.parse(amount.replaceAll(',', ''));
      final openAr = writer.repo.memoryStore.obligations.values.where(
        (o) =>
            o.personId == personId &&
            o.isOpen &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable &&
            o.assetIdentity.key == 'currency:TOMAN',
      );
      final economic = openAr.isEmpty
          ? ZarSettlementEconomicType.customerAdvance
          : ZarSettlementEconomicType.collection;
      if (openAr.length > 1) {
        throw const FormatException(
          'چند طلب باز وجود دارد؛ معامله هدف را مشخص کنید.',
        );
      }
      final receipts = writer.runAtomic(
        (postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: writer.repo.workspaceId,
              idempotencyKey: '$root:${economic.name}',
              actorId: actorId,
              economicType: economic,
              effectiveAt: effectiveAt,
              payload: {
                'personId': personId,
                'cashboxId': cashbox,
                'amountToman': amt.toString(),
                if (openAr.length == 1)
                  'obligationId': openAr.first.obligationId,
                if (economic == ZarSettlementEconomicType.customerAdvance &&
                    openAr.isEmpty)
                  'tradeId': opsDocumentId,
              },
            ),
          );
        },
        opsWriter: opsWriter,
        debugFailAt: debugFailAt,
      );
      return ZarQuickAddPostingSummary(
        persianLines: _summaryFromReceipts(receipts, isBuy: false),
        receipts: receipts,
        idempotencyRoot: root,
      );
    }

    if (isDeliver && (assetLabel == 'وجه نقد' || currencyCode == 'TOMAN')) {
      final amt = totalToman ?? BigInt.parse(amount.replaceAll(',', ''));
      final openAp = writer.repo.memoryStore.obligations.values.where(
        (o) =>
            o.personId == personId &&
            o.isOpen &&
            o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
            o.assetIdentity.key == 'currency:TOMAN',
      );
      final economic = openAp.isEmpty
          ? ZarSettlementEconomicType.supplierPrepayment
          : ZarSettlementEconomicType.payablePayment;
      if (openAp.length > 1) {
        throw const FormatException(
          'چند بدهی باز وجود دارد؛ معامله هدف را مشخص کنید.',
        );
      }
      final receipts = writer.runAtomic(
        (postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: writer.repo.workspaceId,
              idempotencyKey: '$root:${economic.name}',
              actorId: actorId,
              economicType: economic,
              effectiveAt: effectiveAt,
              payload: {
                'personId': personId,
                'cashboxId': cashbox,
                'amountToman': amt.toString(),
                if (openAp.length == 1)
                  'obligationId': openAp.first.obligationId,
                if (economic == ZarSettlementEconomicType.supplierPrepayment)
                  'tradeId': opsDocumentId,
              },
            ),
          );
        },
        opsWriter: opsWriter,
        debugFailAt: debugFailAt,
      );
      return ZarQuickAddPostingSummary(
        persianLines: _summaryFromReceipts(receipts, isBuy: true),
        receipts: receipts,
        idempotencyRoot: root,
      );
    }

    // Non-TOMAN receive/deliver → fulfill open asset obligation (gold/USD).
    if (isReceive || isDeliver) {
      if (assetLabel == 'جواهر' &&
        !ZarAccountingFeatureFlags.jewelryFinancialPostingEnabled) {
        throw FormatException(
          'مسیر $assetLabel در Accounting Core فعلاً غیرفعال است.',
        );
      }
      if (isReceive &&
          ZarAccountingFeatureFlags.fxArConversionSettlementEnabled &&
          (assetLabel == 'ارز' ||
              ((currencyCode ?? '').trim().isNotEmpty &&
                  currencyCode!.trim().toUpperCase() != 'TOMAN'))) {
        final openAr = writer.repo.memoryStore.obligations.values
            .where(
              (o) =>
                  o.personId == personId &&
                  o.isOpen &&
                  o.economicKind ==
                      ZarObligationEconomicKind.recognizedReceivable &&
                  o.assetIdentity.key == 'currency:TOMAN',
            )
            .toList();
        final code = (currencyCode ?? '').trim().toUpperCase();
        final nativeOpen = code.isNotEmpty &&
            writer.repo.memoryStore.obligations.values.any(
              (o) =>
                  o.personId == personId &&
                  o.isOpen &&
                  o.direction == ZarObligationDirection.receive &&
                  o.assetIdentity.key == 'currency:$code' &&
                  (o.economicKind ==
                          ZarObligationEconomicKind.executoryTrade ||
                      o.economicKind == ZarObligationEconomicKind.custody ||
                      o.economicKind ==
                          ZarObligationEconomicKind.recognizedReceivable),
            );
        final conversionIntent =
            tx16ConfirmReceipt == true ||
            (tx16ObligationId ?? '').trim().isNotEmpty ||
            (tx16AgreedRateToman ?? '').trim().isNotEmpty ||
            (tx16AgreedRateAt ?? '').trim().isNotEmpty ||
            (tx16AgreementEventId ?? '').trim().isNotEmpty ||
            (tx16TomanCashAmount ?? '').trim().isNotEmpty ||
            (tx16EquivalentToman ?? '').trim().isNotEmpty;
        if (conversionIntent && nativeOpen && tx16ConfirmReceipt != true) {
          throw const FormatException(
            'نیت تبدیل و تسویه ارزی بومی همزمان مبهم است.',
          );
        }
        if (conversionIntent) {
          if (openAr.isEmpty) {
            throw const FormatException(
              'طلب تومانی شناسایی‌شده برای تبدیل موجود نیست.',
            );
          }
          if ((tx16ObligationId ?? '').trim().isEmpty) {
            throw const FormatException(
              'طلب تومانی هدف باید صریحاً انتخاب شود.',
            );
          }
          if (tx16ConfirmReceipt != true) {
            throw const FormatException(
              'توافق به‌تنهایی دریافت مالی نیست؛ تأیید دریافت الزامی است.',
            );
          }
          if (code.isEmpty || code == 'TOMAN') {
            throw const FormatException('هویت ارز برای دریافت تبدیل الزامی است.');
          }
          if ((tx16AgreedRateToman ?? '').trim().isEmpty ||
              (tx16AgreedRateAt ?? '').trim().isEmpty) {
            throw const FormatException(
              'نرخ توافقی و زمان توافق برای دریافت تبدیل الزامی است.',
            );
          }
          ZarTx16Conversion.requireCanonicalFxQuantity(
            assetIdentityKey: 'currency:$code',
            quantity: ZarAmountParser.normalizeExactDecimal(
              deliveredQuantity.trim().isNotEmpty
                  ? deliveredQuantity.trim()
                  : amount,
            ),
          );
          if ((tx16TomanCashAmount ?? '').trim().isNotEmpty) {
            ZarTx16Conversion.optionalTomanCash(tx16TomanCashAmount);
          }
          final obligationId = tx16ObligationId!.trim();
          final qty = ZarAmountParser.normalizeExactDecimal(
            deliveredQuantity.trim().isNotEmpty
                ? deliveredQuantity.trim()
                : amount,
          );
          final receipts = writer.runAtomic(
            (postOne) {
              postOne(
                ZarPostAccountingCommand(
                  workspaceId: writer.repo.workspaceId,
                  idempotencyKey: '$root:fxArConversionReceipt',
                  actorId: actorId,
                  economicType: ZarSettlementEconomicType.fxArConversionReceipt,
                  effectiveAt: effectiveAt,
                  payload: {
                    'personId': personId,
                    'cashboxId': cashbox,
                    'obligationId': obligationId,
                    'assetIdentityKey': 'currency:$code',
                    'quantity': qty,
                    'agreedRateToman': tx16AgreedRateToman,
                    'agreedRateAt': tx16AgreedRateAt,
                    if (tx16EquivalentToman != null)
                      'equivalentToman': tx16EquivalentToman,
                    if (tx16TomanCashAmount != null)
                      'tomanCashAmount': tx16TomanCashAmount,
                    if (tx16AgreementEventId != null)
                      'agreementEventId': tx16AgreementEventId,
                    'confirmed': true,
                  },
                ),
              );
            },
            opsWriter: opsWriter,
            debugFailAt: debugFailAt,
          );
          return ZarQuickAddPostingSummary(
            persianLines: _summaryFromReceipts(receipts, isBuy: false),
            receipts: receipts,
            idempotencyRoot: root,
          );
        }
      }
      final asset = _assetFromDraft(
        assetLabel: assetLabel,
        currencyCode: currencyCode,
        goldFineness: goldFineness,
      );
      final wantDir = isReceive
          ? ZarObligationDirection.receive
          : ZarObligationDirection.deliver;
      final deliveryKey = '$root:delivery';
      final replayEventId =
          writer.repo.memoryStore.idempotencyToEventId[deliveryKey];
      ZarTradeObligation? replayObligation;
      if (replayEventId != null) {
        for (final fulfilment
            in writer.repo.memoryStore.obligationFulfilments) {
          if (fulfilment.eventId != replayEventId) continue;
          replayObligation =
              writer.repo.memoryStore.obligations[fulfilment.obligationId];
          break;
        }
        if (replayObligation == null) {
          throw const FormatException('تعهد تسویه‌شده برای بازپخش یافت نشد.');
        }
        if (replayObligation.personId != personId ||
            replayObligation.direction != wantDir ||
            replayObligation.assetIdentity.key != asset.key) {
          throw const FormatException(
            'هویت سکه با تعهد تسویه‌شده هم‌خوان نیست.',
          );
        }
      }
      final candidates = replayObligation != null
          ? <ZarTradeObligation>[replayObligation]
          : writer.repo.memoryStore.obligations.values
                .where(
                  (o) =>
                      o.personId == personId &&
                      o.isOpen &&
                      o.direction == wantDir &&
                      o.assetIdentity.key == asset.key &&
                      (o.economicKind ==
                              ZarObligationEconomicKind.executoryTrade ||
                          o.economicKind == ZarObligationEconomicKind.custody),
                )
                .toList(growable: false);
      if (candidates.isEmpty) {
        final openAp = writer.repo.memoryStore.obligations.values.any(
          (o) =>
              o.personId == personId &&
              o.isOpen &&
              o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
              o.assetIdentity.key == 'currency:TOMAN',
        );
        final openAr = writer.repo.memoryStore.obligations.values.any(
          (o) =>
              o.personId == personId &&
              o.isOpen &&
              o.economicKind ==
                  ZarObligationEconomicKind.recognizedReceivable &&
              o.assetIdentity.key == 'currency:TOMAN',
        );
        if (isDeliver && openAp) {
          throw const FormatException(
            'برای پرداخت بدهی تومانی، دارایی را «وجه نقد» انتخاب کنید (نه طلا/ارز).',
          );
        }
        if (isReceive && openAr) {
          throw const FormatException(
            'برای دریافت طلب تومانی، دارایی را «وجه نقد» انتخاب کنید (نه طلا/ارز).',
          );
        }
        throw FormatException(
          isReceive
              ? 'تعهد دریافت باز برای این دارایی یافت نشد.'
              : 'تعهد تحویل باز برای این دارایی یافت نشد.',
        );
      }
      if (candidates.length > 1) {
        throw const FormatException(
          'چند معامله باز برای این دارایی وجود دارد؛ معامله هدف را مشخص کنید.',
        );
      }
      final qty = ZarAmountParser.normalizeExactDecimal(
        deliveredQuantity.trim().isNotEmpty ? deliveredQuantity.trim() : amount,
      );
      final receipts = writer.runAtomic(
        (postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: writer.repo.workspaceId,
              idempotencyKey: '$root:delivery',
              actorId: actorId,
              economicType: ZarSettlementEconomicType.delivery,
              effectiveAt: effectiveAt,
              payload: {
                'obligationId': candidates.single.obligationId,
                'quantity': qty,
                'cashboxId': cashbox,
                'transferControl': jewelryCustody ? false : true,
                if (settled > BigInt.zero)
                  'settleAmountToman': settled.toString(),
                'settleCashboxId': cashbox,
                if ((jewelryMetalNetGrams ?? '').trim().isNotEmpty)
                  'metalNetGrams': jewelryMetalNetGrams!.trim(),
                if ((jewelryStoneCarats ?? '').trim().isNotEmpty)
                  'stoneCarats': jewelryStoneCarats!.trim(),
                if ((jewelryMetalFineness ?? '').trim().isNotEmpty)
                  'metalFineness': jewelryMetalFineness!.trim(),
                if ((jewelrySerial ?? '').trim().isNotEmpty)
                  'serial': jewelrySerial!.trim(),
                if ((jewelryCertificate ?? '').trim().isNotEmpty)
                  'certificate': jewelryCertificate!.trim(),
                if ((jewelrySku ?? '').trim().isNotEmpty)
                  'sku': jewelrySku!.trim(),
              },
            ),
          );
        },
        opsWriter: opsWriter,
        debugFailAt: debugFailAt,
      );
      return ZarQuickAddPostingSummary(
        persianLines: _summaryFromReceipts(receipts, isBuy: isReceive),
        receipts: receipts,
        idempotencyRoot: root,
      );
    }

    if (!isBuy && !isSell) {
      throw FormatException(
        'عملیات Quick Add پشتیبانی‌نشده برای Core: $operation',
      );
    }
    if (totalToman == null || totalToman <= BigInt.zero) {
      throw const FormatException('مبلغ معامله برای ثبت مالی الزامی است.');
    }

    final asset = _assetFromDraft(
      assetLabel: assetLabel,
      currencyCode: currencyCode,
      goldFineness: goldFineness,
    );
    final plan = ZarQuickAddCompoundPlanner.planBuySell(
      opsDocumentId: opsDocumentId,
      operation: operation,
      asset: asset,
      personId: personId,
      amount: amount,
      goldFineness: goldFineness,
      totalToman: totalToman,
      cashboxId: cashbox,
      deliveredQuantity: deliveredQuantity,
      settledToman: settled,
      pricingSnapshotId: pricingSnapshotId,
      meltedLotId: meltedLotId,
      meltedQuotationBind: meltedQuotationBind,
      jewelryAttributes: {
        if ((jewelryMetalNetGrams ?? '').trim().isNotEmpty)
          'metalNetGrams': jewelryMetalNetGrams!.trim(),
        if ((jewelryStoneCarats ?? '').trim().isNotEmpty)
          'stoneCarats': jewelryStoneCarats!.trim(),
        if ((jewelryMetalFineness ?? '').trim().isNotEmpty)
          'metalFineness': jewelryMetalFineness!.trim(),
        if ((jewelrySerial ?? '').trim().isNotEmpty)
          'serial': jewelrySerial!.trim(),
        if ((jewelryCertificate ?? '').trim().isNotEmpty)
          'certificate': jewelryCertificate!.trim(),
        if ((jewelrySku ?? '').trim().isNotEmpty) 'sku': jewelrySku!.trim(),
      },
    );

    final receipts = writer.runAtomic(
      (postOne) {
        final trade = postOne(
          plan.tradeStep().toCommand(
            workspaceId: writer.repo.workspaceId,
            actorId: actorId,
            effectiveAt: effectiveAt,
          ),
        );

        if (plan.hasDelivery) {
          final assetObl = trade.obligationsCreated.firstWhere(
            (o) => o.assetIdentity.key == plan.asset.key,
          );
          postOne(
            plan
                .deliveryStep(obligationId: assetObl.obligationId)
                .toCommand(
                  workspaceId: writer.repo.workspaceId,
                  actorId: actorId,
                  effectiveAt: effectiveAt,
                ),
          );
        } else if (plan.hasMoneyChild) {
          postOne(
            plan.moneyStep().toCommand(
              workspaceId: writer.repo.workspaceId,
              actorId: actorId,
              effectiveAt: effectiveAt,
            ),
          );
        }
      },
      opsWriter: opsWriter,
      beforePost: beforePost,
      debugFailAt: debugFailAt,
    );

    return ZarQuickAddPostingSummary(
      persianLines: _summaryFromReceipts(receipts, isBuy: isBuy),
      receipts: receipts,
      idempotencyRoot: plan.root,
    );
  }

  /// Summary is derived from committed receipt effects — never advertise an
  /// unposted payment or delivery.
  List<String> _summaryFromReceipts(
    List<ZarPostingReceipt> receipts, {
    required bool isBuy,
  }) {
    final lines = <String>[];
    for (final r in receipts) {
      switch (r.event.economicType) {
        case ZarSettlementEconomicType.tradeAgreement:
          lines.add(
            isBuy
                ? 'توافق خرید ثبت شد (بدون درآمد).'
                : 'توافق فروش ثبت شد (بدون درآمد تا تحویل).',
          );
        case ZarSettlementEconomicType.delivery:
          lines.add(
            isBuy
                ? 'تحویل خرید — موجودی و بدهی از اثرات ثبت‌شده.'
                : 'تحویل فروش — درآمد و بهای تمام‌شده از اثرات ثبت‌شده.',
          );
          final cashMoves = r.movements.where(
            (m) => m.assetIdentity.key == 'currency:TOMAN',
          );
          for (final m in cashMoves) {
            final q = m.quantityDelta;
            if (q.startsWith('-')) {
              lines.add('پرداخت همزمان ثبت‌شده: ${q.substring(1)} تومان');
            } else if (BigInt.parse(q) > BigInt.zero) {
              lines.add('دریافت همزمان ثبت‌شده: $q تومان');
            }
          }
        case ZarSettlementEconomicType.supplierPrepayment:
          final cashOut = r.movements
              .where((m) => m.assetIdentity.key == 'currency:TOMAN')
              .toList(growable: false);
          final amt = cashOut.isEmpty
              ? null
              : cashOut.first.quantityDelta.replaceFirst('-', '');
          lines.add(
            amt == null
                ? 'پیش‌پرداخت ثبت شد.'
                : 'پیش‌پرداخت $amt تومان (قبل از تحویل).',
          );
        case ZarSettlementEconomicType.customerAdvance:
          final cashIn = r.movements
              .where((m) => m.assetIdentity.key == 'currency:TOMAN')
              .toList(growable: false);
          final amt = cashIn.isEmpty ? null : cashIn.first.quantityDelta;
          lines.add(
            amt == null
                ? 'پیش‌دریافت ثبت شد.'
                : 'پیش‌دریافت $amt تومان (قبل از تحویل).',
          );
        case ZarSettlementEconomicType.collection:
          lines.add('وصول طلب ثبت شد.');
        case ZarSettlementEconomicType.payablePayment:
          lines.add('پرداخت بدهی ثبت شد.');
        case ZarSettlementEconomicType.fxArConversionReceipt:
          lines.add('دریافت ارز بابت طلب تومانی ثبت شد.');
        case ZarSettlementEconomicType.fxArConversionAgreement:
          lines.add('توافق تبدیل ثبت شد؛ دریافت مالی نیست.');
        case ZarSettlementEconomicType.fxArConversionReceiptReversal:
          lines.add('برگشت دریافت تبدیل ثبت شد.');
        default:
          lines.add('رویداد مالی ${r.event.economicType.name} ثبت شد.');
      }
    }
    if (lines.isEmpty) {
      lines.add('بدون تحویل و بدون تسویه — فقط تعهد اجرایی.');
    }
    lines.add('وضعیت تحویل و تسویه از دفتر مالی قابل پیگیری است.');
    return lines;
  }

  ZarAssetIdentity _assetFromDraft({
    required String assetLabel,
    required String? currencyCode,
    required String? goldFineness,
  }) => assetFromDraft(
    assetLabel: assetLabel,
    currencyCode: currencyCode,
    goldFineness: goldFineness,
  );

  /// Canonical Quick Add draft → [ZarAssetIdentity] (single shared parser).
  static ZarAssetIdentity assetFromDraft({
    required String assetLabel,
    required String? currencyCode,
    required String? goldFineness,
  }) {
    if (assetLabel == 'ارز' || assetLabel == 'وجه نقد') {
      final code = currencyCode?.trim();
      if (code == null || code.isEmpty) {
        throw const FormatException(
          'کد ارز الزامی است؛ پیش‌فرض USD اعمال نمی‌شود.',
        );
      }
      return ZarAssetIdentity.currency(code);
    }
    if (assetLabel == 'نقره') {
      ZarSilverIdentityGate.requireExplicitFinenessInput(goldFineness);
      return ZarAssetIdentity.silver(fineness: goldFineness);
    }
    if (assetLabel == 'جواهر' || assetLabel.startsWith('jewelry:piece:')) {
      if (assetLabel.startsWith('jewelry:')) {
        return ZarAssetIdentity.parse(assetLabel);
      }
      final pieceId = goldFineness?.trim();
      if (pieceId == null || pieceId.isEmpty) {
        throw const FormatException('شناسه قطعه جواهر الزامی است.');
      }
      return ZarAssetIdentity.jewelryPiece(pieceId);
    }
    // Manufactured intent must never fall through to melted `gold:<fineness>`.
    if (assetLabel == 'طلای ساخته‌شده' ||
        assetLabel.startsWith('mgold:piece:') ||
        assetLabel.startsWith('mgold:sku:')) {
      if (assetLabel.startsWith('mgold:')) {
        return ZarAssetIdentity.parse(assetLabel);
      }
      final pieceId = goldFineness?.trim();
      if (pieceId == null || pieceId.isEmpty) {
        throw const FormatException('شناسه قطعه طلای ساخته‌شده الزامی است.');
      }
      if (pieceId.startsWith('gold:')) {
        throw const FormatException(
          'نیت طلای ساخته‌شده با هویت آب‌شده هم‌خوان نیست.',
        );
      }
      return ZarAssetIdentity.manufacturedPiece(pieceId);
    }
    if (assetLabel == 'سکه') {
      final catalogId = (goldFineness ?? '').trim();
      if (catalogId.isEmpty) {
        throw const FormatException(
          'شناسه کاتالوگ سکه الزامی است؛ هویت ساختگی ایجاد نمی‌شود.',
        );
      }
      if (catalogId.startsWith('gold:') ||
          catalogId.startsWith('silver:') ||
          catalogId.startsWith('currency:') ||
          catalogId.contains('|')) {
        throw const FormatException(
          'نیت سکه نمی‌تواند به طلا، نقره یا ارز نگاشت شود.',
        );
      }
      return ZarAssetIdentity.coin(catalogId);
    }
    if (assetLabel == 'طلا' || assetLabel == 'طلای آب‌شده') {
      final fineness = goldFineness?.trim();
      if (fineness == null || fineness.isEmpty) {
        throw const FormatException(
          'عیار طلا الزامی است؛ هویت ساختگی ایجاد نمی‌شود.',
        );
      }
      if (fineness.startsWith('mgold:') || fineness.startsWith('gold:')) {
        throw const FormatException(
          'نیت طلای ساخته‌شده نمی‌تواند به مسیر آب‌شده سقوط کند.',
        );
      }
      return ZarAssetIdentity.gold(fineness: fineness);
    }
    throw FormatException(
      'دارایی پشتیبانی‌نشده یا ناشناخته برای ثبت مالی: $assetLabel',
    );
  }
}
