import 'package:flutter/material.dart';

import '../../shared/models/models.dart';

/// FocusLock design system: indigo / purple / blue, white & light grey, deep navy dark mode.
class AppColors {
  static const primary = Color(0xFF5B4BE8);
  static const primaryDark = Color(0xFF4335C9);
  static const blue = Color(0xFF2F80ED);
  static const indigo = Color(0xFF3F3DBA);
  static const success = Color(0xFF1FA971);
  static const warning = Color(0xFFF2994A);
  static const danger = Color(0xFFE5484D);
  static const star = Color(0xFFF5B400);
  static const lightBg = Color(0xFFF4F5FB);
  static const navy = Color(0xFF0E1430);
  static const navySurface = Color(0xFF182042);

  /// Hero gradient per mode, so each experience feels different.
  static List<Color> modeGradient(UserMode m) => switch (m) {
        UserMode.primary => const [Color(0xFFFF9A62), Color(0xFFF65C8A)],
        UserMode.middle => const [Color(0xFF22C1C3), Color(0xFF2F80ED)],
        UserMode.career => const [Color(0xFF5B4BE8), Color(0xFF2F80ED)],
        UserMode.work => const [Color(0xFF1E2A5A), Color(0xFF4A5BD6)],
      };
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: b,
      primary: dark ? const Color(0xFF8E82FF) : AppColors.primary,
      surface: dark ? AppColors.navySurface : Colors.white,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: b);
    return base.copyWith(
      scaffoldBackgroundColor: dark ? AppColors.navy : AppColors.lightBg,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: dark ? const Color(0xFF26305C) : const Color(0xFFE7E8F2)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF1F2850) : const Color(0xFFF1F2F8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      chipTheme: base.chipTheme.copyWith(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
