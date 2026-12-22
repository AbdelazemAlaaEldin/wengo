import 'package:flutter/material.dart';

/// Wengo brand colours, taken from the app's existing screens: burnt orange/red and navy
/// on cream. Light theme only.
class WengoColors {
  const WengoColors._();

  static const Color cream = Color(0xFFFFF7EC);
  static const Color creamDeep = Color(0xFFF2E5CF);
  static const Color line = Color(0xFFEBDCC3);
  static const Color navy = Color(0xFF16294D);
  static const Color red = Color(0xFFD9481C);
  static const Color redSoft = Color(0xFFFBEBEB);
  static const Color redLine = Color(0xFFF0CFD2);
  static const Color muted = Color(0xFF79819A);
  static const Color ink = Color(0xFF1B2436);
  static const Color chipBg = Color(0xFFF6EEDF);
  static const Color chipLine = Color(0xFFEFE2C9);
  static const Color kidBg = Color(0xFFEAF3E8);
  static const Color kidInk = Color(0xFF2E6B3A);
  static const Color pillBg = Color(0xFFFBF0DA);
  static const Color pillInk = Color(0xFF8A5A12);
}

/// Wrap your app (or the AI screens) with this theme, or copy the colours into
/// your own theme. Nothing here depends on a custom font: the app can swap in
/// its own fontFamily later.
ThemeData wengoLightTheme() {
  final ThemeData base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: WengoColors.cream,
    colorScheme: base.colorScheme.copyWith(
      primary: WengoColors.red,
      secondary: WengoColors.navy,
      surface: WengoColors.cream,
      onPrimary: Colors.white,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: WengoColors.ink,
      displayColor: WengoColors.navy,
    ),
  );
}
