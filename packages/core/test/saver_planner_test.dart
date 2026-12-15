import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

Booking _b(String id, double kg,
        {int helpers = 0,
        DeliveryMode mode = DeliveryMode.saver,
        BookingStatus status = BookingStatus.approved,
        String? group,
        String? driver}) =>
    Booking(
      id: id,
      code: 'CL-$id',
      customerId: 'c$id',
      customerName: 'C$id',
      routeType: RouteType.intraCity,
      pickup: const Place(address: 'A'),
      drop: const Place(address: 'B'),
      distanceKm: 10,
      // 50×50×50 cm = 0.125 m³ each
      items: [CargoItem(name: 'Box', lengthCm: 50, widthCm: 50, heightCm: 50, weightKg: kg)],
      mode: mode,
      priceSaver: 1000,
      priceExpress: 2000,
      status: status,
      createdAt: DateTime(2026, 12, 1),
      qrToken: 't',
      suggestedHelpers: helpers,
      saverGroupId: group,
      driverId: driver,
    );

void main() {
  const config = PricingConfig.defaults;
  final pickup = config.vehicles.firstWhere((v) => v.type == VehicleType.suzukiPickup);

  test('only approved, ungrouped, unassigned Saver bookings can be grouped', () {
    expect(SaverPlanner.isGroupable(_b('1', 50)), isTrue);
    expect(SaverPlanner.isGroupable(_b('2', 50, mode: DeliveryMode.express)), isFalse);
    expect(SaverPlanner.isGroupable(_b('3', 50, status: BookingStatus.pending)), isFalse);
    expect(SaverPlanner.isGroupable(_b('4', 50, group: 'g1')), isFalse);
    expect(SaverPlanner.isGroupable(_b('5', 50, driver: 'd1')), isFalse);
  });

  test('load adds weight and volume and takes the most helpers any booking needs', () {
    final l = SaverPlanner.load(pickup, [_b('1', 100, helpers: 1), _b('2', 200, helpers: 2)]);
    expect(l.kg, 300);
    expect(l.m3, closeTo(0.25, 1e-9));
    expect(l.helpers, 2);
    expect(l.kgShare, closeTo(300 / pickup.maxKg, 1e-9));
    expect(l.fits, isTrue);
  });

  test('overloaded vehicle does not fit', () {
    final heavy = [for (var i = 0; i < 10; i++) _b('$i', pickup.maxKg / 5)];
    expect(SaverPlanner.load(pickup, heavy).fits, isFalse);
  });

  test('smallest fitting vehicle grows with the load', () {
    final small = SaverPlanner.smallestFitting(config, [_b('1', 20)]);
    final big = SaverPlanner.smallestFitting(config, [for (var i = 0; i < 6; i++) _b('$i', 150)]);
    expect(config.vehicles.indexOf(big), greaterThan(config.vehicles.indexOf(small)));
  });

  test('group code looks like SG-1234', () {
    expect(SaverPlanner.newCode(DateTime(2026, 12, 10, 9, 30)), matches(RegExp(r'^SG-\d{4}$')));
  });

  test('SaverGroup round trip', () {
    final g = SaverGroup(
      id: 'g1',
      code: 'SG-1234',
      vehicleType: VehicleType.shehzore,
      driverId: 'd1',
      driverName: 'Ali',
      bookingIds: const ['b1', 'b2'],
      bookingCodes: const ['CL-1', 'CL-2'],
      totalKg: 300,
      totalM3: 0.25,
      createdAt: DateTime(2026, 12, 1),
      helperIds: const ['h1'],
      helperNames: const ['Bilal'],
    );
    final back = SaverGroup.fromMap('g1', g.toMap());
    expect(back.vehicleType, VehicleType.shehzore);
    expect(back.bookingIds, ['b1', 'b2']);
    expect(back.helperNames, ['Bilal']);
  });

  test('location lists every booking and customer in the vehicle', () {
    final loc = DriverLocation.fromMap('d1', {
      'name': 'Ali',
      'lat': 31.5,
      'lng': 74.3,
      'bookingId': 'b1',
      'bookingIds': ['b1', 'b2'],
      'customerIds': ['c1', 'c2'],
    });
    expect(loc.carries('b2'), isTrue);
    expect(loc.carries('b3'), isFalse);
    expect(loc.customerIds, ['c1', 'c2']);
  });
}
