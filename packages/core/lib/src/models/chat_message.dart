import 'booking.dart';
import 'enums.dart';

/// One chat message about a booking. Stored in Firestore `bookings/{id}/messages/{id}`.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.text,
    required this.lang,
    required this.createdAt,
    this.voice = false,
    this.translations = const {},
  });

  final String id;
  final String senderId;
  final String senderName;
  final UserRole senderRole;

  /// What the sender typed or said.
  final String text;

  /// The sender's chat language code when they sent it (the text may still be in another one).
  final String lang;
  final DateTime createdAt;

  /// Spoken by the sender and turned into text on their phone.
  final bool voice;

  /// Cached translations by language code, filled in by readers.
  final Map<String, String> translations;

  /// The text a reader who uses [reader] should see, or null if it still needs translating.
  String? textFor(ChatLanguage reader) => lang == reader.code ? text : translations[reader.code];

  Map<String, dynamic> toMap() => {
        'senderId': senderId,
        'senderName': senderName,
        'senderRole': senderRole.name,
        'text': text,
        'lang': lang,
        'createdAt': createdAt,
        'voice': voice,
        'translations': translations,
      };

  factory ChatMessage.fromMap(String id, Map<String, dynamic> m) => ChatMessage(
        id: id,
        senderId: (m['senderId'] ?? '') as String,
        senderName: (m['senderName'] ?? '') as String,
        senderRole: enumByName(UserRole.values, m['senderRole'] as String?, UserRole.customer),
        text: (m['text'] ?? '') as String,
        lang: (m['lang'] ?? 'en') as String,
        // A message just sent has no server time yet: show it as "now".
        createdAt: toDateTime(m['createdAt']) ?? DateTime.now(),
        voice: (m['voice'] ?? false) as bool,
        translations: {
          for (final e in ((m['translations'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}',
        },
      );
}

/// Rules for chat text. Pure Dart, unit-tested.
class ChatRules {
  ChatRules._();

  static const maxLength = 500;

  /// Customers and drivers must not swap phone numbers (all contact stays in the app).
  /// Catches 03xx-xxxxxxx, +92 3xx xxxxxxx and any run of 10+ digits, with spaces or dashes.
  static bool containsPhoneNumber(String text) {
    final digitsOnly = text.replaceAll(RegExp(r'[\s\-().]'), '');
    return RegExp(r'(\+?92|0)3\d{9}').hasMatch(digitsOnly) || RegExp(r'\d{10,}').hasMatch(digitsOnly);
  }

  /// Why [text] cannot be sent, or null if it is fine.
  static String? problem(String text) {
    final t = text.trim();
    if (t.isEmpty) return 'Type a message first.';
    if (t.length > maxLength) return 'Messages can be up to $maxLength characters.';
    if (containsPhoneNumber(t)) {
      return 'For your safety, phone numbers cannot be shared. Please keep talking in the app chat.';
    }
    return null;
  }
}
