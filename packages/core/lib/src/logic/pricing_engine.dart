import 'dart:math' as math;

import '../models/cargo_item.dart';
import '../models/enums.dart';
import '../models/pricing_config.dart';
import 'helper_rules.dart';
import 'vehicle_selector.dart';

class PriceQuote {
  const PriceQuote({
    required this.vehicle,
    required this.overloaded,
    required this.helpers,
    required this.actualKg,
    required this.volumeM3,
    required this.chargeableKg,
    required this.vehicleShare,
    required this.expressPrice,
    required this.saverPrice,
  });

  final VehicleRate vehicle;
  final bool overloaded;
  final int helpers;
  final double actualKg;
  final double volumeM3;

  /// max(real weight, volumetric weight).
  final double chargeableKg;

  /// Share of the vehicle the load uses (0–1), by weight or volume, whichever is bigger.
  final double vehicleShare;
  final double expressPrice;
  final double saverPrice;

  double priceFor(DeliveryMode mode) => mode == DeliveryMode.saver ? saverPrice : expressPrice;
}

/// The price formula from the proposal: based on cargo size, weight and distance.
///
///   chargeableKg = max(realKg, volumeCm3 / 5000)
///   express      = (baseFare + km × perKm + chargeableKg × perKg + helpers × helperFee) × interCity?
///   saver        = express × (saverFloor + (1 − saverFloor) × vehicleShare)
class PricingEngine {
  PricingEngine._();

  static PriceQuote quote({
    required List<CargoItem> items,
    required double distanceKm,
    required RouteType routeType,
    PricingConfig config = PricingConfig.defaults,
    int? helpersOverride,
  }) {
    final actualKg = items.fold<double>(0, (s, i) => s + i.totalWeightKg);
    final volumeCm3 = items.fold<double>(0, (s, i) => s + i.volumeCm3);
    final volumeM3 = volumeCm3 / 1000000;
    final volumetricKg = volumeCm3 / config.volumetricDivisor;
    final chargeableKg = math.max(actualKg, volumetricKg);

    final choice = VehicleSelector.pick(config, actualKg, volumeM3);
    final v = choice.rate;
    final helpers = helpersOverride ?? HelperRules.suggest(actualKg);

    var express = v.baseFare + distanceKm * v.perKm + chargeableKg * config.perKg + helpers * config.helperFee;
    if (routeType == RouteType.interCity) express *= config.interCityMultiplier;
    express = math.max(express, config.minFare);

    final share = math.min(1.0, math.max(actualKg / v.maxKg, volumeM3 / v.maxVolumeM3));
    var saver = express * (config.saverFloor + (1 - config.saverFloor) * share);
    saver = math.max(saver, config.minFare);

    return PriceQuote(
      vehicle: v,
      overloaded: choice.overloaded,
      helpers: helpers,
      actualKg: actualKg,
      volumeM3: volumeM3,
      chargeableKg: chargeableKg,
      vehicleShare: share,
      expressPrice: _round(express, config.roundTo),
      saverPrice: _round(saver, config.roundTo),
    );
  }

  static double _round(double value, double step) => step <= 0 ? value : (value / step).round() * step;
}
