import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import 'billing.dart';

const brandSeed = Color(0xFF1E5EFF);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: brandSeed,
    brightness: b,
    surface: dark ? const Color(0xFF0F1115) : const Color(0xFFF6F7FB),
  );
  final radius = BorderRadius.circular(14);
  final cardColor = dark ? const Color(0xFF1A1D23) : Colors.white;
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cardColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outlineVariant)),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outlineVariant)),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: radius)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      showCheckmark: false,
    ),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.4), space: 1),
    bottomAppBarTheme: BottomAppBarThemeData(color: cardColor, elevation: 8, shadowColor: Colors.black26),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: scheme.surface),
  );
}

extension StatusUi on SubscriberStatus {
  String label(Tr t) => switch (this) {
        SubscriberStatus.active => t.statusActive,
        SubscriberStatus.dueSoon => t.statusDueSoon,
        SubscriberStatus.expired => t.statusExpired,
        SubscriberStatus.suspended => t.statusSuspended,
      };
  Color get color => switch (this) {
        SubscriberStatus.active => const Color(0xFF16A34A),
        SubscriberStatus.dueSoon => const Color(0xFFF59E0B),
        SubscriberStatus.expired => const Color(0xFFDC2626),
        SubscriberStatus.suspended => const Color(0xFF6B7280),
      };
}
