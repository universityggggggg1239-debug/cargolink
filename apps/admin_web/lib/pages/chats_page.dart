import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';
import '../widgets/booking_detail_drawer.dart';

/// Read-only view of every booking chat (proposal: the admin can see the in-app chat).
/// Messages show what was written, plus an English translation.
class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key, required this.store, this.translate});

  final AdminStore store;

  /// Translator for "Translate" (defaults to Gemini). Tests pass their own.
  final Future<String?> Function(String text, ChatLanguage to)? translate;

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  String? _selectedId;
  String _query = '';

  /// English translations made on this page, by message id.
  final Map<String, String> _translated = {};
  final Set<String> _translating = {};

  static String _when(DateTime t) {
    final now = DateTime.now();
    final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (t.year == now.year && t.month == now.month && t.day == now.day) return hm;
    return '${t.day}/${t.month} $hm';
  }

  static String _role(UserRole r) => switch (r) {
        UserRole.customer => 'Customer',
        UserRole.driver => 'Driver',
        UserRole.helper => 'Helper',
        UserRole.admin => 'Admin',
      };

  Future<void> _translate(String bookingId, ChatMessage m) async {
    setState(() => _translating.add(m.id));
    final out = await (widget.translate ?? TranslationService.instance.translate)(m.text, ChatLanguage.english);
    if (!mounted) return;
    setState(() {
      _translating.remove(m.id);
      if (out != null) _translated[m.id] = out;
    });
    if (out == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not translate. Check that Firebase AI Logic is turned on in the Firebase console.')));
    } else if (widget.translate == null) {
      await ChatRepository.instance
          .saveTranslation(bookingId, m.id, ChatLanguage.english, out)
          .catchError((Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.store.chatThreads;
    final q = _query.trim().toLowerCase();
    final threads = q.isEmpty
        ? all
        : all.where((t) {
            final b = t.booking;
            return (b?.code.toLowerCase().contains(q) ?? false) ||
                (b?.customerName.toLowerCase().contains(q) ?? false) ||
                (b?.driverName?.toLowerCase().contains(q) ?? false);
          }).toList();
    final selected = all.where((t) => t.bookingId == _selectedId).firstOrNull ?? threads.firstOrNull;

    final list = SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: AppTextField(
            hint: 'Search code, customer or driver',
            prefixIcon: Icons.search,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        const Divider(height: 1),
        if (threads.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              all.isEmpty
                  ? 'No chats yet. Customers and drivers can chat once a booking is approved.'
                  : 'No chat matches "$_query".',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        for (final t in threads)
          _ThreadTile(
              thread: t,
              selected: t == selected,
              onTap: () {
                setState(() => _selectedId = t.bookingId);
              }),
      ]),
    );

    final conversation = selected == null
        ? const SizedBox.shrink()
        : SectionCard(
            title: selected.booking == null
                ? 'Deleted booking'
                : '${selected.booking!.code} · ${selected.booking!.customerName}'
                    '${selected.booking!.driverName == null ? '' : ' ↔ ${selected.booking!.driverName}'}',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (selected.booking != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => showBookingDetail(context, selected.booking!),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('Open booking'),
                  ),
                ),
              if (selected.flagged > 0)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.dangerTint, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '${selected.flagged} message(s) look like they contain a phone number.',
                    style: const TextStyle(color: AppColors.dangerText, fontWeight: FontWeight.w600),
                  ),
                ),
              for (final m in selected.messages) _messageRow(selected.bookingId, m),
            ]),
          );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 900;
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            '${all.length} conversation(s). Messages are shown as written, with an English translation.',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 360, child: list),
              const SizedBox(width: 20),
              Expanded(child: conversation),
            ])
          else ...[
            list,
            const SizedBox(height: 20),
            conversation,
          ],
        ],
      );
    });
  }

  Widget _messageRow(String bookingId, ChatMessage m) {
    final english = m.lang == 'en' ? null : (m.translations['en'] ?? _translated[m.id]);
    final flagged = ChatRules.containsPhoneNumber(m.text);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: m.senderRole == UserRole.customer ? AppColors.inputFill : AppColors.orangeTint,
        borderRadius: BorderRadius.circular(10),
        border: flagged ? Border.all(color: AppColors.dangerText) : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${m.senderName} · ${_role(m.senderRole)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          if (m.voice) const Icon(Icons.mic, size: 15, color: AppColors.textSecondary),
          const Spacer(),
          Text('${ChatLanguage.fromCode(m.lang).nativeName} · ${_when(m.createdAt)}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 6),
        Text(m.text, style: const TextStyle(fontSize: 15)),
        if (english != null) ...[
          const SizedBox(height: 6),
          Text('English: $english',
              style: const TextStyle(color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
        ] else if (m.lang != 'en')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _translating.contains(m.id) ? null : () => _translate(bookingId, m),
              child: Text(_translating.contains(m.id) ? 'Translating…' : 'Translate to English'),
            ),
          ),
      ]),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({required this.thread, required this.selected, required this.onTap});

  final ChatThread thread;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = thread.booking;
    final last = thread.last;
    return Material(
      color: selected ? AppColors.orangeTint : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(b == null ? 'Deleted booking' : '${b.code} · ${b.customerName}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              if (thread.flagged > 0) const Icon(Icons.flag, size: 16, color: AppColors.dangerText),
              const SizedBox(width: 4),
              Text('${thread.messages.length}', style: const TextStyle(color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: 2),
            Text('${last.senderName}: ${last.text}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}
