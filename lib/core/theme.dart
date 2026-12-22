import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/settings.dart';

/// A colour theme. People pick one from the tiles in the menu or Settings.
class Palette {
  const Palette({
    required this.id,
    required this.name,
    required this.dark,
    required this.band,
    required this.bandInk,
    required this.page,
    required this.card,
    required this.cardBorder,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.rule,
    required this.brand,
    required this.onBrand,
    required this.accent,
    required this.success,
    required this.successBg,
    required this.warn,
    required this.warnBg,
    required this.danger,
    required this.dangerBg,
    this.glass = false,
  });

  final String id;
  final String name;
  final bool dark;

  /// The header band and the screens before sign in.
  final Color band, bandInk;
  final Color page, card, cardBorder;
  final Color ink, ink2, ink3, rule;

  /// Buttons, links, the active tab. [onBrand] is text on it.
  final Color brand, onBrand;

  /// The small highlight (the tab indicator, section markers).
  final Color accent;
  final Color success, successBg, warn, warnBg, danger, dangerBg;

  /// Cards are frosted glass, like the website.
  final bool glass;

  static const navy = Palette(
    id: 'navy',
    name: 'Navy',
    dark: false,
    band: Color(0xFF15293D),
    bandInk: Color(0xFFFFFFFF),
    page: Color(0xFFF4F5F7),
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFE7E9EE),
    ink: Color(0xFF0B0F14),
    ink2: Color(0xFF4B5563),
    ink3: Color(0xFF8A94A3),
    rule: Color(0xFFE7E9EE),
    brand: Color(0xFF15293D),
    onBrand: Color(0xFFFFFFFF),
    accent: Color(0xFF3B6EA5),
    success: Color(0xFF15803D),
    successBg: Color(0xFFDCFCE7),
    warn: Color(0xFFB45309),
    warnBg: Color(0xFFFEF3C7),
    danger: Color(0xFFDC2626),
    dangerBg: Color(0xFFFEE2E2),
  );

  static const midnight = Palette(
    id: 'midnight',
    name: 'Midnight',
    dark: true,
    band: Color(0xFF0A0A0A),
    bandInk: Color(0xFFF5F5F5),
    page: Color(0xFF000000),
    card: Color(0x0DFFFFFF),
    cardBorder: Color(0x14FFFFFF),
    ink: Color(0xFFF5F5F5),
    ink2: Color(0xFFA3A3A3),
    ink3: Color(0xFF737373),
    rule: Color(0xFF262626),
    brand: Color(0xFFFFFFFF),
    onBrand: Color(0xFF0A0A0A),
    accent: Color(0xFFE5E5E5),
    success: Color(0xFF4ADE80),
    successBg: Color(0x264ADE80),
    warn: Color(0xFFFBBF24),
    warnBg: Color(0x26FBBF24),
    danger: Color(0xFFF87171),
    dangerBg: Color(0x26F87171),
    glass: true,
  );

  static const graphite = Palette(
    id: 'graphite',
    name: 'Graphite',
    dark: false,
    band: Color(0xFF171717),
    bandInk: Color(0xFFFAFAFA),
    page: Color(0xFFF5F5F4),
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFE7E5E4),
    ink: Color(0xFF0C0A09),
    ink2: Color(0xFF57534E),
    ink3: Color(0xFF8F8A85),
    rule: Color(0xFFE7E5E4),
    brand: Color(0xFF171717),
    onBrand: Color(0xFFFFFFFF),
    accent: Color(0xFF737373),
    success: Color(0xFF15803D),
    successBg: Color(0xFFDCFCE7),
    warn: Color(0xFFB45309),
    warnBg: Color(0xFFFEF3C7),
    danger: Color(0xFFDC2626),
    dangerBg: Color(0xFFFEE2E2),
  );

  static const dusk = Palette(
    id: 'dusk',
    name: 'Dusk',
    dark: true,
    band: Color(0xFF0E1C2B),
    bandInk: Color(0xFFEAF1F8),
    page: Color(0xFF09131E),
    card: Color(0xFF12243A),
    cardBorder: Color(0xFF1C3450),
    ink: Color(0xFFEAF1F8),
    ink2: Color(0xFF9FB3C8),
    ink3: Color(0xFF6C849C),
    rule: Color(0xFF1C3450),
    brand: Color(0xFF8CB8E8),
    onBrand: Color(0xFF09131E),
    accent: Color(0xFF8CB8E8),
    success: Color(0xFF4ADE80),
    successBg: Color(0x264ADE80),
    warn: Color(0xFFFBBF24),
    warnBg: Color(0x26FBBF24),
    danger: Color(0xFFF87171),
    dangerBg: Color(0x26F87171),
  );

  static const sand = Palette(
    id: 'sand',
    name: 'Sand',
    dark: false,
    band: Color(0xFF3D2E1F),
    bandInk: Color(0xFFFBF6EE),
    page: Color(0xFFFAF6F0),
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFEDE3D5),
    ink: Color(0xFF1F1810),
    ink2: Color(0xFF5C4F40),
    ink3: Color(0xFF948572),
    rule: Color(0xFFEDE3D5),
    brand: Color(0xFF3D2E1F),
    onBrand: Color(0xFFFBF6EE),
    accent: Color(0xFFB7793B),
    success: Color(0xFF15803D),
    successBg: Color(0xFFDCFCE7),
    warn: Color(0xFFB45309),
    warnBg: Color(0xFFFEF3C7),
    danger: Color(0xFFDC2626),
    dangerBg: Color(0xFFFEE2E2),
  );

  static const all = [navy, midnight, graphite, dusk, sand];

  /// "auto" follows the phone: Navy by day, Midnight at night.
  static const autoId = 'auto';

  static Palette resolve(String? id, Brightness phone) {
    if (id == null || id == autoId) {
      return phone == Brightness.dark ? midnight : navy;
    }
    return all.firstWhere((p) => p.id == id, orElse: () => navy);
  }
}

/// The live palette. Every colour in the app reads from here, so a theme change recolours everything.
abstract final class GT {
  static Palette current = Palette.navy;

  static Color get band => current.band;
  static Color get bandInk => current.bandInk;
  static Color get page => current.page;
  static Color get card => current.card;
  static Color get cardBorder => current.cardBorder;
  static Color get ink => current.ink;
  static Color get ink2 => current.ink2;
  static Color get ink3 => current.ink3;
  static Color get rule => current.rule;
  static Color get brand => current.brand;
  static Color get onBrand => current.onBrand;
  static Color get accent => current.accent;
  static Color get success => current.success;
  static Color get successBg => current.successBg;
  static Color get warn => current.warn;
  static Color get warnBg => current.warnBg;
  static Color get danger => current.danger;
  static Color get dangerBg => current.dangerBg;
  static bool get dark => current.dark;
  static bool get glass => current.glass;

  /// Soft shadow under cards (none on glass and dark themes, where borders do the work).
  static List<BoxShadow> get cardShadow => current.dark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ];

  /// A tint of the brand colour, e.g. the tab indicator.
  static Color get brandTint => current.dark
      ? const Color(0x1FFFFFFF)
      : current.brand.withValues(alpha: 0.10);

  // Shape.
  static const radius = 20.0;
  static const control = 12.0;
  static const chip = 8.0;
  static const sheet = 28.0;

  // Space.
  static const margin = 16.0;
  static const gap = 24.0;
}

/// Type: Inter everywhere, the website's face. Sizes from docs/UX.md, section 2.
abstract final class T {
  static TextStyle _inter(
    double size,
    FontWeight weight,
    double spacing,
    double height,
    Color? color,
  ) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    height: height,
    color: color ?? GT.ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static TextStyle display({Color? color}) =>
      _inter(30, FontWeight.w700, -0.6, 1.1, color);
  static TextStyle title({Color? color}) =>
      _inter(20, FontWeight.w700, -0.3, 1.2, color);
  static TextStyle subtitle({Color? color}) =>
      _inter(13, FontWeight.w400, 0, 1.3, color);
  static TextStyle heading({Color? color}) =>
      _inter(17, FontWeight.w600, -0.2, 1.3, color);
  static TextStyle rowTitle({Color? color}) =>
      _inter(15.5, FontWeight.w600, -0.1, 1.3, color);
  static TextStyle body({Color? color, FontWeight weight = FontWeight.w400}) =>
      _inter(15, weight, 0, 1.45, color);
  static TextStyle secondary({
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => _inter(13.5, weight, 0, 1.4, color ?? GT.ink2);
  static TextStyle label({Color? color}) =>
      _inter(11.5, FontWeight.w600, 0.6, 1.2, color ?? GT.ink2);
  static TextStyle button({Color? color}) =>
      _inter(15.5, FontWeight.w600, -0.1, 1.2, color);
  static TextStyle tab({required bool on, Color? color}) =>
      _inter(11.5, on ? FontWeight.w600 : FontWeight.w500, 0, 1.2, color);
}

ThemeData buildTheme() {
  final dark = GT.dark;
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: GT.page,
    colorScheme: ColorScheme.fromSeed(
      seedColor: GT.brand,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: GT.brand,
      onPrimary: GT.onBrand,
      surface: GT.page,
      onSurface: GT.ink,
      error: GT.danger,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: Settings.instance.reduceMotion
        ? const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: _NoMotion(),
              TargetPlatform.iOS: _NoMotion(),
            },
          )
        : const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            },
          ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.inter().fontFamily,
      bodyColor: GT.ink,
      displayColor: GT.ink,
    ),
    dividerTheme: DividerThemeData(color: GT.rule, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: GT.brand),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: GT.brand,
      selectionColor: GT.brand.withValues(alpha: 0.25),
      selectionHandleColor: GT.brand,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? GT.success : null,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    appBarTheme: AppBarTheme(
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
    ),
  );
}

/// Page change with no movement, for Reduce motion.
class _NoMotion extends PageTransitionsBuilder {
  const _NoMotion();
  @override
  Widget buildTransitions<R>(
    PageRoute<R> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
