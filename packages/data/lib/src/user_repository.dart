import 'package:cargolink_core/cargolink_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `users/{uid}`.
class UserRepository {
  UserRepository._();
  static final instance = UserRepository._();

  CollectionReference<Map<String, dynamic>> get _users => FirebaseFirestore.instance.collection('users');

  /// The profile of [uid], or null if it has not been created yet.
  Stream<AppUser?> watch(String uid) => _users.doc(uid).snapshots().map(
        (s) => s.exists ? AppUser.fromMap(s.id, s.data()!) : null,
      );

  Future<AppUser?> get(String uid) async {
    final s = await _users.doc(uid).get();
    return s.exists ? AppUser.fromMap(s.id, s.data()!) : null;
  }

  Future<void> createProfile(AppUser user) => _users.doc(user.uid).set(user.toMap());

  /// Drivers and helpers (admin only).
  Stream<List<AppUser>> watchStaff() => _users
      .where('role', whereIn: [UserRole.driver.name, UserRole.helper.name])
      .snapshots()
      .map((q) => [for (final d in q.docs) AppUser.fromMap(d.id, d.data())]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  /// Customers (admin only), sorted by name.
  Stream<List<AppUser>> watchCustomers() => _users
      .where('role', isEqualTo: UserRole.customer.name)
      .snapshots()
      .map((q) => [for (final d in q.docs) AppUser.fromMap(d.id, d.data())]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  /// Admin only.
  Future<void> setVerified(String uid, bool verified) => _users.doc(uid).update({'verified': verified});
}
