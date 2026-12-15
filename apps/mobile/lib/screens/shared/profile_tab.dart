import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import 'booking_info.dart';

/// Profile: name, phone, chat language and log out. Used by customers, drivers and helpers.
/// [extra] adds role-specific cards (e.g. the driver's vehicle).
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, required this.me, this.subtitle, this.extra = const [], this.beforeSignOut});

  final AppUser me;
  final String? subtitle;
  final List<Widget> extra;

  /// Runs before logging out (drivers go offline first). Errors are ignored so logout always works.
  final Future<void> Function()? beforeSignOut;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late final _name = TextEditingController(text: widget.me.name);
  late final _phone = TextEditingController(text: widget.me.phone);
  late ChatLanguage _language = widget.me.language;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showMessage(context, 'Please enter your name.');
      return;
    }
    setState(() => _saving = true);
    try {
      await UserRepository.instance
          .updateProfile(widget.me.uid, name: _name.text, phone: _phone.text, language: _language);
      if (mounted) showMessage(context, 'Profile saved.');
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ProfileHeader(me: widget.me, subtitle: widget.subtitle),
        const SizedBox(height: 18),
        SectionCard(
          title: 'My details',
          child: Column(children: [
            AppTextField(label: 'Full name', controller: _name, prefixIcon: Icons.person_outline),
            const SizedBox(height: 10),
            AppTextField(
              label: 'Phone',
              controller: _phone,
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 6),
            const Text('Your phone number is only visible to the CargoLink admin.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Chat language',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Messages from your driver or customer are translated into this language.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in ChatLanguage.values)
                ChoiceChip(
                  label: Text(l.nativeName),
                  selected: _language == l,
                  onSelected: (_) => setState(() => _language = l),
                  selectedColor: AppColors.navy,
                  labelStyle: TextStyle(color: _language == l ? Colors.white : AppColors.textPrimary),
                  showCheckmark: false,
                ),
            ]),
          ]),
        ),
        for (final w in widget.extra) ...[const SizedBox(height: 12), w],
        const SizedBox(height: 16),
        PrimaryButton(label: 'Save changes', loading: _saving, onPressed: _save),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: AppColors.dangerText,
            side: const BorderSide(color: AppColors.dangerTint),
          ),
          onPressed: () async {
            try {
              await widget.beforeSignOut?.call();
            } catch (_) {}
            await AuthRepository.instance.signOut();
          },
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
