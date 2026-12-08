import 'package:flutter/widgets.dart';

/// Product brand (launcher icon label + in-app mark only).
/// Official FA name — Titan Gold / تایتان گلد (repo codename remains ZAR).
const zarProductBrandName = 'تایتان گلد';

/// Official English product name (docs / future EN surfaces).
const zarProductBrandNameEn = 'Titan Gold';

/// Launcher + home-header mark asset.
const zarProductBrandMarkAsset = 'assets/branding/titan_gold_mark.png';

/// Fallback shop title until the owner sets a workspace display name.
const zarDefaultShopName = 'فروشگاه من';

String zarShopNameOrDefault(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return zarDefaultShopName;
  return trimmed;
}

/// App-wide shop title so pushed routes / share sheets always see the
/// current workspace display name (InheritedWidgets on [home] do not).
final ValueNotifier<String> zarActiveShopName = ValueNotifier<String>(
  zarDefaultShopName,
);

void zarSetActiveShopName(String? raw) {
  zarActiveShopName.value = zarShopNameOrDefault(raw);
}

/// Provides the active workspace shop name to share/PDF/header surfaces.
class ZarShopScope extends InheritedWidget {
  const ZarShopScope({
    super.key,
    required this.shopName,
    required super.child,
  });

  final String shopName;

  static String of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ZarShopScope>();
    if (scope != null) return zarShopNameOrDefault(scope.shopName);
    return zarActiveShopName.value;
  }

  static String maybeOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<ZarShopScope>();
    if (scope != null) return zarShopNameOrDefault(scope.shopName);
    return zarActiveShopName.value;
  }

  @override
  bool updateShouldNotify(ZarShopScope oldWidget) =>
      oldWidget.shopName != shopName;
}
