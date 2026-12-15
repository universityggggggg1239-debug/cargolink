import 'booking.dart';
import 'enums.dart';

/// Live position of a driver or helper on a job. Stored in Firestore `locations/{uid}`.
class DriverLocation {
  const DriverLocation({
    required this.uid,
    required this.name,
    required this.role,
    required this.lat,
    required this.lng,
    required this.updatedAt,
    this.heading,
    this.speedKmh,
    this.vehicleType,
    this.bookingId,
    this.bookingCode,
    this.bookingIds = const [],
    this.customerIds = const [],
  });

  final String uid;
  final String name;
  final UserRole role;
  final double lat;
  final double lng;
  final DateTime updatedAt;
  final double? heading;
  final double? speedKmh;
  final VehicleType? vehicleType;

  /// The job being driven now.
  final String? bookingId;
  final String? bookingCode;

  /// Every active job in the vehicle (several in a Saver run).
  final List<String> bookingIds;

  /// Customers of [bookingIds]. Only they (and the admin) may read this location.
  final List<String> customerIds;

  /// True if this vehicle is carrying [bookingId].
  bool carries(String id) => bookingId == id || bookingIds.contains(id);

  /// Not updated for a while (phone off, app closed or no signal).
  bool isStale([DateTime? now]) => (now ?? DateTime.now()).difference(updatedAt).inMinutes >= 10;

  Map<String, dynamic> toMap() => {
        'name': name,
        'role': role.name,
        'lat': lat,
        'lng': lng,
        'updatedAt': updatedAt,
        'heading': heading,
        'speedKmh': speedKmh,
        'vehicleType': vehicleType?.name,
        'bookingId': bookingId,
        'bookingCode': bookingCode,
        'bookingIds': bookingIds,
        'customerIds': customerIds,
      };

  factory DriverLocation.fromMap(String uid, Map<String, dynamic> m) => DriverLocation(
        uid: uid,
        name: (m['name'] ?? '') as String,
        role: enumByName(UserRole.values, m['role'] as String?, UserRole.driver),
        lat: (m['lat'] as num?)?.toDouble() ?? 0,
        lng: (m['lng'] as num?)?.toDouble() ?? 0,
        updatedAt: toDateTime(m['updatedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        heading: (m['heading'] as num?)?.toDouble(),
        speedKmh: (m['speedKmh'] as num?)?.toDouble(),
        vehicleType: m['vehicleType'] == null
            ? null
            : enumByName(VehicleType.values, m['vehicleType'] as String?, VehicleType.loaderRickshaw),
        bookingId: m['bookingId'] as String?,
        bookingCode: m['bookingCode'] as String?,
        bookingIds: [for (final b in (m['bookingIds'] as List? ?? const [])) b as String],
        customerIds: [for (final c in (m['customerIds'] as List? ?? const [])) c as String],
      );
}
