import 'package:flutter/material.dart';

class RayvvinColors {
  RayvvinColors._();

  // Signature Rayvvin UK Botanical Editorial Palette
  static const Color pine = Color(0xFF09322C);
  static const Color pineLight = Color(0xFF124A42);
  static const Color teal = Color(0xFF2C7865);
  static const Color sage = Color(0xFF1E6B5A);
  static const Color mint = Color(0xFFE7F4EF);
  static const Color mintBright = Color(0xFF9EE0C9);
  static const Color saffron = Color(0xFFD96B27);
  static const Color saffronTint = Color(0xFFFFF3EB);
  static const Color danger = Color(0xFFC8372D);
  static const Color dangerTint = Color(0xFFFDEDEC);
  static const Color sky = Color(0xFF0E7490);
  static const Color skyTint = Color(0xFFECFEFF);

  // Light Surfaces (Stoneware Linen)
  static const Color lightCanvas = Color(0xFFF8F9F7);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSubtle = Color(0xFFF0F5F2);
  static const Color lightLine = Color(0xFFDEE6E1);
  static const Color lightMutedInk = Color(0xFF566B65);

  // Dark Surfaces (Obsidian Pine)
  static const Color darkCanvas = Color(0xFF071614);
  static const Color darkSurface = Color(0xFF0E221F);
  static const Color darkSubtle = Color(0xFF15302C);
  static const Color darkLine = Color(0xFF21423C);
  static const Color darkInk = Color(0xFFF0F5F2);
  static const Color darkMutedInk = Color(0xFF8FA8A0);
}

class RayvvinTheme {
  RayvvinTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: RayvvinColors.teal,
      brightness: Brightness.light,
      primary: RayvvinColors.pine,
      onPrimary: Colors.white,
      secondary: RayvvinColors.teal,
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
      appBarTheme: const AppBarTheme(
        backgroundColor: RayvvinColors.pine,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: RayvvinColors.lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: RayvvinColors.lightLine, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RayvvinColors.lightCanvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: RayvvinColors.lightLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: RayvvinColors.lightLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: RayvvinColors.teal, width: 1.5),
        ),
        labelStyle: const TextStyle(fontSize: 13, color: RayvvinColors.lightMutedInk),
        hintStyle: const TextStyle(fontSize: 13, color: RayvvinColors.lightMutedInk),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: RayvvinColors.pine,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RayvvinColors.pine,
          side: const BorderSide(color: RayvvinColors.lightLine),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: RayvvinColors.pine,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: RayvvinColors.teal,
      brightness: Brightness.dark,
      primary: RayvvinColors.mintBright,
      onPrimary: RayvvinColors.pine,
      secondary: RayvvinColors.teal,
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
      appBarTheme: const AppBarTheme(
        backgroundColor: RayvvinColors.darkSurface,
        foregroundColor: RayvvinColors.darkInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: RayvvinColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: RayvvinColors.darkLine, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RayvvinColors.darkCanvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: RayvvinColors.darkLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: RayvvinColors.darkLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: RayvvinColors.mintBright, width: 1.5),
        ),
        labelStyle: const TextStyle(fontSize: 13, color: RayvvinColors.darkMutedInk),
        hintStyle: const TextStyle(fontSize: 13, color: RayvvinColors.darkMutedInk),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: RayvvinColors.teal,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RayvvinColors.darkInk,
          side: const BorderSide(color: RayvvinColors.darkLine),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: RayvvinColors.darkSubtle,
        contentTextStyle: const TextStyle(color: RayvvinColors.darkInk, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
