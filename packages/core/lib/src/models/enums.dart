import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum UserRole { customer, driver, helper, admin }

enum RouteType {
  intraCity('Intra-city'),
  interCity('Inter-city');

  const RouteType(this.label);
  final String label;
}

enum DeliveryMode {
  saver('Saver', 'Shared vehicle · 24–48 h'),
  express('Express', 'Whole vehicle · same day');

  const DeliveryMode(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

/// Vehicles commonly used for cargo in Pakistan, smallest first.
enum VehicleType {
  bike('Cargo Bike'),
  loaderRickshaw('Loader Rickshaw'),
  suzukiPickup('Suzuki Pickup'),
  shehzore('Shehzore'),
  mazda('Mazda Truck');

  const VehicleType(this.label);
  final String label;
}

enum BookingStatus {
  pending('Pending', AppColors.pendingText, AppColors.pendingTint),
  approved('Approved', AppColors.successText, AppColors.successTint),
  assigned('Assigned', AppColors.infoText, AppColors.infoTint),
  pickedUp('Picked up', AppColors.infoText, AppColors.infoTint),
  inTransit('In transit', AppColors.infoText, AppColors.infoTint),
  delivered('Delivered', AppColors.successText, AppColors.successTint),
  rejected('Rejected', AppColors.dangerText, AppColors.dangerTint),
  cancelled('Cancelled', AppColors.textSecondary, AppColors.inputFill);

  const BookingStatus(this.label, this.textColor, this.tint);
  final String label;
  final Color textColor;
  final Color tint;
}

/// The six chat languages from the proposal.
enum ChatLanguage {
  english('en', 'English', 'en-US'),
  urdu('ur', 'اردو', 'ur-PK'),
  punjabi('pa', 'ਪੰਜਾਬੀ / پنجابی', 'pa-IN'),
  arabic('ar', 'العربية', 'ar-SA'),
  french('fr', 'Français', 'fr-FR'),
  chinese('zh', '中文', 'zh-CN');

  const ChatLanguage(this.code, this.nativeName, this.speechLocale);
  final String code;
  final String nativeName;

  /// Locale id passed to speech_to_text for voice notes.
  final String speechLocale;

  static ChatLanguage fromCode(String? code) =>
      ChatLanguage.values.firstWhere((l) => l.code == code, orElse: () => ChatLanguage.english);
}

T enumByName<T extends Enum>(List<T> values, String? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}
