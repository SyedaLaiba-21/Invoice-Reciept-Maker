import 'package:flutter/material.dart';

class AppColors {
  static const inkBlack = Color(0xFF0D1B2A);
  static const prussianBlue = Color(0xFF1B263B);
  static const duskBlue = Color(0xFF415A77);
  static const dustyDenim = Color(0xFF778DA9);
  // High-contrast secondary text: dark slate on light surfaces, light slate on dark ones.
  static const textMuted = Color(0xFF425468);
  static const textMutedDark = Color(0xFFB4C2D3);
  static const alabaster = Color(0xFFE0E1DD);
  static const success = Color(0xFF477C60);
  static const warning = Color(0xFF9A783B);
  static const error = Color(0xFFA45C55);
  static const overdue = Color(0xFFA45C55);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightBackground = Color(0xFFF5F7FA);
  static const lightDivider = Color(0xFFE7EBF0);
  static const darkSurface = Color(0xFF1B263B);
  static const darkBackground = Color(0xFF0D1B2A);
  static const darkElevated = Color(0xFF243249);
  static const invoiceBlue = Color(0xFFE4EDF7);
  static const receiptGreen = Color(0xFFE2F0E9);
  static const quoteSand = Color(0xFFF4ECDF);

  /// Secondary/muted text color that stays readable in both light and dark themes.
  static Color muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? textMutedDark : textMuted;
}
