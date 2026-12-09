import 'package:flutter/material.dart';

import 'zar_theme.dart';

/// P6 selectable visual families (D2). Independent of Simple/Pro and industry.
enum ZarVisualFamily {
  /// Default — C / Atelier.
  atelier,

  /// B / Pulse — denser trading feel.
  pulse,

  /// A / Luminous — balanced emerald accent.
  luminous,
}

/// Light / dark / follow system — independent of [ZarVisualFamily].
enum ZarAppearanceBrightnessPreference {
  light,
  dark,
  system,
}

/// Persisted appearance + accessibility toggles. Never mutates accounting.
class ZarAppearanceSettings {
  const ZarAppearanceSettings({
    this.family = ZarVisualFamily.atelier,
    this.brightness = ZarAppearanceBrightnessPreference.system,
    this.reduceTransparency = false,
    this.reduceMotion = false,
  });

  final ZarVisualFamily family;
  final ZarAppearanceBrightnessPreference brightness;
  final bool reduceTransparency;
  final bool reduceMotion;

  ZarAppearanceSettings copyWith({
    ZarVisualFamily? family,
    ZarAppearanceBrightnessPreference? brightness,
    bool? reduceTransparency,
    bool? reduceMotion,
  }) =>
      ZarAppearanceSettings(
        family: family ?? this.family,
        brightness: brightness ?? this.brightness,
        reduceTransparency: reduceTransparency ?? this.reduceTransparency,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );

  ThemeMode get themeMode => switch (brightness) {
        ZarAppearanceBrightnessPreference.light => ThemeMode.light,
        ZarAppearanceBrightnessPreference.dark => ThemeMode.dark,
        ZarAppearanceBrightnessPreference.system => ThemeMode.system,
      };

  Map<String, Object?> toMap() => {
        'family': family.name,
        'brightness': brightness.name,
        'reduceTransparency': reduceTransparency,
        'reduceMotion': reduceMotion,
        'schemaVersion': 1,
      };

  factory ZarAppearanceSettings.fromMap(Map<String, Object?> map) {
    ZarVisualFamily family = ZarVisualFamily.atelier;
    for (final value in ZarVisualFamily.values) {
      if (value.name == map['family']) {
        family = value;
        break;
      }
    }
    ZarAppearanceBrightnessPreference brightness =
        ZarAppearanceBrightnessPreference.system;
    for (final value in ZarAppearanceBrightnessPreference.values) {
      if (value.name == map['brightness']) {
        brightness = value;
        break;
      }
    }
    return ZarAppearanceSettings(
      family: family,
      brightness: brightness,
      reduceTransparency: map['reduceTransparency'] as bool? ?? false,
      reduceMotion: map['reduceMotion'] as bool? ?? false,
    );
  }
}

/// Brand / surface palette for one family × brightness.
class ZarFamilyPalette {
  const ZarFamilyPalette({
    required this.accent,
    required this.onAccent,
    required this.scaffold,
    required this.surface,
    required this.glassFill,
    required this.glassStroke,
  });

  final Color accent;
  final Color onAccent;
  final Color scaffold;
  final Color surface;
  final Color glassFill;
  final Color glassStroke;

  static ZarFamilyPalette resolve({
    required ZarVisualFamily family,
    required Brightness brightness,
    required bool reduceTransparency,
  }) {
    final dark = brightness == Brightness.dark;
    switch (family) {
      case ZarVisualFamily.atelier:
        return ZarFamilyPalette(
          accent: dark ? const Color(0xFFD4B78A) : const Color(0xFFC4A574),
          onAccent: const Color(0xFF1A1408),
          scaffold: dark ? const Color(0xFF141210) : const Color(0xFFF7F4EE),
          surface: dark ? const Color(0xFF1C1A17) : const Color(0xFFFFFDF9),
          glassFill: reduceTransparency
              ? (dark ? const Color(0xFF1C1A17) : const Color(0xFFFFFDF9))
              : (dark
                  ? const Color(0x991C1A17)
                  : const Color(0xCCFFFDF9)),
          glassStroke: dark
              ? const Color(0x33D4B78A)
              : const Color(0x33C4A574),
        );
      case ZarVisualFamily.pulse:
        return ZarFamilyPalette(
          accent: dark ? const Color(0xFFD9A355) : const Color(0xFFC08A3D),
          onAccent: dark ? const Color(0xFF241600) : const Color(0xFF1F1300),
          scaffold: dark ? const Color(0xFF101412) : const Color(0xFFF3F6F4),
          surface: dark ? const Color(0xFF171C19) : Colors.white,
          glassFill: reduceTransparency
              ? (dark ? const Color(0xFF171C19) : Colors.white)
              : (dark
                  ? const Color(0x99171C19)
                  : const Color(0xCCFFFFFF)),
          glassStroke: dark
              ? const Color(0x33D9A355)
              : const Color(0x33C08A3D),
        );
      case ZarVisualFamily.luminous:
        return ZarFamilyPalette(
          accent: dark ? const Color(0xFF8FD0B0) : const Color(0xFF0F3D2E),
          onAccent: dark ? const Color(0xFF0C1713) : const Color(0xFFF7F0E2),
          scaffold: dark ? const Color(0xFF0C1713) : const Color(0xFFF4F1EA),
          surface: dark ? const Color(0xFF16241D) : const Color(0xFFFFFDF8),
          glassFill: reduceTransparency
              ? (dark ? const Color(0xFF16241D) : const Color(0xFFFFFDF8))
              : (dark
                  ? const Color(0x9916241D)
                  : const Color(0xCCFFFDF8)),
          glassStroke: dark
              ? const Color(0x338FD0B0)
              : const Color(0x330F3D2E),
        );
    }
  }
}

/// Builds Material theme for a P6 visual family while preserving ZarSemanticColors.
ThemeData zarBuildThemeForFamily({
  required Brightness brightness,
  ZarVisualFamily family = ZarVisualFamily.atelier,
  bool reduceTransparency = false,
}) {
  final base = zarBuildTheme(brightness);
  final palette = ZarFamilyPalette.resolve(
    family: family,
    brightness: brightness,
    reduceTransparency: reduceTransparency,
  );
  final scheme = base.colorScheme.copyWith(
    primary: palette.accent,
    onPrimary: palette.onAccent,
    secondary: palette.accent,
    onSecondary: palette.onAccent,
    tertiary: palette.accent,
    onTertiary: palette.onAccent,
  );
  return base.copyWith(
    scaffoldBackgroundColor: palette.scaffold,
    colorScheme: scheme,
    cardTheme: base.cardTheme.copyWith(color: palette.surface),
    appBarTheme: base.appBarTheme.copyWith(backgroundColor: palette.scaffold),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: palette.surface,
    ),
    extensions: <ThemeExtension<dynamic>>[
      brightness == Brightness.dark
          ? ZarSemanticColors.dark
          : ZarSemanticColors.light,
      ZarGlassTokens(
        fill: palette.glassFill,
        stroke: palette.glassStroke,
        reduceTransparency: reduceTransparency,
      ),
    ],
  );
}

/// Glass surface tokens — navigation / controls only, not primary financial text.
class ZarGlassTokens extends ThemeExtension<ZarGlassTokens> {
  const ZarGlassTokens({
    required this.fill,
    required this.stroke,
    required this.reduceTransparency,
  });

  final Color fill;
  final Color stroke;
  final bool reduceTransparency;

  @override
  ZarGlassTokens copyWith({
    Color? fill,
    Color? stroke,
    bool? reduceTransparency,
  }) =>
      ZarGlassTokens(
        fill: fill ?? this.fill,
        stroke: stroke ?? this.stroke,
        reduceTransparency: reduceTransparency ?? this.reduceTransparency,
      );

  @override
  ZarGlassTokens lerp(ThemeExtension<ZarGlassTokens>? other, double t) {
    if (other is! ZarGlassTokens) return this;
    return ZarGlassTokens(
      fill: Color.lerp(fill, other.fill, t)!,
      stroke: Color.lerp(stroke, other.stroke, t)!,
      reduceTransparency:
          t < 0.5 ? reduceTransparency : other.reduceTransparency,
    );
  }
}

extension ZarGlassContext on BuildContext {
  ZarGlassTokens get zarGlass =>
      Theme.of(this).extension<ZarGlassTokens>() ??
      const ZarGlassTokens(
        fill: Color(0xCCFFFDF9),
        stroke: Color(0x33C4A574),
        reduceTransparency: false,
      );
}

/// Refined glass panel for chrome (nav / sheets), not for primary money figures.
class ZarGlassPanel extends StatelessWidget {
  const ZarGlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final glass = context.zarGlass;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: glass.fill,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: glass.stroke),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
