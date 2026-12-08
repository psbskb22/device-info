import 'package:device_info/resources/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The app's Material 3 theme, built from the green of the launcher icon.
///
/// Text uses each platform's own font: Roboto on Android and the web, San
/// Francisco on Apple platforms, Segoe UI on Windows and the system font on
/// Linux.
ThemeData buildTheme(Brightness brightness) {
  final seeded = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
  );
  // Dark mode sits on a near-black with lighter cards; light mode keeps the
  // seeded surfaces, which dark text needs.
  final scheme = brightness == Brightness.dark
      ? seeded.copyWith(
          surface: AppColors.darkBackground,
          surfaceContainerLow: AppColors.darkCard,
        )
      : seeded;
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: scheme.outlineVariant,
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      space: 1,
      thickness: 1,
    ),
  );
}
