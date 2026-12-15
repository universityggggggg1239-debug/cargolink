import 'package:cargolink_core/cargolink_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `bookings/{id}/messages`: the in-app chat between customer, driver and helpers.
/// The admin can read every chat (proposal: "the in-app chat, which the admin can see").
class ChatRepository {
  ChatRepository._();
  static final instance = ChatRepository._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> _col(String bookingId) =>
      _db.collection('bookings').doc(bookingId).collection('messages');

  /// Oldest first, up to the last 300 messages.
  Stream<List<ChatMessage>> watch(String bookingId) => _col(bookingId)
      .orderBy('createdAt')
      .limitToLast(300)
      .snapshots()
      .map((q) => [for (final d in q.docs) ChatMessage.fromMap(d.id, d.data())]);

  Future<void> send({required String bookingId, required AppUser me, required String text, bool voice = false}) =>
      _col(bookingId).add({
        ...ChatMessage(
          id: '',
          senderId: me.uid,
          senderName: me.name,
          senderRole: me.role,
          text: text.trim(),
          lang: me.language.code,
          createdAt: DateTime.now(),
          voice: voice,
        ).toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Caches a translation on the message so nobody translates it twice.
  /// The rules let any participant change only the `translations` field.
  Future<void> saveTranslation(String bookingId, String messageId, ChatLanguage lang, String text) =>
      _col(bookingId).doc(messageId).update({'translations.${lang.code}': text});

  /// Latest messages across all bookings, newest first (admin Chats page).
  /// Returns (bookingId, message) pairs.
  Stream<List<(String, ChatMessage)>> watchRecentAll({int limit = 300}) =>
      _db.collectionGroup('messages').orderBy('createdAt', descending: true).limit(limit).snapshots().map((q) => [
            for (final d in q.docs)
              if (d.reference.parent.parent != null)
                (d.reference.parent.parent!.id, ChatMessage.fromMap(d.id, d.data())),
          ]);
}
