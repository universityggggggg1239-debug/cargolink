import '../models/pricing_config.dart';

class VehicleChoice {
  const VehicleChoice(this.rate, {required this.overloaded});

  final VehicleRate rate;

  /// True when even the largest vehicle cannot carry the load.
  final bool overloaded;
}

class VehicleSelector {
  VehicleSelector._();

  static bool fits(VehicleRate v, double kg, double volumeM3) => kg <= v.maxKg && volumeM3 <= v.maxVolumeM3;

  /// Picks the smallest vehicle that can carry [kg] and [volumeM3].
  /// If none can, returns the largest one with `overloaded = true`.
  static VehicleChoice pick(PricingConfig config, double kg, double volumeM3) {
    for (final v in config.vehicles) {
      if (fits(v, kg, volumeM3)) return VehicleChoice(v, overloaded: false);
    }
    return VehicleChoice(config.vehicles.last, overloaded: true);
  }
}
