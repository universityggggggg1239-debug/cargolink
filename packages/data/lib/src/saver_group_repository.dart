import 'package:cargolink_core/cargolink_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `saverGroups/{id}` (admin writes, staff and admin read).
class SaverGroupRepository {
  SaverGroupRepository._();
  static final instance = SaverGroupRepository._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('saverGroups');

  /// Newest first (admin).
  Stream<List<SaverGroup>> watchAll() => _col
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((q) => [for (final d in q.docs) SaverGroup.fromMap(d.id, d.data())]);

  /// Creates the group and assigns every booking in it to the same driver and helpers,
  /// all in one batch so a group is never half-assigned. Returns the group code.
  Future<String> create({
    required List<Booking> bookings,
    required VehicleType vehicleType,
    required AppUser driver,
    required List<AppUser> helpers,
  }) async {
    final ref = _col.doc();
    final code = SaverPlanner.newCode(DateTime.now());
    final helperIds = [for (final h in helpers) h.uid];
    final helperNames = [for (final h in helpers) h.name];
    final batch = _db.batch();
    batch.set(ref, {
      ...SaverGroup(
        id: ref.id,
        code: code,
        vehicleType: vehicleType,
        driverId: driver.uid,
        driverName: driver.name,
        helperIds: helperIds,
        helperNames: helperNames,
        bookingIds: [for (final b in bookings) b.id],
        bookingCodes: [for (final b in bookings) b.code],
        totalKg: bookings.fold<double>(0, (s, b) => s + b.totalKg),
        totalM3: bookings.fold<double>(0, (s, b) => s + b.totalVolumeM3),
        createdAt: DateTime.now(),
      ).toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final b in bookings) {
      batch.update(_db.collection('bookings').doc(b.id), {
        'status': BookingStatus.assigned.name,
        'saverGroupId': ref.id,
        'driverId': driver.uid,
        'driverName': driver.name,
        'helperIds': helperIds,
        'helperNames': helperNames,
        'assignedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    return code;
  }
}
