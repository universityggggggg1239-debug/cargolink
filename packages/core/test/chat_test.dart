import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChatRules', () {
    test('finds Pakistani mobile numbers written in different ways', () {
      for (final t in [
        'call me 03001234567',
        'my number is 0300-1234567',
        '+92 300 1234567',
        '0 3 0 0 1 2 3 4 5 6 7',
        'whatsapp 923001234567',
      ]) {
        expect(ChatRules.containsPhoneNumber(t), isTrue, reason: t);
      }
    });

    test('normal messages are fine', () {
      for (final t in ['I am at gate 3', 'Booking CL-1042, 2 boxes', 'Reach by 5:30 pm', 'Flat 12, block 4']) {
        expect(ChatRules.containsPhoneNumber(t), isFalse, reason: t);
        expect(ChatRules.problem(t), isNull);
      }
    });

    test('empty, too long and phone numbers are refused', () {
      expect(ChatRules.problem('   '), isNotNull);
      expect(ChatRules.problem('a' * 501), contains('500'));
      expect(ChatRules.problem('0300 1234567'), contains('phone numbers'));
    });
  });

  group('ChatMessage', () {
    final m = ChatMessage(
      id: 'm1',
      senderId: 'c1',
      senderName: 'Hina',
      senderRole: UserRole.customer,
      text: 'میں گیٹ پر ہوں',
      lang: 'ur',
      createdAt: DateTime(2026, 12, 10, 10),
      voice: true,
      translations: const {'en': 'I am at the gate'},
    );

    test('reader in the same language sees the original', () {
      expect(m.textFor(ChatLanguage.urdu), 'میں گیٹ پر ہوں');
    });

    test('other readers see the cached translation, or null if missing', () {
      expect(m.textFor(ChatLanguage.english), 'I am at the gate');
      expect(m.textFor(ChatLanguage.arabic), isNull);
    });

    test('round trip', () {
      final back = ChatMessage.fromMap('m1', m.toMap());
      expect(back.voice, isTrue);
      expect(back.senderRole, UserRole.customer);
      expect(back.translations['en'], 'I am at the gate');
    });
  });
}
