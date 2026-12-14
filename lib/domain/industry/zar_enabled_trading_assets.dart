import '../accounting/zar_asset_identity.dart';

/// Trading assets enabled for *new* quick-entry operations.
///
/// Disabling an asset never deletes balances; see [ZarWorkspaceCapabilities]
/// and report configuration for historical visibility.
class ZarEnabledTradingAssets {
  ZarEnabledTradingAssets({
    List<ZarAssetIdentity>? identities,
    this.defaultTradingAssetKey,
    List<String>? displayOrderKeys,
  }) : identities = List.unmodifiable(identities ?? const []),
       displayOrderKeys = List.unmodifiable(displayOrderKeys ?? const []) {
    final keys = this.identities.map((a) => a.key).toList(growable: false);
    if (keys.toSet().length != keys.length) {
      throw const FormatException('هویت دارایی تکراری مجاز نیست.');
    }
    final order = this.displayOrderKeys;
    if (order.toSet().length != order.length) {
      throw const FormatException('کلید ترتیب نمایش تکراری مجاز نیست.');
    }
    for (final orderKey in order) {
      if (!keys.contains(orderKey)) {
        throw FormatException('کلید ترتیب نمایش نامعتبر است: $orderKey');
      }
    }
    if (defaultTradingAssetKey != null &&
        defaultTradingAssetKey!.trim().isNotEmpty &&
        !_containsKey(defaultTradingAssetKey!)) {
      throw const FormatException(
        'دارایی پیش‌فرض باید در فهرست دارایی‌های فعال باشد.',
      );
    }
  }

  final List<ZarAssetIdentity> identities;
  final String? defaultTradingAssetKey;
  final List<String> displayOrderKeys;

  bool get isEmpty => identities.isEmpty;
  bool get isSingle => identities.length == 1;

  bool _containsKey(String key) =>
      identities.any((a) => a.key == key.trim());

  bool isEnabled(ZarAssetIdentity identity) => _containsKey(identity.key);

  ZarAssetIdentity? get defaultOrOnly {
    if (defaultTradingAssetKey != null) {
      for (final a in identities) {
        if (a.key == defaultTradingAssetKey) return a;
      }
    }
    if (identities.length == 1) return identities.single;
    return null;
  }

  /// Preferred display order: explicit order first, then remaining enabled.
  List<ZarAssetIdentity> orderedForUi() {
    final byKey = {for (final a in identities) a.key: a};
    final out = <ZarAssetIdentity>[];
    for (final key in displayOrderKeys) {
      final a = byKey.remove(key);
      if (a != null) out.add(a);
    }
    out.addAll(byKey.values);
    return out;
  }

  ZarEnabledTradingAssets copyWith({
    List<ZarAssetIdentity>? identities,
    String? defaultTradingAssetKey,
    bool clearDefault = false,
    List<String>? displayOrderKeys,
  }) => ZarEnabledTradingAssets(
    identities: identities ?? this.identities,
    defaultTradingAssetKey: clearDefault
        ? null
        : (defaultTradingAssetKey ?? this.defaultTradingAssetKey),
    displayOrderKeys: displayOrderKeys ?? this.displayOrderKeys,
  );

  ZarEnabledTradingAssets enable(ZarAssetIdentity identity) {
    if (isEnabled(identity)) return this;
    return copyWith(identities: [...identities, identity]);
  }

  /// Disables *new* trading only; does not touch ledger data.
  ZarEnabledTradingAssets disableTrading(ZarAssetIdentity identity) {
    final next = identities.where((a) => a.key != identity.key).toList();
    final clearDefault = defaultTradingAssetKey == identity.key;
    final nextKeys = next.map((a) => a.key).toSet();
    return copyWith(
      identities: next,
      clearDefault: clearDefault,
      defaultTradingAssetKey: clearDefault ? null : defaultTradingAssetKey,
      displayOrderKeys: [
        for (final k in displayOrderKeys)
          if (nextKeys.contains(k)) k,
      ],
    );
  }

  Map<String, Object?> toMap() => {
    'identities': identities.map((a) => a.key).toList(growable: false),
    'defaultTradingAssetKey': defaultTradingAssetKey,
    'displayOrderKeys': displayOrderKeys,
  };

  factory ZarEnabledTradingAssets.fromMap(Map<String, Object?> map) {
    final raw = <ZarAssetIdentity>[];
    for (final e in (map['identities'] as List? ?? const [])) {
      if (e is! String) {
        throw const FormatException('شناسه دارایی معاملاتی نامعتبر است.');
      }
      raw.add(ZarAssetIdentity.parse(e));
    }
    final order = <String>[];
    for (final e in (map['displayOrderKeys'] as List? ?? const [])) {
      if (e is! String) {
        throw const FormatException('کلید ترتیب نمایش نامعتبر است.');
      }
      order.add(e);
    }
    // Constructor enforces duplicates / order / default invariants.
    return ZarEnabledTradingAssets(
      identities: raw,
      defaultTradingAssetKey: map['defaultTradingAssetKey'] as String?,
      displayOrderKeys: order,
    );
  }
}
