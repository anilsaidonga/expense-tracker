import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const appName = 'Expense Tracker'; // working name: change it here later

class C {
  static const mint = Color(0xFF58B380);
  static const forest = Color(0xFF1E4A36);
  static const forestMid = Color(0xFF2D6A4F);
  static const forestDark = Color(0xFF173B2B);
  static const black = Color(0xFF000000);
  static const grey = Color(0xFFF2F2F2);
  static const text2 = Color(0xFF4A4A4A);
  static const lightGreen = Color(0xFFB9D4C5);
  static const tint = Color(0xFFDCEFE4);
  static const danger = Color(0xFFB42318);
}

TextStyle serif(double size, {Color? color}) => GoogleFonts.fraunces(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.15,
      letterSpacing: -0.5,
    );

TextStyle sans(double size,
        {FontWeight w = FontWeight.w500, Color? color}) =>
    GoogleFonts.dmSans(fontSize: size, fontWeight: w, color: color);

/// Light and dark versions of the app theme. Brand colors stay the same;
/// backgrounds, cards, fields and text flip with the brightness.
ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: C.mint,
    brightness: brightness,
  ).copyWith(
    primary: dark ? C.mint : C.forest,
    onPrimary: dark ? Colors.black : Colors.white,
    secondary: C.mint,
    onSecondary: Colors.black,
    surface: dark ? const Color(0xFF121212) : Colors.white,
    onSurface: dark ? const Color(0xFFF3F3F3) : Colors.black,
    surfaceContainer: dark ? const Color(0xFF1E1E1E) : C.grey,
    surfaceContainerHighest: dark ? const Color(0xFF2A2A2A) : C.grey,
    onSurfaceVariant: dark ? const Color(0xFFB8B8B8) : C.text2,
    outlineVariant: dark ? const Color(0xFF3A3A3A) : const Color(0xFFDADADA),
    error: dark ? const Color(0xFFFF8A80) : C.danger,
    onError: dark ? Colors.black : Colors.white,
    surfaceTint: Colors.transparent,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: scheme.surface,
    dividerColor: scheme.outlineVariant,
  );
}

/// Short names for the colors screens use most. Read them from a BuildContext
/// so they follow the current theme.
extension AppColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  Color get bg => colors.surface;
  Color get card => colors.surfaceContainer;
  Color get field => colors.surfaceContainerHighest;
  Color get ink => colors.onSurface;
  Color get ink2 => colors.onSurfaceVariant;
  Color get line => colors.outlineVariant;
  Color get accent => colors.primary;
  Color get dangerColor => colors.error;
}
