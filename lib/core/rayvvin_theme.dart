import 'package:flutter/material.dart';

class RayvvinColors {
  RayvvinColors._();

  // Signature Rayvvin UK Warm Sunlit Editorial Palette
  static const Color pine = Color(0xFF0A2E28);
  static const Color pineLight = Color(0xFF144940);
  static const Color teal = Color(0xFF1E6F5C);
  static const Color sage = Color(0xFF1B5E4E);
  static const Color mint = Color(0xFFE8F4EF);
  static const Color mintBright = Color(0xFF9EE0C9);

  // Warm Spiced Terracotta Accents (matching rayvvin.com storefront)
  static const Color terracotta = Color(0xFFC9582B);
  static const Color terracottaLight = Color(0xFFE07A4F);
  static const Color terracottaTint = Color(0xFFFDF0EA);
  static const Color saffron = Color(0xFFD96B27);
  static const Color saffronTint = Color(0xFFFFF4EC);

  static const Color danger = Color(0xFFC8372D);
  static const Color dangerTint = Color(0xFFFDEDEC);
  static const Color sky = Color(0xFF0E7490);
  static const Color skyTint = Color(0xFFECFEFF);

  // Light Surfaces (Warm Sunlit Linen)
  static const Color lightCanvas = Color(0xFFFBF8F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSubtle = Color(0xFFF3EFE6);
  static const Color lightLine = Color(0xFFE8E1D5);
  static const Color lightMutedInk = Color(0xFF5D6E68);

  // Dark Surfaces (Obsidian Pine)
  static const Color darkCanvas = Color(0xFF071614);
  static const Color darkSurface = Color(0xFF0E2320);
  static const Color darkSubtle = Color(0xFF16322D);
  static const Color darkLine = Color(0xFF21423C);
  static const Color darkInk = Color(0xFFF5F2EA);
  static const Color darkMutedInk = Color(0xFF93ABA3);
}

class RayvvinTheme {
  RayvvinTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: RayvvinColors.teal,
      brightness: Brightness.light,
      primary: RayvvinColors.pine,
      onPrimary: Colors.white,
      secondary: RayvvinColors.terracotta,
      onSecondary: Colors.white,
      surface: RayvvinColors.lightSurface,
      onSurface: RayvvinColors.pine,
      error: RayvvinColors.danger,
      outline: RayvvinColors.lightLine,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: RayvvinColors.lightCanvas,
      dividerColor: RayvvinColors.lightLine,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: RayvvinColors.lightCanvas,
        foregroundColor: RayvvinColors.pine,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: RayvvinColors.lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: RayvvinColors.lightLine, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RayvvinColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: RayvvinColors.lightLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: RayvvinColors.lightLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: RayvvinColors.pine, width: 1.6),
        ),
        labelStyle: const TextStyle(
          fontSize: 13.5,
          color: RayvvinColors.lightMutedInk,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: const TextStyle(
          fontSize: 13.5,
          color: RayvvinColors.lightMutedInk,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: RayvvinColors.pine,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RayvvinColors.pine,
          side: const BorderSide(color: RayvvinColors.lightLine),
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: RayvvinColors.lightSurface,
        selectedColor: RayvvinColors.pine,
        side: const BorderSide(color: RayvvinColors.lightLine),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: RayvvinColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: RayvvinColors.pine,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: RayvvinColors.teal,
      brightness: Brightness.dark,
      primary: RayvvinColors.mintBright,
      onPrimary: RayvvinColors.pine,
      secondary: RayvvinColors.terracottaLight,
      onSecondary: Colors.white,
      surface: RayvvinColors.darkSurface,
      onSurface: RayvvinColors.darkInk,
      error: const Color(0xFFEF6B63),
      outline: RayvvinColors.darkLine,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: RayvvinColors.darkCanvas,
      dividerColor: RayvvinColors.darkLine,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: RayvvinColors.darkCanvas,
        foregroundColor: RayvvinColors.darkInk,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: RayvvinColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: RayvvinColors.darkLine, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RayvvinColors.darkSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: RayvvinColors.darkLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: RayvvinColors.darkLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: RayvvinColors.mintBright, width: 1.6),
        ),
        labelStyle: const TextStyle(
          fontSize: 13.5,
          color: RayvvinColors.darkMutedInk,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: const TextStyle(
          fontSize: 13.5,
          color: RayvvinColors.darkMutedInk,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: RayvvinColors.teal,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RayvvinColors.darkInk,
          side: const BorderSide(color: RayvvinColors.darkLine),
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: RayvvinColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: RayvvinColors.darkSubtle,
        contentTextStyle: const TextStyle(
          color: RayvvinColors.darkInk,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
