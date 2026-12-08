/// Versioned accounting policy — methods are declarative, not silent hardcodes
/// for production cutover without owner/accountant approval.
class ZarAccountingPolicy {
  const ZarAccountingPolicy({
    required this.version,
    this.operationalCurrencyCode = 'TOMAN',
    this.meltedGoldCostMethod = 'moving_weighted_average',
    this.coinCostMethod = 'per_identity_weighted_average',
    this.jewelryCostMethod = 'specific_identification',
    this.fxCashClassification = 'pending_accountant_signoff',
    this.revenueRecognition = 'control_transfer_not_cash',
  });

  final String version;
  final String operationalCurrencyCode;

  /// Proposed defaults from Phase 4 brief — require sign-off before prod.
  final String meltedGoldCostMethod;
  final String coinCostMethod;
  final String jewelryCostMethod;
  final String fxCashClassification;
  final String revenueRecognition;

  static const bootstrapV1 = ZarAccountingPolicy(version: 'policy-v1-draft');

  factory ZarAccountingPolicy.fromMap(Map<String, Object?> map) =>
      ZarAccountingPolicy(
        version: map['version']! as String,
        operationalCurrencyCode:
            map['operationalCurrencyCode'] as String? ?? 'TOMAN',
        meltedGoldCostMethod:
            map['meltedGoldCostMethod'] as String? ??
            'moving_weighted_average',
        coinCostMethod:
            map['coinCostMethod'] as String? ??
            'per_identity_weighted_average',
        jewelryCostMethod:
            map['jewelryCostMethod'] as String? ?? 'specific_identification',
        fxCashClassification:
            map['fxCashClassification'] as String? ??
            'pending_accountant_signoff',
        revenueRecognition:
            map['revenueRecognition'] as String? ??
            'control_transfer_not_cash',
      );

  Map<String, Object?> toMap() => {
    'version': version,
    'operationalCurrencyCode': operationalCurrencyCode,
    'meltedGoldCostMethod': meltedGoldCostMethod,
    'coinCostMethod': coinCostMethod,
    'jewelryCostMethod': jewelryCostMethod,
    'fxCashClassification': fxCashClassification,
    'revenueRecognition': revenueRecognition,
  };
}

/// Placeholder interface for future cost layers (not activated in P1 P&L).
abstract class ZarInventoryCostBasis {
  String get assetIdentityKey;
  String get quantity;
  BigInt get unitCostToman;
  String get method;
}
