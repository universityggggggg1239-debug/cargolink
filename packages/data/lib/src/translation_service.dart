import 'package:cargolink_core/cargolink_core.dart';
import 'package:firebase_ai/firebase_ai.dart';

/// Translates chat messages between the six CargoLink languages with Gemini,
/// through Firebase AI Logic (Gemini Developer API, free tier, no key in the app).
///
/// Needs "Firebase AI Logic" turned on in the Firebase console (Build → AI Logic → Get started).
class TranslationService {
  TranslationService._();
  static final instance = TranslationService._();

  /// Small, fast model: translation does not need a big one.
  static const model = 'gemini-3.5-flash-lite';

  GenerativeModel? _model;
  GenerativeModel get _gemini => _model ??= FirebaseAI.googleAI().generativeModel(
        model: model,
        generationConfig: GenerationConfig(temperature: 0.1, maxOutputTokens: 400),
      );

  /// Finished translations and the ones in progress, so the same text is never sent twice.
  final Map<String, Future<String?>> _cache = {};

  /// How each language should be written.
  static String _describe(ChatLanguage l) => switch (l) {
        ChatLanguage.english => 'English',
        ChatLanguage.urdu => 'Urdu, written in Urdu (Perso-Arabic) script',
        ChatLanguage.punjabi => 'Punjabi, written in Shahmukhi (Perso-Arabic) script as used in Pakistan',
        ChatLanguage.arabic => 'Arabic',
        ChatLanguage.french => 'French',
        ChatLanguage.chinese => 'Simplified Chinese',
      };

  static String prompt(String text, ChatLanguage to) => '''
You translate short chat messages between a customer and a cargo delivery driver in Pakistan.
Translate the message below into ${_describe(to)}.
The message may be in English, Urdu, Roman Urdu (Urdu typed in Latin letters), Punjabi, Arabic, French or Chinese.
Keep booking codes like CL-1042, numbers, times and place names as they are.
If it is already in the target language, return it unchanged.
Reply with the translation only, no quotes or notes.

Message:
$text''';

  /// The translation, or null if Gemini is not reachable (the reader then sees the original).
  Future<String?> translate(String text, ChatLanguage to) {
    final key = '${to.code}|$text';
    return _cache[key] ??= _run(text, to).then((r) {
      if (r == null) _cache.remove(key); // allow a retry later
      return r;
    });
  }

  Future<String?> _run(String text, ChatLanguage to) async {
    try {
      final res = await _gemini.generateContent([Content.text(prompt(text, to))]).timeout(const Duration(seconds: 20));
      final out = res.text?.trim();
      return out == null || out.isEmpty ? null : out;
    } catch (_) {
      return null;
    }
  }
}
