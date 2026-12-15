import 'booking.dart';
import 'enums.dart';

/// Several Saver bookings sharing one vehicle and driver. Stored in Firestore `saverGroups/{id}`.
/// Each booking keeps its own QR code, so every customer's goods are checked separately.
class SaverGroup {
  const SaverGroup({
    required this.id,
    required this.code,
    required this.vehicleType,
    required this.driverId,
    required this.driverName,
    required this.bookingIds,
    required this.bookingCodes,
    required this.totalKg,
    required this.totalM3,
    required this.createdAt,
    this.helperIds = const [],
    this.helperNames = const [],
  });

  final String id;

  /// Short label, e.g. "SG-4821".
  final String code;
  final VehicleType vehicleType;
  final String driverId;
  final String driverName;
  final List<String> helperIds;
  final List<String> helperNames;
  final List<String> bookingIds;
  final List<String> bookingCodes;
  final double totalKg;
  final double totalM3;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
        'code': code,
        'vehicleType': vehicleType.name,
        'driverId': driverId,
        'driverName': driverName,
        'helperIds': helperIds,
        'helperNames': helperNames,
        'bookingIds': bookingIds,
        'bookingCodes': bookingCodes,
        'totalKg': totalKg,
        'totalM3': totalM3,
        'createdAt': createdAt,
      };

  factory SaverGroup.fromMap(String id, Map<String, dynamic> m) => SaverGroup(
        id: id,
        code: (m['code'] ?? '') as String,
        vehicleType: enumByName(VehicleType.values, m['vehicleType'] as String?, VehicleType.suzukiPickup),
        driverId: (m['driverId'] ?? '') as String,
        driverName: (m['driverName'] ?? '') as String,
        helperIds: [for (final h in (m['helperIds'] as List? ?? const [])) h as String],
        helperNames: [for (final h in (m['helperNames'] as List? ?? const [])) h as String],
        bookingIds: [for (final b in (m['bookingIds'] as List? ?? const [])) b as String],
        bookingCodes: [for (final b in (m['bookingCodes'] as List? ?? const [])) b as String],
        totalKg: (m['totalKg'] as num?)?.toDouble() ?? 0,
        totalM3: (m['totalM3'] as num?)?.toDouble() ?? 0,
        createdAt: toDateTime(m['createdAt']) ?? DateTime.now(),
      );
}
