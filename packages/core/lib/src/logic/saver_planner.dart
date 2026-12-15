import 'dart:math' as math;

import '../models/booking.dart';
import '../models/enums.dart';
import '../models/pricing_config.dart';

/// How full a vehicle would be with a set of Saver bookings.
class SaverLoad {
  const SaverLoad({required this.vehicle, required this.kg, required this.m3, required this.helpers});

  final VehicleRate vehicle;
  final double kg;
  final double m3;

  /// Helpers the group needs: as many as the heaviest single booking needs.
  final int helpers;

  double get kgShare => vehicle.maxKg <= 0 ? 0 : kg / vehicle.maxKg;
  double get m3Share => vehicle.maxVolumeM3 <= 0 ? 0 : m3 / vehicle.maxVolumeM3;

  /// The fuller of weight and volume (0–1+).
  double get share => math.max(kgShare, m3Share);
  bool get fits => kgShare <= 1 && m3Share <= 1;
}

/// Rules for putting several Saver bookings in one vehicle. Pure Dart, unit-tested.
class SaverPlanner {
  SaverPlanner._();

  /// A booking can join a new Saver group: approved, Saver mode, not already grouped or assigned.
  static bool isGroupable(Booking b) =>
      b.mode == DeliveryMode.saver &&
      b.status == BookingStatus.approved &&
      b.saverGroupId == null &&
      b.driverId == null;

  static SaverLoad load(VehicleRate vehicle, List<Booking> bookings) => SaverLoad(
        vehicle: vehicle,
        kg: bookings.fold<double>(0, (s, b) => s + b.totalKg),
        m3: bookings.fold<double>(0, (s, b) => s + b.totalVolumeM3),
        helpers: bookings.fold<int>(0, (m, b) => math.max(m, b.suggestedHelpers)),
      );

  /// Smallest vehicle that carries all [bookings], or the largest if none can.
  static VehicleRate smallestFitting(PricingConfig config, List<Booking> bookings) {
    for (final v in config.vehicles) {
      if (load(v, bookings).fits) return v;
    }
    return config.vehicles.last;
  }

  /// "SG-4821" style label from a timestamp.
  static String newCode(DateTime now) => 'SG-${(now.millisecondsSinceEpoch ~/ 1000) % 9000 + 1000}';
}
