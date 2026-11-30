import 'package:flutter/material.dart';

/// Shared brand colors for the admin area and its management pages.
abstract final class AdminPalette {
  static const navy = Color(0xFF152C62);
  static const blue = Color(0xFF315BB9);
  static const gold = Color(0xFFFFD66D);
  static const background = Color(0xFFF5F7FC);
  static const ink = Color(0xFF192C50);
  static const muted = Color(0xFF60708A);
  static const border = Color(0xFFE2E8F3);
}

/// Keeps the admin brand local while preserving inherited fonts and scaling.
class AdminTheme extends StatelessWidget {
  const AdminTheme({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = ColorScheme.fromSeed(
      seedColor: AdminPalette.blue,
      brightness: Brightness.light,
      primary: AdminPalette.blue,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE8EEFD),
      onPrimaryContainer: AdminPalette.navy,
      secondary: AdminPalette.gold,
      onSecondary: AdminPalette.navy,
      secondaryContainer: const Color(0xFFFFF3CE),
      onSecondaryContainer: AdminPalette.navy,
      tertiary: AdminPalette.navy,
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE8EEFD),
      onTertiaryContainer: AdminPalette.navy,
      surface: Colors.white,
      onSurface: AdminPalette.ink,
      onSurfaceVariant: AdminPalette.muted,
      outline: AdminPalette.muted,
      outlineVariant: AdminPalette.border,
      surfaceTint: Colors.transparent,
    );
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AdminPalette.border),
    );
    final actionText = base.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );

    return Theme(
      data: base.copyWith(
        brightness: Brightness.light,
        colorScheme: scheme,
        primaryColor: AdminPalette.blue,
        scaffoldBackgroundColor: AdminPalette.background,
        canvasColor: Colors.white,
        dividerColor: AdminPalette.border,
        disabledColor: AdminPalette.muted.withValues(alpha: 0.55),
        textTheme: base.textTheme.apply(
          bodyColor: AdminPalette.ink,
          displayColor: AdminPalette.ink,
        ),
        iconTheme: const IconThemeData(color: AdminPalette.muted),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AdminPalette.navy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: base.textTheme.titleLarge?.copyWith(
            color: AdminPalette.navy,
            fontWeight: FontWeight.w800,
          ),
          iconTheme: const IconThemeData(color: AdminPalette.navy),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AdminPalette.border),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          hintStyle: const TextStyle(color: AdminPalette.muted),
          labelStyle: const TextStyle(color: AdminPalette.muted),
          floatingLabelStyle: const TextStyle(color: AdminPalette.blue),
          prefixIconColor: AdminPalette.muted,
          suffixIconColor: AdminPalette.muted,
          border: inputBorder,
          enabledBorder: inputBorder,
          focusedBorder: inputBorder.copyWith(
            borderSide: const BorderSide(color: AdminPalette.blue, width: 2),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AdminPalette.blue,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: rounded,
            textStyle: actionText,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AdminPalette.blue,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: rounded,
            textStyle: actionText,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AdminPalette.blue,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            side: const BorderSide(color: AdminPalette.border),
            shape: rounded,
            textStyle: actionText,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AdminPalette.blue,
            minimumSize: const Size(48, 48),
            shape: rounded,
            textStyle: actionText,
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            foregroundColor: AdminPalette.blue,
            minimumSize: const Size(48, 48),
          ),
        ),
        listTileTheme: ListTileThemeData(
          textColor: AdminPalette.ink,
          iconColor: AdminPalette.muted,
          selectedColor: AdminPalette.navy,
          selectedTileColor: scheme.primaryContainer,
          shape: rounded,
        ),
        drawerTheme: const DrawerThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: AdminPalette.gold,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => base.textTheme.labelSmall?.copyWith(
              color: states.contains(WidgetState.selected)
                  ? AdminPalette.navy
                  : AdminPalette.muted,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? AdminPalette.navy
                  : AdminPalette.muted,
            ),
          ),
        ),
        navigationRailTheme: NavigationRailThemeData(
          backgroundColor: Colors.white,
          indicatorColor: AdminPalette.gold,
          selectedIconTheme: const IconThemeData(color: AdminPalette.navy),
          unselectedIconTheme: const IconThemeData(color: AdminPalette.muted),
          selectedLabelTextStyle: base.textTheme.labelMedium?.copyWith(
            color: AdminPalette.navy,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelTextStyle: base.textTheme.labelMedium?.copyWith(
            color: AdminPalette.muted,
          ),
        ),
        chipTheme: base.chipTheme.copyWith(
          backgroundColor: Colors.white,
          selectedColor: scheme.primaryContainer,
          secondarySelectedColor: scheme.secondaryContainer,
          side: const BorderSide(color: AdminPalette.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          labelStyle: base.textTheme.labelLarge?.copyWith(
            color: AdminPalette.ink,
          ),
          secondaryLabelStyle: base.textTheme.labelLarge?.copyWith(
            color: AdminPalette.navy,
          ),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: AdminPalette.blue,
          linearTrackColor: Color(0xFFE8EEFD),
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: AdminPalette.blue,
          selectionColor: AdminPalette.blue.withValues(alpha: 0.2),
          selectionHandleColor: AdminPalette.blue,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          showDragHandle: true,
        ),
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: AdminPalette.navy,
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: base.textTheme.bodySmall?.copyWith(color: Colors.white),
        ),
      ),
      child: ColoredBox(color: AdminPalette.background, child: child),
    );
  }
}
