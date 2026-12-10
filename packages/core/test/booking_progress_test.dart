import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

Booking _booking(BookingStatus status, {DateTime? approvedAt, DateTime? assignedAt}) => Booking(
      id: 'b1',
      code: 'CL-1001',
      customerId: 'c1',
      customerName: 'Hina',
      routeType: RouteType.intraCity,
      pickup: const Place(address: 'Gulberg'),
      drop: const Place(address: 'DHA'),
      distanceKm: 12,
      items: const [CargoItem(name: 'Sofa', lengthCm: 120, widthCm: 80, heightCm: 70, weightKg: 60)],
      mode: DeliveryMode.express,
      priceSaver: 3050,
      priceExpress: 5100,
      status: status,
      createdAt: DateTime(2026, 12, 1, 10),
      qrToken: 't',
      approvedAt: approvedAt,
      assignedAt: assignedAt,
    );

void main() {
  group('BookingProgress', () {
    test('pending: first step current, rest upcoming', () {
      final s = BookingProgress.steps(_booking(BookingStatus.pending));
      expect(s.map((e) => e.label), ['Requested', 'Approved', 'Assigned', 'Picked up', 'In transit', 'Delivered']);
      expect(s.first.state, ProgressState.current);
      expect(s.first.time, DateTime(2026, 12, 1, 10));
      expect(s.skip(1).every((e) => e.state == ProgressState.upcoming), isTrue);
    });

    test('picked up: earlier steps done, picked up current', () {
      final s = BookingProgress.steps(_booking(BookingStatus.pickedUp));
      expect(s.take(3).every((e) => e.state == ProgressState.done), isTrue);
      expect(s[3].state, ProgressState.current);
      expect(s[4].state, ProgressState.upcoming);
    });

    test('delivered: every step done', () {
      final s = BookingProgress.steps(_booking(BookingStatus.delivered));
      expect(s.every((e) => e.state == ProgressState.done), isTrue);
    });

    test('rejected right away: Requested then Rejected', () {
      final s = BookingProgress.steps(_booking(BookingStatus.rejected));
      expect(s.map((e) => e.label), ['Requested', 'Rejected']);
      expect(s.last.state, ProgressState.current);
    });

    test('cancelled after approval keeps the approved step', () {
      final s = BookingProgress.steps(
          _booking(BookingStatus.cancelled, approvedAt: DateTime(2026, 12, 1, 11)));
      expect(s.map((e) => e.label), ['Requested', 'Approved', 'Cancelled']);
      expect(s[1].time, DateTime(2026, 12, 1, 11));
    });

    test('fraction goes 0 → 1 through the flow', () {
      expect(BookingProgress.fraction(BookingStatus.pending), 0);
      expect(BookingProgress.fraction(BookingStatus.assigned), closeTo(0.4, 1e-9));
      expect(BookingProgress.fraction(BookingStatus.delivered), 1);
      expect(BookingProgress.fraction(BookingStatus.rejected), 0);
    });

    test('isActive covers assigned, picked up and in transit only', () {
      expect(_booking(BookingStatus.assigned).isActive, isTrue);
      expect(_booking(BookingStatus.inTransit).isActive, isTrue);
      expect(_booking(BookingStatus.approved).isActive, isFalse);
      expect(_booking(BookingStatus.delivered).isActive, isFalse);
    });
  });
}
