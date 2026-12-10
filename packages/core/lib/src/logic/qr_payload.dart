import 'dart:math';

/// The text inside a shipment's QR code: `cargolink:<bookingId>:<token>`.
///
/// The token is a random secret saved on the booking. When the driver scans,
/// the app loads the booking and checks the token, the assigned driver and the
/// status before it marks pickup or delivery.
class QrPayload {
  const QrPayload(this.bookingId, this.token);

  static const _prefix = 'cargolink';

  final String bookingId;
  final String token;

  String encode() => '$_prefix:$bookingId:$token';

  /// Returns null if [raw] is not a CargoLink QR code.
  static QrPayload? decode(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 3 || parts[0] != _prefix) return null;
    if (parts[1].isEmpty || parts[2].isEmpty) return null;
    return QrPayload(parts[1], parts[2]);
  }

  /// 24-character random token from a secure random source.
  static String newToken() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
    final r = Random.secure();
    return List.generate(24, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
