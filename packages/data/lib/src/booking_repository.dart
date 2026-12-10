import 'package:cargolink_core/cargolink_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `bookings/{id}`.
class BookingRepository {
  BookingRepository._();
  static final instance = BookingRepository._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('bookings');
  DocumentReference<Map<String, dynamic>> get _counter => _db.collection('counters').doc('bookings');

  List<Booking> _toList(QuerySnapshot<Map<String, dynamic>> q) =>
      [for (final d in q.docs) Booking.fromMap(d.id, d.data())];

  /// Saves a new request (status pending). Returns its code, e.g. "CL-1001".
  /// The code comes from a counter document, increased inside a transaction.
  Future<String> create(Booking draft) {
    return _db.runTransaction((tx) async {
      final snap = await tx.get(_counter);
      final next = snap.exists ? ((snap.data()?['next'] as num?)?.toInt() ?? 1000) + 1 : 1001;
      final code = 'CL-$next';
      final data = draft.toMap()
        ..['code'] = code
        ..['status'] = BookingStatus.pending.name
        ..['driverId'] = null
        ..['qrToken'] = QrPayload.newToken()
        ..['createdAt'] = FieldValue.serverTimestamp();
      tx.set(_counter, {'next': next});
      tx.set(_col.doc(), data);
      return code;
    });
  }

  /// The customer's own bookings, newest first.
  Stream<List<Booking>> watchMine(String customerId) => _col
      .where('customerId', isEqualTo: customerId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(_toList);

  /// Jobs assigned to a driver (by driverId) or a helper (by helperIds), newest first.
  Stream<List<Booking>> watchAssigned(AppUser me) {
    final query = me.role == UserRole.helper
        ? _col.where('helperIds', arrayContains: me.uid)
        : _col.where('driverId', isEqualTo: me.uid);
    return query.snapshots().map((q) => _toList(q)..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  /// Every booking (admin only), newest first.
  Stream<List<Booking>> watchAll() =>
      _col.orderBy('createdAt', descending: true).limit(500).snapshots().map(_toList);

  Future<void> approve(Booking b, DeliveryMode mode) => _col.doc(b.id).update({
        'status': BookingStatus.approved.name,
        'mode': mode.name,
        'finalPrice': mode == DeliveryMode.saver ? b.priceSaver : b.priceExpress,
        'approvedAt': FieldValue.serverTimestamp(),
      });

  Future<void> reject(Booking b) => _col.doc(b.id).update({'status': BookingStatus.rejected.name});

  /// Customer cancels while the request is still pending.
  Future<void> cancel(Booking b) => _col.doc(b.id).update({
        'status': BookingStatus.cancelled.name,
        'cancelledAt': FieldValue.serverTimestamp(),
      });

  Future<void> assign(Booking b, AppUser driver, List<AppUser> helpers) => _col.doc(b.id).update({
        'status': BookingStatus.assigned.name,
        // keep the first assignment time when the admin reassigns
        if (b.assignedAt == null) 'assignedAt': FieldValue.serverTimestamp(),
        'driverId': driver.uid,
        'driverName': driver.name,
        'helperIds': [for (final h in helpers) h.uid],
        'helperNames': [for (final h in helpers) h.name],
      });
}
