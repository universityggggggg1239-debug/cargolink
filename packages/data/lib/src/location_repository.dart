import 'package:cargolink_core/cargolink_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `locations/{uid}`: live position of drivers and helpers on a job.
class LocationRepository {
  LocationRepository._();
  static final instance = LocationRepository._();

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('locations');

  /// One driver's position (customer tracking). Emits null when they are not sharing.
  Stream<DriverLocation?> watch(String uid) =>
      _col.doc(uid).snapshots().map((s) => s.exists ? DriverLocation.fromMap(s.id, s.data()!) : null);

  /// Everyone sharing a location (admin live map).
  Stream<List<DriverLocation>> watchAll() =>
      _col.snapshots().map((q) => [for (final d in q.docs) DriverLocation.fromMap(d.id, d.data())]);

  /// Driver / helper writes their own position.
  Future<void> update(DriverLocation loc) =>
      _col.doc(loc.uid).set(loc.toMap()..['updatedAt'] = FieldValue.serverTimestamp());

  /// Stop sharing (going offline or no active job).
  Future<void> clear(String uid) => _col.doc(uid).delete();
}
