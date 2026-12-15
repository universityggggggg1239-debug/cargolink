import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../shared/booking_info.dart';
import '../shared/chat_screen.dart';
import 'shipment_qr_screen.dart';
import 'track_screen.dart';

/// Asks the customer to confirm, then cancels a pending request. Returns true if cancelled.
Future<bool> confirmCancelBooking(BuildContext context, Booking b) async {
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
  if (ok != true) return false;
  try {
    await BookingRepository.instance.cancel(b);
    return true;
  } catch (e) {
    if (context.mounted) showMessage(context, AuthRepository.friendlyError(e));
    return false;
  }
}

/// One shipment for the customer: live status timeline, route, cargo, price, team and actions.
class BookingDetailScreen extends StatelessWidget {
  const BookingDetailScreen({super.key, required this.booking, required this.me, this.updates});

  final AppUser me;

  /// The booking as it was in the list; shown until the live copy arrives.
  final Booking booking;

  /// Live updates (defaults to Firestore). Tests pass their own stream.
  final Stream<Booking?>? updates;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Booking?>(
      stream: updates ?? BookingRepository.instance.watchOne(booking.id),
      initialData: booking,
      builder: (context, snap) {
        final b = snap.data ?? booking;
        return Scaffold(
          appBar: AppBar(title: Text(b.code)),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _StatusHeader(booking: b),
              const SizedBox(height: 12),
              if (b.status != BookingStatus.pending &&
                  b.status != BookingStatus.rejected &&
                  b.status != BookingStatus.cancelled) ...[
                _Actions(booking: b, me: me),
                const SizedBox(height: 12),
              ],
              SectionCard(title: 'Progress', child: StatusTimeline(booking: b)),
              const SizedBox(height: 12),
              BookingInfoCards(booking: b),
              if (b.status == BookingStatus.pending) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: AppColors.dangerText,
                    side: const BorderSide(color: AppColors.dangerTint),
                  ),
                  onPressed: () async {
                    final cancelled = await confirmCancelBooking(context, b);
                    if (cancelled && context.mounted) showMessage(context, '${b.code} cancelled.');
                  },
                  icon: const Icon(Icons.close),
                  label: const Text('Cancel request'),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}

/// Big coloured card at the top: what is happening now, in plain words.
class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.booking});

  final Booking booking;

  static String message(Booking b) => switch (b.status) {
        BookingStatus.pending => 'Waiting for the admin to check your request and confirm the price.',
        BookingStatus.approved => 'Approved! The admin is choosing a verified driver for you.',
        BookingStatus.assigned => '${b.driverName ?? 'Your driver'} will pick up your cargo. '
            'Show your QR code at pickup.',
        BookingStatus.pickedUp => 'Your cargo has been picked up and checked.',
        BookingStatus.inTransit => 'Your cargo is on the way.',
        BookingStatus.delivered => 'Delivered. Thank you for using CargoLink!',
        BookingStatus.rejected => 'The admin could not accept this request.',
        BookingStatus.cancelled => 'You cancelled this request.',
      };

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(AppTheme.cardRadius)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(b.cargoSummary,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          StatusChip(b.status),
        ]),
        const SizedBox(height: 8),
        Text(message(b), style: const TextStyle(color: Colors.white, fontSize: 14.5)),
        const SizedBox(height: 12),
        StatusProgressBar(status: b.status),
      ]),
    );
  }
}

/// My QR, live tracking and chat with the driver.
class _Actions extends StatelessWidget {
  const _Actions({required this.booking, required this.me});

  final AppUser me;

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(children: [
                  Icon(icon, color: AppColors.orange),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        );

    return Row(children: [
      action(
        Icons.qr_code_2,
        'My QR',
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => ShipmentQrScreen(booking: booking))),
      ),
      const SizedBox(width: 10),
      action(
        Icons.map_outlined,
        'Track',
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => TrackScreen(booking: booking))),
      ),
      const SizedBox(width: 10),
      action(
        Icons.chat_bubble_outline,
        'Chat',
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(booking: booking, me: me))),
      ),
    ]);
  }
}
