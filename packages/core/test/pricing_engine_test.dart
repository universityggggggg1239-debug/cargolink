import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sofa = CargoItem(name: 'Sofa set', lengthCm: 120, widthCm: 80, heightCm: 70, weightKg: 60);

  group('PricingEngine', () {
    test('mockup example: sofa, 12 km in Lahore', () {
      final q = PricingEngine.quote(items: [sofa], distanceKm: 12, routeType: RouteType.intraCity);

      expect(q.vehicle.type, VehicleType.loaderRickshaw);
      expect(q.overloaded, isFalse);
      expect(q.helpers, 1);
      // volumetric weight 672000 / 5000 = 134.4 kg > real 60 kg
      expect(q.chargeableKg, closeTo(134.4, 0.001));
      // 2000 + 12*80 + 134.4*10 + 1*800 = 5104 → 5100
      expect(q.expressPrice, 5100);
      // 5104 * (0.45 + 0.55 * 0.2688) = 3051 → 3050
      expect(q.saverPrice, 3050);
      expect(q.saverPrice, lessThan(q.expressPrice));
    });

    test('inter-city costs more than intra-city for the same trip', () {
      final intra = PricingEngine.quote(items: [sofa], distanceKm: 12, routeType: RouteType.intraCity);
      final inter = PricingEngine.quote(items: [sofa], distanceKm: 12, routeType: RouteType.interCity);
      expect(inter.expressPrice, greaterThan(intra.expressPrice));
    });

    test('small parcel goes on a bike with no helper', () {
      const box = CargoItem(name: 'Box', lengthCm: 40, widthCm: 30, heightCm: 30, weightKg: 8);
      final q = PricingEngine.quote(items: [box], distanceKm: 5, routeType: RouteType.intraCity);
      expect(q.vehicle.type, VehicleType.bike);
      expect(q.helpers, 0);
      expect(q.expressPrice, greaterThanOrEqualTo(PricingConfig.defaults.minFare));
    });

    test('load heavier than every vehicle sets overload warning', () {
      const machine = CargoItem(name: 'Generator', lengthCm: 200, widthCm: 150, heightCm: 150, weightKg: 5000);
      final q = PricingEngine.quote(items: [machine], distanceKm: 10, routeType: RouteType.intraCity);
      expect(q.overloaded, isTrue);
      expect(q.vehicle.type, VehicleType.mazda);
      expect(q.vehicleShare, 1.0);
    });

    test('admin can override helper count', () {
      final q = PricingEngine.quote(items: [sofa], distanceKm: 12, routeType: RouteType.intraCity, helpersOverride: 3);
      expect(q.helpers, 3);
    });

    test('quantity multiplies weight and volume', () {
      final two = sofa.copyWith(quantity: 2);
      expect(two.totalWeightKg, 120);
      expect(two.volumeM3, closeTo(1.344, 0.0001));
    });
  });

  group('HelperRules', () {
    test('thresholds', () {
      expect(HelperRules.suggest(10), 0);
      expect(HelperRules.suggest(40), 1);
      expect(HelperRules.suggest(150), 1);
      expect(HelperRules.suggest(151), 2);
      expect(HelperRules.suggest(400), 2);
      expect(HelperRules.suggest(401), 3);
    });
  });

  group('QrPayload', () {
    test('encode / decode round trip', () {
      final token = QrPayload.newToken();
      final decoded = QrPayload.decode(QrPayload('abc123', token).encode());
      expect(decoded?.bookingId, 'abc123');
      expect(decoded?.token, token);
    });

    test('rejects foreign QR codes', () {
      expect(QrPayload.decode('https://example.com'), isNull);
      expect(QrPayload.decode('cargolink::x'), isNull);
    });
  });

  group('PricingConfig', () {
    test('toMap / fromMap round trip', () {
      final c = PricingConfig.defaults.copyWith(perKg: 12, helperFee: 900);
      final back = PricingConfig.fromMap(c.toMap());
      expect(back.perKg, 12);
      expect(back.helperFee, 900);
      expect(back.rateFor(VehicleType.shehzore).maxKg, 1500);
    });
  });

  test('formatPkr', () {
    expect(formatPkr(5200), 'PKR 5,200');
    expect(formatPkr(1234567), 'PKR 1,234,567');
    expect(formatPkr(950), 'PKR 950');
  });
}
