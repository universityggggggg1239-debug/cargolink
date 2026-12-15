import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';

/// Drivers and helpers. New sign-ups stay unverified until the admin checks their CNIC
/// (and driving licence for drivers) and verifies them.
class DriversPage extends StatelessWidget {
  const DriversPage({super.key, required this.store});

  final AdminStore store;

  Future<void> _set(BuildContext context, AppUser u, bool verified) async {
    try {
      await store.setVerified(u, verified);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(verified ? '${u.name} is verified.' : 'Verification removed for ${u.name}.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthRepository.friendlyError(e))));
      }
    }
  }

  Future<void> _review(BuildContext context, AppUser u) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => ReviewStaffDialog(user: u));
    if (ok == true && context.mounted) await _set(context, u, true);
  }

  @override
  Widget build(BuildContext context) {
    final staff = [...store.staff]..sort((a, b) => (a.verified ? 1 : 0).compareTo(b.verified ? 1 : 0));
    final waiting = staff.where((u) => !u.verified).toList();
    final ready = waiting.where((u) => u.hasDocuments).length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (waiting.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${waiting.length} waiting for verification · $ready with all documents uploaded.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        if (staff.isEmpty)
          const SectionCard(
            child: Text(
                'No drivers or helpers have signed up yet. They sign up in the mobile app as "Driver / Helper".',
                style: TextStyle(color: AppColors.textSecondary)),
          )
        else
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              for (final d in staff)
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.inputFill,
                      child: Icon(d.role == UserRole.driver ? Icons.local_shipping_outlined : Icons.handyman_outlined,
                          color: AppColors.navy),
                    ),
                    title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${d.role == UserRole.driver ? 'Driver · ${d.vehicleType?.label ?? '-'} · ${d.vehiclePlate ?? ''}' : 'Helper'}'
                        ' · ${d.phone} · ${d.email}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      _DocThumbs(user: d),
                      const SizedBox(width: 16),
                      if (d.verified) ...[
                        const Chip(
                          label: Text('Verified', style: TextStyle(color: AppColors.successText)),
                          backgroundColor: AppColors.successTint,
                          side: BorderSide.none,
                        ),
                        IconButton(
                          tooltip: 'Remove verification',
                          onPressed: () => _set(context, d, false),
                          icon: const Icon(Icons.block, color: AppColors.textSecondary, size: 20),
                        ),
                      ] else
                        SizedBox(
                          width: 120,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
                            onPressed: () => _review(context, d),
                            child: const Text('VERIFY'),
                          ),
                        ),
                    ]),
                  ),
                ),
            ]),
          ),
      ],
    );
  }
}

/// Which documents are needed for [u], with their labels.
List<(String, String?)> _docsOf(AppUser u) => [
      ('CNIC', u.cnicUrl),
      if (u.role == UserRole.driver) ('Licence', u.licenceUrl),
    ];

/// Small thumbnails (click to enlarge), or "No documents".
class _DocThumbs extends StatelessWidget {
  const _DocThumbs({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final docs = _docsOf(user);
    if (docs.every((d) => d.$2 == null)) {
      return const Text('No documents', style: TextStyle(color: AppColors.pendingText, fontSize: 13));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (label, url) in docs)
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Tooltip(
            message: url == null ? '$label missing' : label,
            child: InkWell(
              onTap: url == null ? null : () => showDocument(context, label, url),
              borderRadius: BorderRadius.circular(6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 54,
                  height: 36,
                  color: AppColors.inputFill,
                  child: url == null
                      ? const Icon(Icons.hide_image_outlined, size: 18, color: AppColors.pendingText)
                      : Image.network(url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image_outlined, size: 18, color: AppColors.textSecondary)),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// Shows one document photo large.
Future<void> showDocument(BuildContext context, String label, String url) => showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close)),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900, maxHeight: 640),
            child: InteractiveViewer(
              child: Image.network(url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text('The photo could not be loaded.'),
                      )),
            ),
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );

/// The admin checks the person's details and documents, then verifies them. Pops true to verify.
class ReviewStaffDialog extends StatelessWidget {
  const ReviewStaffDialog({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final u = user;
    final docs = _docsOf(u);
    final missing = [
      for (final (label, url) in docs)
        if (url == null) label
    ];
    return AlertDialog(
      title: Text('Verify ${u.name}?'),
      content: SizedBox(
        width: 560,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(u.role == UserRole.driver
              ? 'Driver · ${u.vehicleType?.label ?? '-'} · ${u.vehiclePlate ?? '-'}'
              : 'Helper'),
          Text('${u.phone} · ${u.email}', style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (label, url) in docs)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: url == null ? null : () => showDocument(context, label, url),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 150,
                          width: double.infinity,
                          color: AppColors.inputFill,
                          alignment: Alignment.center,
                          child: url == null
                              ? const Text('Not uploaded', style: TextStyle(color: AppColors.pendingText))
                              : Image.network(url,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  errorBuilder: (_, __, ___) => const Text('Could not load the photo')),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          if (missing.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.pendingTint, borderRadius: BorderRadius.circular(8)),
              child: Text(
                '${missing.join(' and ')} not uploaded yet. Only verify if you checked it another way.',
                style: const TextStyle(color: AppColors.pendingText),
              ),
            )
          else
            const Text('Check that the name and photo on the CNIC match this person.',
                style: TextStyle(color: AppColors.textSecondary)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('VERIFY')),
      ],
    );
  }
}
