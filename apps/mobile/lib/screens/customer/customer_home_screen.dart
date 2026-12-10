import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../shared/booking_tile.dart';
import 'booking_screen.dart';

class CustomerHomeScreen extends StatelessWidget {
  const CustomerHomeScreen({super.key, required this.me});

  final AppUser me;

  Future<void> _confirmCancel(BuildContext context, Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Cancel ${b.code}?'),
        content: const Text('The request will be withdrawn.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel request')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await BookingRepository.instance.cancel(b);
    } catch (e) {
      if (context.mounted) showMessage(context, AuthRepository.friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Container(
            color: AppColors.navy,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 12, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const LogoTile(size: 40),
                const SizedBox(width: 10),
                const CargoLinkWordmark(fontSize: 22),
                const Spacer(),
                IconButton(
                  tooltip: 'Log out',
                  onPressed: AuthRepository.instance.signOut,
                  icon: const Icon(Icons.logout, color: Colors.white),
                ),
              ]),
              const SizedBox(height: 14),
              Text('Hello, ${me.name.split(' ').first}',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _BookCta(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookingScreen(me: me))),
              ),
              const SizedBox(height: 20),
              const Text('My shipments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              StreamBuilder<List<Booking>>(
                stream: BookingRepository.instance.watchMine(me.uid),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Text(AuthRepository.friendlyError(snap.error!),
                        style: const TextStyle(color: AppColors.dangerText));
                  }
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final bookings = snap.data!;
                  if (bookings.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text('No shipments yet. Tap "Book a Shipment" to start.',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ),
                    );
                  }
                  return Column(children: [
                    for (final b in bookings) ...[
                      BookingTile(
                        booking: b,
                        onLongPress: b.status == BookingStatus.pending ? () => _confirmCancel(context, b) : null,
                      ),
                      const SizedBox(height: 10),
                    ],
                    const Text('Long-press a pending request to cancel it.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ]);
                },
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _BookCta extends StatelessWidget {
  const _BookCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.orange,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(18),
          child: Row(children: [
            Icon(Icons.add_box_outlined, color: Colors.white, size: 34),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Book a Shipment',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text('Fair price by size, weight and distance',
                    style: TextStyle(color: Colors.white, fontSize: 13)),
              ]),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
          ]),
        ),
      ),
    );
  }
}
