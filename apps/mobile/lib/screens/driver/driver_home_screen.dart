import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../shared/booking_tile.dart';

/// Driver / helper home: online switch and the jobs the admin assigned.
class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key, required this.me});

  final AppUser me;

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  bool _online = false;

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const CargoLinkWordmark(fontSize: 20),
        actions: [
          IconButton(
            tooltip: 'Log out',
            onPressed: AuthRepository.instance.signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hello, ${me.name.split(' ').first}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          Text(
            me.role == UserRole.driver
                ? 'Driver · ${me.vehicleType?.label ?? ''} · ${me.vehiclePlate ?? ''}'
                : 'Helper',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.orange,
              value: _online,
              onChanged: (v) => setState(() => _online = v),
              title: Text(_online ? 'You are online' : 'You are offline',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Live location sharing is added with the maps step.'),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Assigned jobs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          StreamBuilder<List<Booking>>(
            stream: BookingRepository.instance.watchAssigned(me),
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(AuthRepository.friendlyError(snap.error!),
                    style: const TextStyle(color: AppColors.dangerText));
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final jobs = snap.data!;
              if (jobs.isEmpty) {
                return const Text('No jobs yet. The admin assigns jobs to you.',
                    style: TextStyle(color: AppColors.textSecondary));
              }
              return Column(children: [
                for (final j in jobs) ...[BookingTile(booking: j), const SizedBox(height: 10)],
              ]);
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => showMessage(context, 'QR scanning is added in the QR step.'),
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan shipment QR'),
          ),
        ],
      ),
    );
  }
}
