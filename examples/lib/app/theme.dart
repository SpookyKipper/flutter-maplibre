import 'package:material_ui/material_ui.dart';

/// The colors and the font of the MapLibre brand,
/// https://maplibre.org/brand-assets/.
abstract final class Brand {
  /// Primary.
  static const blue = Color(0xFF285DAA);

  /// Accent.
  static const lightBlue = Color(0xFF95BEFA);

  /// Background in dark mode.
  static const darkBackground = Color(0xFF111725);

  /// The font of headings, bundled in `assets/fonts`.
  static const font = 'Alata';

  /// The landscape logo for a background of [brightness].
  static String logo(Brightness brightness) => brightness == Brightness.dark
      ? 'assets/brand/logo-dark-bg.png'
      : 'assets/brand/logo-light-bg.png';
}

/// The theme of the example app, in [brightness].
ThemeData exampleTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final base = ColorScheme.fromSeed(
    seedColor: Brand.blue,
    brightness: brightness,
  );
  final colors = dark
      ? base.copyWith(
          primary: Brand.lightBlue,
          onPrimary: Brand.darkBackground,
          secondary: Brand.lightBlue,
          surface: Brand.darkBackground,
          surfaceContainerLow: const Color(0xFF172033),
          surfaceContainer: const Color(0xFF1B2539),
          surfaceContainerHighest: const Color(0xFF26324A),
        )
      : base.copyWith(
          primary: Brand.blue,
          onPrimary: Colors.white,
          surface: Colors.white,
          surfaceContainerLow: const Color(0xFFF3F6FB),
        );
  final text = ThemeData(brightness: brightness).textTheme;
  TextStyle? heading(TextStyle? style) =>
      style?.copyWith(fontFamily: Brand.font);
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    textTheme: text.copyWith(
      displayLarge: heading(text.displayLarge),
      displayMedium: heading(text.displayMedium),
      displaySmall: heading(text.displaySmall),
      headlineLarge: heading(text.headlineLarge),
      headlineMedium: heading(text.headlineMedium),
      headlineSmall: heading(text.headlineSmall),
      titleLarge: heading(text.titleLarge),
      titleMedium: heading(text.titleMedium),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 12,
      minLeadingWidth: 24,
    ),
    sliderTheme: const SliderThemeData(
      showValueIndicator: ShowValueIndicator.onDrag,
    ),
  );
}
