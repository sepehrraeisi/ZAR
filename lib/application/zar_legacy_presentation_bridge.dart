import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../app_core.dart';
import '../domain/zar_amount_formatter.dart';
import '../domain/zar_amount_parser.dart';
import '../domain/zar_domain_models.dart';
import '../domain/zar_reminder_plan.dart';

/// Temporary bridge while the polished Phase A.2 widgets are migrated from the
/// original prototype models to the production domain models.
///
/// New persistence/business logic should use `Zar*` domain types. This adapter
/// keeps the current UI functional without making Firestore understand legacy
/// display strings.
class ZarLegacyPresentationBridge {
  ZarLegacyPresentationBridge({
    required this.businessId,
    required this.userId,
    this.deviceRef,
  });

  final String businessId;
  final String userId;

  /// Current installation stamp (ADR Option B). Mutated after Keystore load.
  ZarDeviceRef? deviceRef;

  List<AppDocumentActivity> _activityToUi(
    List<ZarDocumentActivityEvent> events,
  ) => [
    for (final event in events)
      AppDocumentActivity(
        kind: event.kind.name,
        actorUserId: event.actorUserId,
        at: event.at,
        summary: event.summary,
        deviceLabel: event.deviceRef?.label,
      ),
  ];

  ZarDocumentActivityEvent _activityEvent({
    required ZarDocumentActivityKind kind,
    required String summary,
    required DateTime at,
  }) => ZarDocumentActivityEvent(
    kind: kind,
    actorUserId: userId,
    at: at,
    summary: summary,
    deviceRef: deviceRef,
  );

  AppPerson personToUi(ZarPerson person) => AppPerson(
    id: person.id,
    name: person.displayName,
    phone: person.phone,
    note: person.note,
    archived: person.archived,
  );

  ZarPerson personFromUi(
    AppPerson person, {
    ZarPerson? existing,
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    return ZarPerson(
      id: person.id,
      displayName: person.name,
      phone: person.phone,
      note: person.note,
      archived: person.archived,
      createdAt: existing?.createdAt ?? timestamp,
      updatedAt: timestamp,
      createdBy: existing?.createdBy ?? userId,
      updatedBy: userId,
      createdFromDevice: existing?.createdFromDevice ?? deviceRef,
      updatedFromDevice: deviceRef,
    );
  }

  AppRecord settlementToUi(ZarSettlement settlement) {
    final local = settlement.scheduledAt.toLocal();
    return AppRecord(
      id: settlement.id,
      type: RecordType.settlement,
      // Money/obligation settlements use پرداخت; deal physical goods stay
      // «تحویل» on cash-entry delivery paths, not here.
      operationLabel: settlement.direction == ZarSettlementDirection.receive
          ? 'دریافت'
          : 'پرداخت',
      personId: settlement.personId,
      amountDisplay: _amountDisplay(settlement.amount),
      assetLabel: _assetLabel(settlement.amount),
      currencyCode: _currencyCode(settlement.amount),
      date: Jalali.fromDateTime(local),
      time: settlement.hasTime
          ? TimeOfDay(hour: local.hour, minute: local.minute)
          : null,
      calendarAt:
          (settlement.status == ZarSettlementStatus.completed
                  ? settlement.completedAt
                  : settlement.scheduledAt)
              ?.toLocal(),
      status: _settlementStatusToUi(settlement.status),
      note: settlement.note,
      dealId: settlement.dealId,
      goldFineness: switch (settlement.amount) {
        ZarGoldAssetAmount(:final value) => value.purity,
        ZarSilverAssetAmount(:final value) => value.purity,
        _ => null,
      },
      coinLines: _coinLinesToUi(
        settlement.amount,
        settlement.coinValuation?.lines,
      ),
      cashboxId: settlement.cashboxId,
      deviceLabel: settlement.createdFromDevice?.label,
      updatedDeviceLabel: settlement.updatedFromDevice?.label,
      createdBy: settlement.createdBy,
      updatedBy: settlement.updatedBy,
      activityLog: _activityToUi(settlement.activityLog),
    );
  }

  ZarSettlement settlementFromUi(
    AppRecord record, {
    ZarSettlement? existing,
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    final scheduled = _uiDateTime(record).toUtc();
    final status = _settlementStatusFromUi(record.status);
    final wasCompleted = existing?.status == ZarSettlementStatus.completed;
    final completion = status == ZarSettlementStatus.completed
        ? (wasCompleted ? existing!.completedAt : timestamp)
        : null;
    final previousStatus = existing?.status;
    final activityKind = existing == null
        ? ZarDocumentActivityKind.create
        : status == ZarSettlementStatus.completed &&
              previousStatus != ZarSettlementStatus.completed
        ? ZarDocumentActivityKind.complete
        : status == ZarSettlementStatus.cancelled &&
              previousStatus != ZarSettlementStatus.cancelled
        ? ZarDocumentActivityKind.cancel
        : ZarDocumentActivityKind.update;
    final activitySummary = switch (activityKind) {
      ZarDocumentActivityKind.create => 'ثبت تعهد',
      ZarDocumentActivityKind.complete => 'انجام تعهد',
      ZarDocumentActivityKind.cancel => 'لغو تعهد',
      ZarDocumentActivityKind.update => 'ویرایش تعهد',
    };

    return ZarSettlement(
      id: record.id,
      businessId: existing?.businessId ?? businessId,
      dealId: existing?.dealId,
      personId: record.personId,
      direction: record.operationLabel == 'دریافت'
          ? ZarSettlementDirection.receive
          : ZarSettlementDirection.deliver,
      amount: _amountFromUi(record),
      scheduledAt: scheduled,
      hasTime: record.time != null,
      status: status,
      reminderPlan: existing?.reminderPlan ?? const ZarReminderPlan(),
      completedAt: completion,
      completedBy: status == ZarSettlementStatus.completed
          ? (existing?.completedBy ?? userId)
          : null,
      note: record.note,
      createdBy: existing?.createdBy ?? userId,
      updatedBy: userId,
      createdAt: existing?.createdAt ?? timestamp,
      updatedAt: timestamp,
      createdFromDevice: existing?.createdFromDevice ?? deviceRef,
      updatedFromDevice: deviceRef,
      cashboxId: record.cashboxId ?? existing?.cashboxId,
      reversesId: existing?.reversesId,
      activityLog: zarAppendDocumentActivity(
        previous: existing?.activityLog ?? const [],
        event: _activityEvent(
          kind: activityKind,
          summary: activitySummary,
          at: timestamp,
        ),
      ),
    );
  }

  AppRecord dealToUi(ZarDeal deal) {
    final local = deal.dealAt.toLocal();
    return AppRecord(
      id: deal.id,
      type: RecordType.deal,
      operationLabel: deal.type == ZarDealType.buy ? 'خرید' : 'فروش',
      personId: deal.personId,
      amountDisplay: _amountDisplay(deal.amount),
      assetLabel: _assetLabel(deal.amount),
      currencyCode: _currencyCode(deal.amount),
      date: Jalali.fromDateTime(local),
      time: TimeOfDay(hour: local.hour, minute: local.minute),
      calendarAt: deal.dealAt.toLocal(),
      status: _dealStatusToUi(deal.status),
      note: deal.note,
      goldFineness: switch (deal.pricing) {
        ZarGoldDealPricing(:final fineness) => fineness,
        ZarSilverDealPricing(:final fineness) => fineness,
        _ => deal.amount is ZarSilverAssetAmount
            ? (deal.amount as ZarSilverAssetAmount).value.purity
            : deal.amount is ZarGoldAssetAmount
            ? (deal.amount as ZarGoldAssetAmount).value.purity
            : null,
      },
      goldPriceReferenceFineness: switch (deal.pricing) {
        ZarGoldDealPricing(:final priceReferenceFineness) =>
          priceReferenceFineness,
        ZarSilverDealPricing(:final priceReferenceFineness) =>
          priceReferenceFineness,
        _ => null,
      },
      goldInputWeight: switch (deal.pricing) {
        ZarGoldDealPricing(:final inputWeight) => inputWeight,
        ZarSilverDealPricing(:final inputWeight) => inputWeight,
        _ => null,
      },
      goldInputUnit: switch (deal.pricing) {
        ZarGoldDealPricing(:final inputWeightUnit) => inputWeightUnit.name,
        ZarSilverDealPricing(:final inputWeightUnit) => inputWeightUnit.name,
        _ => null,
      },
      goldPriceUnit: switch (deal.pricing) {
        ZarGoldDealPricing(:final priceUnit) => priceUnit.name,
        ZarSilverDealPricing(:final priceUnit) => priceUnit.name,
        _ => null,
      },
      goldEquivalentWeight: switch (deal.pricing) {
        ZarGoldDealPricing(
          :final inputWeightUnit,
          :final normalizedWeightGrams,
          :final equivalentWeightMesghal,
        ) =>
          inputWeightUnit == ZarGoldUnit.mesghal
              ? normalizedWeightGrams
              : equivalentWeightMesghal,
        ZarSilverDealPricing(:final normalizedWeightGrams) =>
          normalizedWeightGrams,
        _ => null,
      },
      goldEquivalentPrice: switch (deal.pricing) {
        ZarGoldDealPricing(
          :final priceUnit,
          :final equivalentPricePerGramToman,
          :final equivalentPricePerMesghalToman,
        ) =>
          priceUnit == ZarGoldUnit.mesghal
              ? equivalentPricePerGramToman
              : equivalentPricePerMesghalToman,
        _ => null,
      },
      tomanRate: switch (deal.pricing) {
        ZarGoldDealPricing() =>
          (deal.pricing! as ZarGoldDealPricing).pricePerUnitToman.wholeTomans
              .toString(),
        ZarSilverDealPricing() =>
          (deal.pricing! as ZarSilverDealPricing).pricePerUnitToman.wholeTomans
              .toString(),
        ZarCurrencyDealPricing() =>
          (deal.pricing! as ZarCurrencyDealPricing).tomanPerUnit,
        ZarCoinDealPricing() => null,
        null => null,
      },
      totalToman: deal.pricing?.totalToman.wholeTomans,
      coinLines: _coinLinesToUi(
        deal.amount,
        deal.pricing is ZarCoinDealPricing
            ? (deal.pricing as ZarCoinDealPricing).lines
            : null,
      ),
      cashboxId: deal.cashboxId,
      deviceLabel: deal.createdFromDevice?.label,
      updatedDeviceLabel: deal.updatedFromDevice?.label,
      createdBy: deal.createdBy,
      updatedBy: deal.updatedBy,
      activityLog: _activityToUi(deal.activityLog),
    );
  }

  ZarDeal dealFromUi(AppRecord record, {ZarDeal? existing, DateTime? now}) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    final status = _dealStatusFromUi(record.status);
    final previousStatus = existing?.status;
    final activityKind = existing == null
        ? ZarDocumentActivityKind.create
        : status == ZarDealStatus.cancelled &&
              previousStatus != ZarDealStatus.cancelled
        ? ZarDocumentActivityKind.cancel
        : ZarDocumentActivityKind.update;
    final activitySummary = switch (activityKind) {
      ZarDocumentActivityKind.create => 'ثبت معامله',
      ZarDocumentActivityKind.cancel => 'لغو معامله',
      ZarDocumentActivityKind.update => 'ویرایش معامله',
      ZarDocumentActivityKind.complete => 'تکمیل معامله',
    };
    return ZarDeal(
      id: record.id,
      businessId: existing?.businessId ?? businessId,
      type: record.operationLabel == 'خرید'
          ? ZarDealType.buy
          : ZarDealType.sell,
      personId: record.personId,
      amount: _amountFromUi(record),
      pricing: _dealPricingFromUi(record),
      dealAt: _uiDateTime(record).toUtc(),
      status: status,
      note: record.note,
      createdBy: existing?.createdBy ?? userId,
      updatedBy: userId,
      createdAt: existing?.createdAt ?? timestamp,
      updatedAt: timestamp,
      createdFromDevice: existing?.createdFromDevice ?? deviceRef,
      updatedFromDevice: deviceRef,
      cashboxId: record.cashboxId ?? existing?.cashboxId,
      reversesId: existing?.reversesId,
      activityLog: zarAppendDocumentActivity(
        previous: existing?.activityLog ?? const [],
        event: _activityEvent(
          kind: activityKind,
          summary: activitySummary,
          at: timestamp,
        ),
      ),
    );
  }

  bool _isSilverUi(AppRecord record) =>
      record.assetLabel == 'گرم نقره' || record.assetLabel == 'نقره';

  ZarAssetAmount _amountFromUi(AppRecord record) {
    if (record.currencyCode != null ||
        record.assetLabel == 'ارز' ||
        record.assetLabel == 'وجه نقد') {
      final code = record.currencyCode ??
          (record.assetLabel == 'وجه نقد' ? 'TOMAN' : 'USD');
      return ZarCurrencyAssetAmount(
        ZarAmountParser.currency(
          _numericOnly(record.amountDisplay),
          code: code,
          minorUnitScale: code == 'TOMAN' ? 0 : 2,
        ),
      );
    }
    final inputWeight =
        record.goldInputWeight ??
        ZarAmountParser.gold(record.amountDisplay).decimal;
    final inputUnit = ZarGoldUnit.values.byName(
      record.goldInputUnit ?? ZarGoldUnit.gram.name,
    );
    final grams = zarGoldWeightInGrams(inputWeight, inputUnit);
    if (_isSilverUi(record)) {
      return ZarSilverAssetAmount(
        ZarSilverQuantity(
          decimal: grams,
          unit: ZarGoldUnit.gram,
          purity: record.goldFineness ?? zarDefaultSilverFineness,
        ),
      );
    }
    return ZarGoldAssetAmount(
      ZarGoldQuantity(
        decimal: grams,
        unit: ZarGoldUnit.gram,
        purity: record.goldFineness,
      ),
    );
  }

  ZarDealPricing? _dealPricingFromUi(AppRecord record) {
    if (record.tomanRate == null || record.totalToman == null) return null;
    if (record.assetLabel == 'ارز') {
      return ZarCurrencyDealPricing(
        tomanPerUnit: record.tomanRate!,
        totalToman: ZarTomanAmount(record.totalToman!),
      );
    }
    if (record.goldFineness == null) {
      throw FormatException(
        _isSilverUi(record)
            ? 'عیار نقره را وارد کنید.'
            : 'عیار طلا را وارد کنید.',
      );
    }
    final inputWeight =
        record.goldInputWeight ??
        ZarAmountParser.gold(record.amountDisplay).decimal;
    final inputWeightUnit = ZarGoldUnit.values.byName(
      record.goldInputUnit ?? ZarGoldUnit.gram.name,
    );
    final priceUnit = ZarGoldUnit.values.byName(
      record.goldPriceUnit ?? ZarGoldUnit.gram.name,
    );
    final pricePerUnitToman = ZarTomanAmount(int.parse(record.tomanRate!));
    final totalToman = ZarTomanAmount(record.totalToman!);
    if (_isSilverUi(record)) {
      return ZarSilverDealPricing(
        fineness: record.goldFineness!,
        priceReferenceFineness:
            record.goldPriceReferenceFineness ?? record.goldFineness!,
        inputWeight: inputWeight,
        inputWeightUnit: inputWeightUnit,
        priceUnit: priceUnit,
        pricePerUnitToman: pricePerUnitToman,
        totalToman: totalToman,
      );
    }
    return ZarGoldDealPricing(
      fineness: record.goldFineness!,
      priceReferenceFineness:
          record.goldPriceReferenceFineness ?? record.goldFineness!,
      inputWeight: inputWeight,
      inputWeightUnit: inputWeightUnit,
      priceUnit: priceUnit,
      pricePerUnitToman: pricePerUnitToman,
      totalToman: totalToman,
    );
  }

  /// Strip currency labels / Latin letters so formatted displays like
  /// `۱٬۰۰۰٬۰۰۰ تومان` or `$10,000.50` round-trip through [ZarAmountParser].
  /// Keep Persian/Arabic digits — they live in the same Unicode block as letters.
  String _numericOnly(String display) {
    return display
        .replaceAll('تومان', '')
        .replaceAll(RegExp(r'AED|CAD|USD|EUR|TRY|GBP', caseSensitive: false), '')
        .replaceAll(RegExp(r'[A-Za-z$€£₺]'), '')
        .trim();
  }

  DateTime _uiDateTime(AppRecord record) {
    // Prefer calendarAt (domain scheduledAt/dealAt) when present so round-trips
    // keep the real instant; otherwise match dueDateTimeFromJalali (09:00).
    final stamped = record.calendarAt;
    if (stamped != null) return stamped.toLocal();
    final gregorian = record.date.toGregorian();
    return DateTime(
      gregorian.year,
      gregorian.month,
      gregorian.day,
      record.time?.hour ?? 9,
      record.time?.minute ?? 0,
    );
  }

  String _amountDisplay(ZarAssetAmount amount) {
    switch (amount) {
      case ZarGoldAssetAmount():
        return toPersianDigits(amount.value.decimal);
      case ZarSilverAssetAmount():
        return toPersianDigits(amount.value.decimal);
      case ZarCurrencyAssetAmount():
        return ZarAmountFormatter.currency(amount.value);
      case ZarCoinBundleAmount(:final lines):
        return lines
            .map(
              (line) =>
                  '${toPersianDigits(line.quantity.toString())} × ${line.coinTypeNameSnapshot}',
            )
            .join(' • ');
      case ZarJewelryAssetAmount(:final value):
        return toPersianDigits(value.pieceCount);
    }
  }

  String _assetLabel(ZarAssetAmount amount) => switch (amount) {
    ZarGoldAssetAmount() => 'گرم طلا',
    ZarSilverAssetAmount() => 'گرم نقره',
    ZarCurrencyAssetAmount(:final value) =>
      value.code == 'TOMAN' ? 'وجه نقد' : 'ارز',
    ZarCoinBundleAmount() => 'سکه',
    ZarJewelryAssetAmount() => 'قطعه جواهر',
  };

  List<AppCoinLine> _coinLinesToUi(
    ZarAssetAmount amount,
    List<ZarCoinLinePricing>? pricing,
  ) {
    if (amount is! ZarCoinBundleAmount) return const [];
    final byId = {
      for (final item in pricing ?? const <ZarCoinLinePricing>[])
        item.lineId: item,
    };
    return amount.lines
        .map((line) {
          final value = byId[line.id];
          return AppCoinLine(
            name: line.coinTypeNameSnapshot,
            quantity: line.quantity,
            weightGrams: line.weightPerPieceGrams,
            fineness: line.fineness,
            pricingMethod: value?.method.name,
            unitPriceToman: value?.unitPriceToman.wholeTomans,
            rowTotalToman: value?.rowTotalToman.wholeTomans,
          );
        })
        .toList(growable: false);
  }

  String? _currencyCode(ZarAssetAmount amount) =>
      amount is ZarCurrencyAssetAmount ? amount.value.code : null;

  SettlementStatus _settlementStatusToUi(ZarSettlementStatus status) {
    switch (status) {
      case ZarSettlementStatus.open:
        return SettlementStatus.open;
      case ZarSettlementStatus.completed:
        return SettlementStatus.completed;
      case ZarSettlementStatus.cancelled:
        return SettlementStatus.cancelled;
    }
  }

  ZarSettlementStatus _settlementStatusFromUi(SettlementStatus status) {
    switch (status) {
      case SettlementStatus.open:
        return ZarSettlementStatus.open;
      case SettlementStatus.completed:
        return ZarSettlementStatus.completed;
      case SettlementStatus.cancelled:
        return ZarSettlementStatus.cancelled;
    }
  }

  SettlementStatus _dealStatusToUi(ZarDealStatus status) {
    switch (status) {
      case ZarDealStatus.active:
        return SettlementStatus.open;
      case ZarDealStatus.completed:
        return SettlementStatus.completed;
      case ZarDealStatus.cancelled:
        return SettlementStatus.cancelled;
    }
  }

  ZarDealStatus _dealStatusFromUi(SettlementStatus status) {
    switch (status) {
      case SettlementStatus.open:
        return ZarDealStatus.active;
      case SettlementStatus.completed:
        return ZarDealStatus.completed;
      case SettlementStatus.cancelled:
        return ZarDealStatus.cancelled;
    }
  }
}
