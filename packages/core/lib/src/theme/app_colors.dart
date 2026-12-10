import 'package:flutter/material.dart';

/// Colours taken from the CargoLink UI mockup.
class AppColors {
  AppColors._();

  // Brand
  static const navy = Color(0xFF0F2340); // headers, sidebar, price card
  static const navyLight = Color(0xFF1C3457); // logo tile, selected sidebar item
  static const orange = Color(0xFFFF8A00); // primary buttons, links, badges
  static const orangeTint = Color(0xFFFFF5E8); // selected delivery mode fill

  // Surfaces
  static const background = Color(0xFFF2F3F5);
  static const surface = Colors.white;
  static const inputFill = Color(0xFFF3F5F8);
  static const border = Color(0xFFE1E5EB);

  // Text
  static const textPrimary = Color(0xFF1A1F2B);
  static const textSecondary = Color(0xFF6B7280);
  static const hint = Color(0xFF9AA3AF);

  // Status chips
  static const pendingText = Color(0xFFE07B00);
  static const pendingTint = Color(0xFFFFEBD2);
  static const successText = Color(0xFF1E7B45);
  static const successTint = Color(0xFFDDF3E4);
  static const dangerText = Color(0xFFB42318);
  static const dangerTint = Color(0xFFFDE2E1);
  static const infoText = Color(0xFF1D4ED8);
  static const infoTint = Color(0xFFE0E9FF);
}
