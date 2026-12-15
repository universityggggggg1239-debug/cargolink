import 'cargo_item.dart';
import 'enums.dart';

class Place {
  const Place({required this.address, this.lat, this.lng});

  final String address;
  final double? lat;
  final double? lng;

  Map<String, dynamic> toMap() => {'address': address, 'lat': lat, 'lng': lng};

  factory Place.fromMap(Map<String, dynamic>? m) => Place(
        address: (m?['address'] ?? '') as String,
        lat: (m?['lat'] as num?)?.toDouble(),
        lng: (m?['lng'] as num?)?.toDouble(),
      );
}

/// A shipment request. Stored in Firestore `bookings/{id}`.
class Booking {
  const Booking({
    required this.id,
    required this.code,
    required this.customerId,
    required this.customerName,
    required this.routeType,
    required this.pickup,
    required this.drop,
    required this.distanceKm,
    required this.items,
    required this.mode,
    required this.priceSaver,
    required this.priceExpress,
    required this.status,
    required this.createdAt,
    required this.qrToken,
    this.suggestedVehicle,
    this.suggestedHelpers = 0,
    this.overloadWarning = false,
    this.finalPrice,
    this.driverId,
    this.driverName,
    this.helperIds = const [],
    this.helperNames = const [],
    this.saverGroupId,
    this.pickupScannedAt,
    this.deliveryScannedAt,
    this.approvedAt,
    this.assignedAt,
    this.cancelledAt,
  });

  final String id;

  /// Human-friendly code, e.g. "CL-1042".
  final String code;
  final String customerId;
  final String customerName;
  final RouteType routeType;
  final Place pickup;
  final Place drop;
  final double distanceKm;
  final List<CargoItem> items;
  final DeliveryMode mode;
  final double priceSaver;
  final double priceExpress;
  final BookingStatus status;
  final DateTime createdAt;

  /// Random secret encoded in the shipment QR code.
  final String qrToken;
  final VehicleType? suggestedVehicle;
  final int suggestedHelpers;
  final bool overloadWarning;
  final double? finalPrice;
  final String? driverId;

  /// Copied onto the booking so customers never need to read other users' profiles.
  final String? driverName;
  final List<String> helperIds;
  final List<String> helperNames;
  final String? saverGroupId;
  final DateTime? pickupScannedAt;
  final DateTime? deliveryScannedAt;

  /// Set by the admin when approving / assigning, and on cancel. Used by the status timeline.
  final DateTime? approvedAt;
  final DateTime? assignedAt;
  final DateTime? cancelledAt;

  /// Assigned, picked up or in transit.
  bool get isActive =>
      status == BookingStatus.assigned || status == BookingStatus.pickedUp || status == BookingStatus.inTransit;

  double get totalKg => items.fold<double>(0, (s, i) => s + i.totalWeightKg);
  double get totalVolumeM3 => items.fold<double>(0, (s, i) => s + i.volumeM3);

  /// Short name for lists: "Sofa set", "2 × Chair" or "Sofa set + 2 more".
  String get cargoSummary => items.isEmpty
      ? 'Cargo'
      : items.length == 1
          ? items.first.label
          : '${items.first.label} + ${items.length - 1} more';
  double get price => finalPrice ?? (mode == DeliveryMode.saver ? priceSaver : priceExpress);

  Booking copyWith({
    List<CargoItem>? items,
    BookingStatus? status,
    DeliveryMode? mode,
    double? finalPrice,
    String? driverId,
    String? driverName,
    List<String>? helperIds,
    List<String>? helperNames,
    String? saverGroupId,
    DateTime? pickupScannedAt,
    DateTime? deliveryScannedAt,
  }) =>
      Booking(
        id: id,
        code: code,
        customerId: customerId,
        customerName: customerName,
        routeType: routeType,
        pickup: pickup,
        drop: drop,
        distanceKm: distanceKm,
        items: items ?? this.items,
        mode: mode ?? this.mode,
        priceSaver: priceSaver,
        priceExpress: priceExpress,
        status: status ?? this.status,
        createdAt: createdAt,
        qrToken: qrToken,
        suggestedVehicle: suggestedVehicle,
        suggestedHelpers: suggestedHelpers,
        overloadWarning: overloadWarning,
        finalPrice: finalPrice ?? this.finalPrice,
        driverId: driverId ?? this.driverId,
        driverName: driverName ?? this.driverName,
        helperIds: helperIds ?? this.helperIds,
        helperNames: helperNames ?? this.helperNames,
        saverGroupId: saverGroupId ?? this.saverGroupId,
        pickupScannedAt: pickupScannedAt ?? this.pickupScannedAt,
        deliveryScannedAt: deliveryScannedAt ?? this.deliveryScannedAt,
        approvedAt: approvedAt,
        assignedAt: assignedAt,
        cancelledAt: cancelledAt,
      );

  Map<String, dynamic> toMap() => {
        'code': code,
        'customerId': customerId,
        'customerName': customerName,
        'routeType': routeType.name,
        'pickup': pickup.toMap(),
        'drop': drop.toMap(),
        'distanceKm': distanceKm,
        'items': items.map((i) => i.toMap()).toList(),
        'totalKg': totalKg,
        'totalVolumeM3': totalVolumeM3,
        'mode': mode.name,
        'priceSaver': priceSaver,
        'priceExpress': priceExpress,
        'finalPrice': finalPrice,
        'status': status.name,
        'createdAt': createdAt,
        'qrToken': qrToken,
        'suggestedVehicle': suggestedVehicle?.name,
        'suggestedHelpers': suggestedHelpers,
        'overloadWarning': overloadWarning,
        'driverId': driverId,
        'driverName': driverName,
        'helperIds': helperIds,
        'helperNames': helperNames,
        'saverGroupId': saverGroupId,
        'pickupScannedAt': pickupScannedAt,
        'deliveryScannedAt': deliveryScannedAt,
        'approvedAt': approvedAt,
        'assignedAt': assignedAt,
        'cancelledAt': cancelledAt,
      };

  factory Booking.fromMap(String id, Map<String, dynamic> m) => Booking(
        id: id,
        code: (m['code'] ?? '') as String,
        customerId: (m['customerId'] ?? '') as String,
        customerName: (m['customerName'] ?? '') as String,
        routeType: enumByName(RouteType.values, m['routeType'] as String?, RouteType.intraCity),
        pickup: Place.fromMap((m['pickup'] as Map?)?.cast<String, dynamic>()),
        drop: Place.fromMap((m['drop'] as Map?)?.cast<String, dynamic>()),
        distanceKm: (m['distanceKm'] as num?)?.toDouble() ?? 0,
        items: [
          for (final i in (m['items'] as List? ?? const [])) CargoItem.fromMap((i as Map).cast<String, dynamic>()),
        ],
        mode: enumByName(DeliveryMode.values, m['mode'] as String?, DeliveryMode.express),
        priceSaver: (m['priceSaver'] as num?)?.toDouble() ?? 0,
        priceExpress: (m['priceExpress'] as num?)?.toDouble() ?? 0,
        finalPrice: (m['finalPrice'] as num?)?.toDouble(),
        status: enumByName(BookingStatus.values, m['status'] as String?, BookingStatus.pending),
        createdAt: toDateTime(m['createdAt']) ?? DateTime.now(),
        qrToken: (m['qrToken'] ?? '') as String,
        suggestedVehicle: m['suggestedVehicle'] == null
            ? null
            : enumByName(VehicleType.values, m['suggestedVehicle'] as String?, VehicleType.loaderRickshaw),
        suggestedHelpers: (m['suggestedHelpers'] as num?)?.toInt() ?? 0,
        overloadWarning: (m['overloadWarning'] ?? false) as bool,
        driverId: m['driverId'] as String?,
        driverName: m['driverName'] as String?,
        helperIds: [for (final h in (m['helperIds'] as List? ?? const [])) h as String],
        helperNames: [for (final h in (m['helperNames'] as List? ?? const [])) h as String],
        saverGroupId: m['saverGroupId'] as String?,
        pickupScannedAt: toDateTime(m['pickupScannedAt']),
        deliveryScannedAt: toDateTime(m['deliveryScannedAt']),
        approvedAt: toDateTime(m['approvedAt']),
        assignedAt: toDateTime(m['assignedAt']),
        cancelledAt: toDateTime(m['cancelledAt']),
      );
}

/// Converts a Firestore `Timestamp`, a `DateTime` or epoch milliseconds to a [DateTime].
/// Kept free of the cloud_firestore dependency so this package stays pure.
DateTime? toDateTime(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  try {
    return (v as dynamic).toDate() as DateTime; // Firestore Timestamp
  } catch (_) {
    return null;
  }
}
