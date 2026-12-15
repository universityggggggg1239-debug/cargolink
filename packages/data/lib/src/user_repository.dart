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
  Stream<List<AppUser>> watchStaff() =>
      _users.where('role', whereIn: [UserRole.driver.name, UserRole.helper.name]).snapshots().map((q) => [
            for (final d in q.docs) AppUser.fromMap(d.id, d.data())
          ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  /// The user edits their own profile. Role and verification cannot be changed here
  /// (the Firestore rules refuse it).
  Future<void> updateProfile(String uid, {String? name, String? phone, ChatLanguage? language}) =>
      _users.doc(uid).update({
        if (name != null) 'name': name.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (language != null) 'language': language.code,
      });

  /// Driver / helper goes online or offline (shown on the admin's "Team on duty").
  Future<void> setOnline(String uid, bool online) => _users.doc(uid).update({'isOnline': online});

  /// Customers (admin only), sorted by name.
  Stream<List<AppUser>> watchCustomers() =>
      _users.where('role', isEqualTo: UserRole.customer.name).snapshots().map((q) => [
            for (final d in q.docs) AppUser.fromMap(d.id, d.data())
          ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  /// A driver or helper saves the link to their CNIC or licence photo.
  /// The rules refuse changes once the admin has verified them.
  Future<void> setDocument(String uid, {String? cnicUrl, String? licenceUrl}) => _users.doc(uid).update({
        if (cnicUrl != null) 'cnicUrl': cnicUrl,
        if (licenceUrl != null) 'licenceUrl': licenceUrl,
      });

  /// Admin only.
  Future<void> setVerified(String uid, bool verified) => _users.doc(uid).update({'verified': verified});
}
