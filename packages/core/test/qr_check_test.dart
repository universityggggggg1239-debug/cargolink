import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

Booking _job(String id, BookingStatus status, {String driverId = 'd1', String token = 'ABCDEFGHJKLMNPQRSTUVWXYZ'}) =>
    Booking(
      id: id,
      code: 'CL-$id',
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
      createdAt: DateTime(2026, 12, 1),
      qrToken: token,
      driverId: driverId,
    );

void main() {
  final assigned = _job('1001', BookingStatus.assigned);
  final inTransit = _job('1002', BookingStatus.inTransit, token: 'zzzzzzzzzzzzzzzzzzzzzzzz');
  final jobs = [assigned, inTransit];
  String qr(Booking b) => QrPayload(b.id, b.qrToken).encode();

  group('QrCheck.checkQr', () {
    test('assigned job scans as pickup', () {
      final r = QrCheck.checkQr(qr(assigned), jobs: jobs, driverId: 'd1');
      expect(r.ok, isTrue);
      expect(r.step, ScanStep.pickup);
      expect(r.booking!.id, '1001');
    });

    test('in-transit job scans as delivery', () {
      final r = QrCheck.checkQr(qr(inTransit), jobs: jobs, driverId: 'd1');
      expect(r.step, ScanStep.delivery);
    });

    test('foreign QR codes are refused', () {
      expect(QrCheck.checkQr('https://example.com', jobs: jobs, driverId: 'd1').ok, isFalse);
    });

    test('booking not in my jobs is refused', () {
      final r = QrCheck.checkQr('cargolink:9999:tok', jobs: jobs, driverId: 'd1');
      expect(r.error, contains('not assigned to you'));
    });

    test('wrong token is refused', () {
      final r = QrCheck.checkQr('cargolink:1001:WRONG', jobs: jobs, driverId: 'd1');
      expect(r.error, contains('does not match'));
    });

    test('scanning another customer\'s goods from a job screen is refused', () {
      final r = QrCheck.checkQr(qr(inTransit), jobs: jobs, driverId: 'd1', expected: assigned);
      expect(r.error, contains('not CL-1001'));
    });

    test('job of another driver is refused', () {
      final other = _job('1003', BookingStatus.assigned, driverId: 'd2');
      final r = QrCheck.checkQr(qr(other), jobs: [other], driverId: 'd1');
      expect(r.error, contains('another driver'));
    });

    test('picked-up and delivered jobs cannot be scanned again', () {
      final picked = _job('1004', BookingStatus.pickedUp);
      final done = _job('1005', BookingStatus.delivered);
      expect(QrCheck.checkQr(qr(picked), jobs: [picked], driverId: 'd1').error, contains('Start trip'));
      expect(QrCheck.checkQr(qr(done), jobs: [done], driverId: 'd1').error, contains('already delivered'));
    });
  });

  group('QrCheck.checkShortCode', () {
    test('first six characters of the token', () {
      expect(QrCheck.shortCode(assigned), 'ABCDEF');
      expect(QrCheck.checkShortCode(' ABCDEF ', job: assigned, driverId: 'd1').step, ScanStep.pickup);
      expect(QrCheck.checkShortCode('ABCDEX', job: assigned, driverId: 'd1').ok, isFalse);
      expect(QrCheck.checkShortCode('', job: assigned, driverId: 'd1').ok, isFalse);
    });
  });
}
