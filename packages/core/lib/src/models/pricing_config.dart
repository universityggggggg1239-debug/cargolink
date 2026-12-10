import 'enums.dart';

/// Capacity and rates of one vehicle type. Stored in Firestore `config/pricing`
/// so the admin can change rates from the dashboard's Pricing page.
class VehicleRate {
  const VehicleRate({
    required this.type,
    required this.maxKg,
    required this.maxVolumeM3,
    required this.baseFare,
    required this.perKm,
  });

  final VehicleType type;
  final double maxKg;
  final double maxVolumeM3;
  final double baseFare; // PKR
  final double perKm; // PKR per km

  VehicleRate copyWith({double? maxKg, double? maxVolumeM3, double? baseFare, double? perKm}) => VehicleRate(
        type: type,
        maxKg: maxKg ?? this.maxKg,
        maxVolumeM3: maxVolumeM3 ?? this.maxVolumeM3,
        baseFare: baseFare ?? this.baseFare,
        perKm: perKm ?? this.perKm,
      );

  Map<String, dynamic> toMap() => {
        'maxKg': maxKg,
        'maxVolumeM3': maxVolumeM3,
        'baseFare': baseFare,
        'perKm': perKm,
      };

  factory VehicleRate.fromMap(VehicleType type, Map<String, dynamic> m, VehicleRate fallback) => VehicleRate(
        type: type,
        maxKg: (m['maxKg'] as num?)?.toDouble() ?? fallback.maxKg,
        maxVolumeM3: (m['maxVolumeM3'] as num?)?.toDouble() ?? fallback.maxVolumeM3,
        baseFare: (m['baseFare'] as num?)?.toDouble() ?? fallback.baseFare,
        perKm: (m['perKm'] as num?)?.toDouble() ?? fallback.perKm,
      );
}

class PricingConfig {
  const PricingConfig({
    required this.vehicles,
    this.perKg = 10,
    this.helperFee = 800,
    this.interCityMultiplier = 1.15,
    this.saverFloor = 0.45,
    this.minFare = 500,
    this.volumetricDivisor = 5000,
    this.roundTo = 50,
  });

  /// Ordered smallest → largest.
  final List<VehicleRate> vehicles;

  /// PKR per chargeable kg.
  final double perKg;

  /// PKR per helper.
  final double helperFee;

  /// Applied to the whole fare for inter-city trips.
  final double interCityMultiplier;

  /// Saver price = express × (saverFloor + (1 − saverFloor) × share of vehicle used).
  final double saverFloor;

  final double minFare;

  /// Volumetric weight (kg) = volume in cm³ / divisor. 5000 is the courier-industry standard.
  final double volumetricDivisor;

  /// Prices are rounded to the nearest multiple of this.
  final double roundTo;

  static const PricingConfig defaults = PricingConfig(vehicles: [
    VehicleRate(type: VehicleType.bike, maxKg: 30, maxVolumeM3: 0.12, baseFare: 300, perKm: 25),
    VehicleRate(type: VehicleType.loaderRickshaw, maxKg: 500, maxVolumeM3: 2.5, baseFare: 2000, perKm: 80),
    VehicleRate(type: VehicleType.suzukiPickup, maxKg: 800, maxVolumeM3: 4.5, baseFare: 3000, perKm: 100),
    VehicleRate(type: VehicleType.shehzore, maxKg: 1500, maxVolumeM3: 9, baseFare: 4500, perKm: 130),
    VehicleRate(type: VehicleType.mazda, maxKg: 3000, maxVolumeM3: 18, baseFare: 7000, perKm: 170),
  ]);

  VehicleRate rateFor(VehicleType type) => vehicles.firstWhere((v) => v.type == type);

  PricingConfig copyWith({
    List<VehicleRate>? vehicles,
    double? perKg,
    double? helperFee,
    double? interCityMultiplier,
    double? saverFloor,
    double? minFare,
  }) =>
      PricingConfig(
        vehicles: vehicles ?? this.vehicles,
        perKg: perKg ?? this.perKg,
        helperFee: helperFee ?? this.helperFee,
        interCityMultiplier: interCityMultiplier ?? this.interCityMultiplier,
        saverFloor: saverFloor ?? this.saverFloor,
        minFare: minFare ?? this.minFare,
        volumetricDivisor: volumetricDivisor,
        roundTo: roundTo,
      );

  Map<String, dynamic> toMap() => {
        'vehicles': {for (final v in vehicles) v.type.name: v.toMap()},
        'perKg': perKg,
        'helperFee': helperFee,
        'interCityMultiplier': interCityMultiplier,
        'saverFloor': saverFloor,
        'minFare': minFare,
        'volumetricDivisor': volumetricDivisor,
        'roundTo': roundTo,
      };

  factory PricingConfig.fromMap(Map<String, dynamic>? m) {
    if (m == null) return defaults;
    final d = defaults;
    final vm = (m['vehicles'] as Map?)?.cast<String, dynamic>() ?? const {};
    return PricingConfig(
      vehicles: [
        for (final v in d.vehicles)
          VehicleRate.fromMap(v.type, (vm[v.type.name] as Map?)?.cast<String, dynamic>() ?? const {}, v),
      ],
      perKg: (m['perKg'] as num?)?.toDouble() ?? d.perKg,
      helperFee: (m['helperFee'] as num?)?.toDouble() ?? d.helperFee,
      interCityMultiplier: (m['interCityMultiplier'] as num?)?.toDouble() ?? d.interCityMultiplier,
      saverFloor: (m['saverFloor'] as num?)?.toDouble() ?? d.saverFloor,
      minFare: (m['minFare'] as num?)?.toDouble() ?? d.minFare,
      volumetricDivisor: (m['volumetricDivisor'] as num?)?.toDouble() ?? d.volumetricDivisor,
      roundTo: (m['roundTo'] as num?)?.toDouble() ?? d.roundTo,
    );
  }
}
