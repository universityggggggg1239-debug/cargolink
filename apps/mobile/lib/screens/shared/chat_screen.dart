import 'dart:async';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../app.dart';

/// Sends a message. Tests pass their own.
typedef ChatSender = Future<void> Function(String text, bool voice);

/// Translates a text into a language; null when it cannot. Tests pass their own.
typedef ChatTranslator = Future<String?> Function(String text, ChatLanguage to);

/// In-app chat about one booking, between the customer and the driver and helpers.
/// Every message is shown in the reader's own chat language (translated by Gemini),
/// with "Show original" to see what was really written.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.booking,
    required this.me,
    this.messages,
    this.send,
    this.translate,
    this.voiceInput = true,
  });

  final Booking booking;
  final AppUser me;

  /// Live messages, oldest first (defaults to Firestore).
  final Stream<List<ChatMessage>>? messages;
  final ChatSender? send;
  final ChatTranslator? translate;

  /// Shows the mic button (off in tests: there is no speech engine there).
  final bool voiceInput;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  late final Stream<List<ChatMessage>> _messages = widget.messages ?? ChatRepository.instance.watch(widget.booking.id);

  /// Messages the reader switched to the original text.
  final Set<String> _showOriginal = {};

  /// Translations done on this phone (in case saving them to Firestore failed).
  final Map<String, String> _translated = {};
  final Set<String> _translating = {};
  final Set<String> _failed = {};

  bool _sending = false;
  bool _voice = false;
  int _lastCount = 0;

  final _speech = SpeechToText();
  bool _speechReady = false;
  bool _listening = false;

  ChatLanguage get _lang => widget.me.language;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    if (_listening) _speech.stop();
    super.dispose();
  }

  /// The other side of the chat, for the app bar.
  String get _otherSide {
    final b = widget.booking;
    if (widget.me.role == UserRole.customer) {
      return b.driverName == null ? 'Your driver' : 'Driver ${b.driverName}';
    }
    return 'Customer ${b.customerName.split(' ').first}';
  }

  // ------------------------------------------------------------- translation

  /// What [m] should show for this reader, or null while it is being translated.
  String? _display(ChatMessage m) {
    if (m.senderId == widget.me.uid || _showOriginal.contains(m.id)) return m.text;
    return m.textFor(_lang) ?? _translated[m.id] ?? (_failed.contains(m.id) ? m.text : null);
  }

  void _translateMissing(List<ChatMessage> messages) {
    for (final m in messages) {
      if (m.senderId == widget.me.uid || m.textFor(_lang) != null) continue;
      if (_translated.containsKey(m.id) || _translating.contains(m.id) || _failed.contains(m.id)) continue;
      _translating.add(m.id);
      _translate(m);
    }
  }

  Future<void> _translate(ChatMessage m) async {
    final out = await (widget.translate ?? TranslationService.instance.translate)(m.text, _lang);
    if (!mounted) return;
    setState(() {
      _translating.remove(m.id);
      if (out == null) {
        _failed.add(m.id);
      } else {
        _translated[m.id] = out;
      }
    });
    // Cache it on the message for everyone else who reads this language. Ignored in tests.
    if (out != null && widget.translate == null) {
      unawaited(ChatRepository.instance.saveTranslation(widget.booking.id, m.id, _lang, out).catchError((Object _) {}));
    }
  }

  // ------------------------------------------------------------- sending

  Future<void> _send() async {
    if (_listening) await _stopListening();
    final text = _text.text.trim();
    final problem = ChatRules.problem(text);
    if (problem != null) {
      if (!mounted) return;
      showMessage(context, problem);
      return;
    }
    setState(() => _sending = true);
    try {
      final send = widget.send ??
          (String t, bool voice) =>
              ChatRepository.instance.send(bookingId: widget.booking.id, me: widget.me, text: t, voice: voice);
      await send(text, _voice);
      _text.clear();
      _voice = false;
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ------------------------------------------------------------- voice

  Future<void> _toggleMic() async {
    if (_listening) return _stopListening();
    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) setState(() => _listening = false);
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (!_speechReady) {
        if (mounted) {
          showMessage(context, 'Voice input is not available. Allow the microphone, or type your message.');
        }
        return;
      }
    }
    final before = _text.text.trim();
    setState(() => _listening = true);
    await _speech.listen(
      onResult: (r) {
        final words = r.recognizedWords;
        _text.text = before.isEmpty ? words : '$before $words';
        _text.selection = TextSelection.collapsed(offset: _text.text.length);
        if (words.isNotEmpty) _voice = true;
      },
      listenOptions: SpeechListenOptions(
        localeId: _lang.speechLocale,
        partialResults: true,
        listenFor: const Duration(seconds: 45),
        pauseFor: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) setState(() => _listening = false);
  }

  // ------------------------------------------------------------- UI

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_otherSide, style: const TextStyle(fontSize: 17)),
          Text('${widget.booking.code} · You read in ${_lang.nativeName}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400)),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<List<ChatMessage>>(
            stream: _messages,
            builder: (context, snap) {
              if (snap.hasError) {
                return _Empty(icon: Icons.error_outline, text: AuthRepository.friendlyError(snap.error!));
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final messages = snap.data!;
              _translateMissing(messages);
              if (messages.length != _lastCount) {
                _lastCount = messages.length;
                _scrollToEnd();
              }
              if (messages.isEmpty) {
                return const _Empty(
                  icon: Icons.forum_outlined,
                  text: 'No messages yet.\nWrite in your own language: the other person reads it in theirs.',
                );
              }
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                itemCount: messages.length,
                itemBuilder: (_, i) {
                  final m = messages[i];
                  final mine = m.senderId == widget.me.uid;
                  return _Bubble(
                    message: m,
                    mine: mine,
                    text: _display(m),
                    showingOriginal: _showOriginal.contains(m.id),
                    // The toggle only makes sense when the reader saw a translation.
                    canToggle: !mine && m.lang != _lang.code && !_failed.contains(m.id) && _display(m) != null,
                    failed: _failed.contains(m.id),
                    onToggle: () => setState(() {
                      if (!_showOriginal.remove(m.id)) _showOriginal.add(m.id);
                    }),
                  );
                },
              );
            },
          ),
        ),
        _Composer(
          controller: _text,
          sending: _sending,
          listening: _listening,
          onSend: _send,
          onMic: widget.voiceInput ? _toggleMic : null,
        ),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.text,
    required this.showingOriginal,
    required this.canToggle,
    required this.failed,
    required this.onToggle,
  });

  final ChatMessage message;
  final bool mine;
  final String? text;
  final bool showingOriginal;
  final bool canToggle;
  final bool failed;
  final VoidCallback onToggle;

  static String _roleName(UserRole r) => switch (r) {
        UserRole.customer => 'Customer',
        UserRole.driver => 'Driver',
        UserRole.helper => 'Helper',
        UserRole.admin => 'CargoLink',
      };

  static String _time(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final m = message;
    final fg = mine ? Colors.white : AppColors.textPrimary;
    final muted = mine ? Colors.white70 : AppColors.textSecondary;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(
            color: mine ? AppColors.navy : AppColors.surface,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(mine ? 14 : 4),
              bottomRight: Radius.circular(mine ? 4 : 14),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('${m.senderName} · ${_roleName(m.senderRole)}',
                    style: const TextStyle(color: AppColors.orange, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            if (text == null)
              Text('Translating…', style: TextStyle(color: muted, fontStyle: FontStyle.italic))
            else
              Text(text!, style: TextStyle(color: fg, fontSize: 15)),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (m.voice) ...[Icon(Icons.mic, size: 13, color: muted), const SizedBox(width: 3)],
              Text(_time(m.createdAt), style: TextStyle(color: muted, fontSize: 11.5)),
              if (failed) ...[
                const SizedBox(width: 8),
                Text('Not translated', style: TextStyle(color: muted, fontSize: 11.5)),
              ],
              if (canToggle) ...[
                const SizedBox(width: 10),
                InkWell(
                  onTap: onToggle,
                  child: Text(showingOriginal ? 'Show translation' : 'Show original',
                      style: const TextStyle(color: AppColors.orange, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.listening,
    required this.onSend,
    this.onMic,
  });

  final TextEditingController controller;
  final bool sending;
  final bool listening;
  final VoidCallback onSend;
  final VoidCallback? onMic;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (listening)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('Listening… speak now, then tap the mic to stop.',
                  style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600)),
            ),
          Row(children: [
            if (onMic != null)
              IconButton(
                tooltip: listening ? 'Stop' : 'Voice message',
                onPressed: sending ? null : onMic,
                icon: Icon(listening ? Icons.stop_circle : Icons.mic_none,
                    color: listening ? AppColors.dangerText : AppColors.navy),
              ),
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                maxLength: ChatRules.maxLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Message',
                  counterText: '',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: 'Send',
              style: IconButton.styleFrom(backgroundColor: AppColors.orange),
              onPressed: sending ? null : onSend,
              icon: sending
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send),
            ),
          ]),
        ]),
      ),
    );
  }
}
