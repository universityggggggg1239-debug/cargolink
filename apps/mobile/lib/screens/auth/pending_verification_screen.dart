import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import 'documents_card.dart';

/// Drivers and helpers upload their CNIC (and licence) here, then wait until the admin verifies them.
/// The AuthGate switches to the driver home as soon as `verified` becomes true.
class PendingVerificationScreen extends StatelessWidget {
  const PendingVerificationScreen({super.key, required this.me, this.documents});

  final AppUser me;

  /// The documents card (tests pass one with a fake upload).
  final Widget? documents;

  @override
  Widget build(BuildContext context) {
    final roleText =
        me.role == UserRole.driver ? 'Driver · ${me.vehicleType?.label ?? ''} · ${me.vehiclePlate ?? ''}' : 'Helper';
    final ready = me.hasDocuments;
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            const Center(child: LogoTile(size: 72)),
            const SizedBox(height: 24),
            Text('Hi ${me.name.split(' ').first}!',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(roleText, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFC9D1DE))),
            const SizedBox(height: 24),
            SectionCard(
              child: Row(children: [
                Icon(ready ? Icons.hourglass_top_rounded : Icons.upload_file_outlined,
                    color: AppColors.orange, size: 32),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    ready
                        ? 'Documents received. The admin is checking your account. '
                            'This page opens your jobs automatically once you are verified.'
                        : 'Step 1: upload your documents below. '
                            'Step 2: the admin checks them and verifies your account.',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            documents ?? DocumentsCard(me: me),
            const SizedBox(height: 24),
            Center(
              child: TextButton(
                onPressed: AuthRepository.instance.signOut,
                child: const Text('Log out', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
