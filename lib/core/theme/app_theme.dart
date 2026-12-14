import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const charcoal = Color(0xFF141513);
  static const surface = Color(0xFF20211D);
  static const gold = Color(0xFFE6BA6A);
  static const cream = Color(0xFFF6F0E5);
  static const muted = Color(0xFFB8B5AB);

  static final dark = _buildDarkTheme();

  static ThemeData _buildDarkTheme() {
    final colors =
        ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
        ).copyWith(
          primary: gold,
          onPrimary: charcoal,
          surface: surface,
          onSurface: cream,
          onSurfaceVariant: muted,
          surfaceContainerLow: surface,
          surfaceContainer: const Color(0xFF262721),
          surfaceContainerHigh: const Color(0xFF30312B),
          outline: const Color(0xFF928974),
          outlineVariant: const Color(0xFF49483E),
        );
    final base = ThemeData(useMaterial3: true, colorScheme: colors);

    return base.copyWith(
      scaffoldBackgroundColor: charcoal,
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        margin: const EdgeInsets.symmetric(vertical: 7),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 26),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: gold.withValues(alpha: .16),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? gold : muted,
          ),
        ),
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: charcoal,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: gold, width: 2),
        ),
      ),
      textTheme: base.textTheme.copyWith(
        titleLarge: base.textTheme.titleLarge?.copyWith(
          color: cream,
          fontWeight: FontWeight.w600,
          letterSpacing: -.35,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          color: cream,
          fontWeight: FontWeight.w600,
        ),
        displayLarge: const TextStyle(
          fontFamily: 'DMSerifDisplay',
          fontWeight: FontWeight.w400,
          fontSize: 72,
          height: 1.12,
          letterSpacing: -1.8,
          color: cream,
        ),
        headlineMedium: const TextStyle(
          fontFamily: 'DMSerifDisplay',
          fontWeight: FontWeight.w400,
          fontSize: 30,
          height: 1.25,
          color: cream,
        ),
        bodyLarge: const TextStyle(fontSize: 17, height: 1.7, color: muted),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.6, color: muted),
        labelSmall: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 2,
          color: gold,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: charcoal,
          minimumSize: const Size(190, 56),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: charcoal,
        foregroundColor: cream,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: gold),
    );
  }
}
