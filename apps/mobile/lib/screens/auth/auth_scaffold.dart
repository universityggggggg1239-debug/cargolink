import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

/// Navy top area + white sheet with rounded top corners (Login / Sign-up mockups).
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.header, required this.child});

  final Widget header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            header,
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "🌐 English" pill that opens the six-language menu.
class LanguagePill extends StatelessWidget {
  const LanguagePill({super.key, required this.language, required this.onChanged});

  final ChatLanguage language;
  final ValueChanged<ChatLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ChatLanguage>(
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final l in ChatLanguage.values) PopupMenuItem(value: l, child: Text(l.nativeName)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF51627F)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.language, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(language == ChatLanguage.english ? 'English' : language.nativeName,
              style: const TextStyle(color: Colors.white, fontSize: 13)),
        ]),
      ),
    );
  }
}
