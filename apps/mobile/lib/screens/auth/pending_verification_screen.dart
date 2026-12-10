import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

/// Drivers and helpers wait here until the admin verifies them.
/// The AuthGate switches to the driver home as soon as `verified` becomes true.
class PendingVerificationScreen extends StatelessWidget {
  const PendingVerificationScreen({super.key, required this.me});

  final AppUser me;

  @override
  Widget build(BuildContext context) {
    final roleText = me.role == UserRole.driver
        ? 'Driver · ${me.vehicleType?.label ?? ''} · ${me.vehiclePlate ?? ''}'
        : 'Helper';
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            const LogoTile(size: 72),
            const SizedBox(height: 24),
            Text('Hi ${me.name.split(' ').first}!',
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(roleText, style: const TextStyle(color: Color(0xFFC9D1DE))),
            const SizedBox(height: 24),
            const SectionCard(
              child: Row(children: [
                Icon(Icons.hourglass_top_rounded, color: AppColors.orange, size: 32),
                SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Your account is waiting for admin verification. '
                    'This page opens your jobs automatically once you are verified.',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
              ]),
            ),
            const Spacer(),
            TextButton(
              onPressed: AuthRepository.instance.signOut,
              child: const Text('Log out', style: TextStyle(color: Colors.white)),
            ),
          ]),
        ),
      ),
    );
  }
}
