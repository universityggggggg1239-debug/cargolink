import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Geo', () {
    test('Lahore to Faisalabad is about 130 km in a straight line', () {
      final km = Geo.haversineKm(31.5204, 74.3587, 31.4504, 73.1350);
      expect(km, inInclusiveRange(110, 125));
    });

    test('estimate needs both coordinates and adds the road factor', () {
      const a = Place(address: 'A', lat: 31.52, lng: 74.35);
      const b = Place(address: 'B', lat: 31.47, lng: 74.40);
      expect(Geo.estimate(a, const Place(address: 'no coords')), isNull);
      final e = Geo.estimate(a, b)!;
      expect(e.byRoad, isFalse);
      expect(e.km, closeTo(Geo.haversineKm(31.52, 74.35, 31.47, 74.40) * 1.3, 1e-9));
    });

    test('parses Nominatim results into short labels', () {
      final list = Geo.parseNominatim([
        {
          'lat': '31.5101',
          'lon': '74.3441',
          'display_name': 'Main Boulevard, Gulberg III, Lahore, Punjab, 54000, Pakistan',
          'address': {'road': 'Main Boulevard', 'suburb': 'Gulberg III', 'city': 'Lahore'},
        },
        {'lat': 'bad', 'lon': '74'},
        {'lat': '31.4', 'lon': '74.2', 'display_name': 'DHA Phase 5, Lahore, Punjab, Pakistan'},
      ]);
      expect(list.length, 2);
      expect(list[0].label, 'Main Boulevard, Lahore');
      expect(list[0].lat, 31.5101);
      expect(list[1].label, 'DHA Phase 5, Lahore, Punjab');
      expect(list[0].toPlace().lng, 74.3441);
    });

    test('parses OSRM distance in km', () {
      expect(
          Geo.parseOsrmKm({
            'code': 'Ok',
            'routes': [
              {'distance': 12345.0}
            ]
          }),
          closeTo(12.345, 1e-9));
      expect(Geo.parseOsrmKm({'code': 'NoRoute', 'routes': []}), isNull);
    });
  });

  test('DriverLocation round trip and staleness', () {
    final loc = DriverLocation(
      uid: 'd1',
      name: 'Ali',
      role: UserRole.driver,
      lat: 31.5,
      lng: 74.3,
      updatedAt: DateTime(2026, 12, 10, 12),
      bookingId: 'b1',
      bookingCode: 'CL-1001',
      vehicleType: VehicleType.shehzore,
    );
    final back = DriverLocation.fromMap('d1', loc.toMap());
    expect(back.lat, 31.5);
    expect(back.bookingCode, 'CL-1001');
    expect(back.vehicleType, VehicleType.shehzore);
    expect(back.isStale(DateTime(2026, 12, 10, 12, 5)), isFalse);
    expect(back.isStale(DateTime(2026, 12, 10, 12, 30)), isTrue);
  });
}
