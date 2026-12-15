import '../models/booking.dart';
import '../models/enums.dart';
import 'qr_payload.dart';

/// What a successful scan does to the booking.
enum ScanStep {
  /// Assigned → picked up (scan at the customer's door).
  pickup,

  /// In transit → delivered (scan at the drop-off).
  delivery,
}

/// Outcome of checking a scanned QR code (or a typed pickup code) against the driver's jobs.
class QrCheckResult {
  const QrCheckResult._(this.booking, this.step, this.error);

  const QrCheckResult.ok(Booking booking, ScanStep step) : this._(booking, step, null);
  const QrCheckResult.fail(String error, [Booking? booking]) : this._(booking, null, error);

  final Booking? booking;
  final ScanStep? step;

  /// Plain-language reason shown to the driver when the scan is refused.
  final String? error;

  bool get ok => error == null;
}

/// Checks that a scan is for one of this driver's jobs, carries the right secret token,
/// and comes at the right moment (pickup or delivery). Pure Dart, unit-tested.
class QrCheck {
  QrCheck._();

  /// Short code shown under the customer's QR, for when the camera cannot read it.
  static String shortCode(Booking b) => b.qrToken.length < 6 ? b.qrToken : b.qrToken.substring(0, 6);

  /// Checks a raw QR string.
  ///
  /// [jobs] are the bookings assigned to [driverId]. When [expected] is given (scan started from
  /// a job screen), the code must belong to that booking.
  static QrCheckResult checkQr(String raw, {required List<Booking> jobs, required String driverId, Booking? expected}) {
    final payload = QrPayload.decode(raw);
    if (payload == null) return const QrCheckResult.fail('This is not a CargoLink shipment QR code.');
    final b = jobs.where((j) => j.id == payload.bookingId).firstOrNull;
    if (b == null) return const QrCheckResult.fail('This shipment is not assigned to you.');
    if (b.qrToken.isEmpty || b.qrToken != payload.token) {
      return QrCheckResult.fail('The QR code does not match ${b.code}. Ask the customer to open it again.', b);
    }
    return _checkJob(b, driverId: driverId, expected: expected);
  }

  /// Checks a typed short code for [job] (camera fallback).
  static QrCheckResult checkShortCode(String code, {required Booking job, required String driverId}) {
    if (code.trim().isEmpty || code.trim() != shortCode(job)) {
      return QrCheckResult.fail('Wrong code for ${job.code}. Check the code under the customer\'s QR.', job);
    }
    return _checkJob(job, driverId: driverId, expected: job);
  }

  static QrCheckResult _checkJob(Booking b, {required String driverId, Booking? expected}) {
    if (expected != null && expected.id != b.id) {
      return QrCheckResult.fail(
          'This QR code is for ${b.code}, not ${expected.code}. '
          'Check you have the right customer\'s goods.',
          b);
    }
    if (b.driverId != driverId) return QrCheckResult.fail('${b.code} is assigned to another driver.', b);
    return switch (b.status) {
      BookingStatus.assigned => QrCheckResult.ok(b, ScanStep.pickup),
      BookingStatus.inTransit => QrCheckResult.ok(b, ScanStep.delivery),
      BookingStatus.pickedUp => QrCheckResult.fail('${b.code} is already picked up. Tap "Start trip" first.', b),
      BookingStatus.delivered => QrCheckResult.fail('${b.code} was already delivered.', b),
      _ => QrCheckResult.fail('${b.code} is not ready for scanning (${b.status.label}).', b),
    };
  }
}
