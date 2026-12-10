import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';

/// Drivers and helpers. New sign-ups stay unverified until the admin verifies them.
class DriversPage extends StatelessWidget {
  const DriversPage({super.key, required this.store});

  final AdminStore store;

  Future<void> _set(BuildContext context, AppUser u, bool verified) async {
    try {
      await store.setVerified(u, verified);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthRepository.friendlyError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final staff = [...store.staff]..sort((a, b) => (a.verified ? 1 : 0).compareTo(b.verified ? 1 : 0));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (staff.isEmpty)
          const SectionCard(
            child: Text('No drivers or helpers have signed up yet. They sign up in the mobile app as "Driver / Helper".',
                style: TextStyle(color: AppColors.textSecondary)),
          )
        else
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              for (final d in staff)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.inputFill,
                    child: Icon(d.role == UserRole.driver ? Icons.local_shipping_outlined : Icons.handyman_outlined,
                        color: AppColors.navy),
                  ),
                  title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${d.role == UserRole.driver ? 'Driver · ${d.vehicleType?.label ?? '-'} · ${d.vehiclePlate ?? ''}' : 'Helper'}'
                      ' · ${d.phone} · ${d.email}'),
                  trailing: d.verified
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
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
                        ])
                      : SizedBox(
                          width: 120,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
                            onPressed: () => _set(context, d, true),
                            child: const Text('VERIFY'),
                          ),
                        ),
                ),
            ]),
          ),
      ],
    );
  }
}
