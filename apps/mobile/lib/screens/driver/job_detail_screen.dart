import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../shared/booking_info.dart';
import '../shared/chat_screen.dart';
import 'scan_screen.dart';

/// One job for a driver or helper: what to do next, timeline, route, cargo and team.
/// Only the driver can move the job forward (the Firestore rules allow nobody else).
class JobDetailScreen extends StatelessWidget {
  const JobDetailScreen({super.key, required this.job, required this.me, this.updates});

  final Booking job;
  final AppUser me;

  /// Live updates (defaults to Firestore). Tests pass their own stream.
  final Stream<Booking?>? updates;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Booking?>(
      stream: updates ?? BookingRepository.instance.watchOne(job.id),
      initialData: job,
      builder: (context, snap) {
        final b = snap.data ?? job;
        return Scaffold(
          appBar: AppBar(title: Text('Job ${b.code}')),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              NextStepCard(job: b, me: me),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Customer',
                child: Column(children: [
                  InfoLine(Icons.person_outline, b.customerName.split(' ').first),
                  const InfoLine(Icons.lock_outline, 'Phone numbers stay private. Talk through the in-app chat.'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    onPressed: () =>
                        Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(booking: b, me: me))),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Chat with customer'),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              SectionCard(title: 'Progress', child: StatusTimeline(booking: b)),
              const SizedBox(height: 12),
              BookingInfoCards(booking: b, showPrice: false),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}

/// "What to do now" card with the one action the driver needs.
class NextStepCard extends StatefulWidget {
  const NextStepCard({super.key, required this.job, required this.me});

  final Booking job;
  final AppUser me;

  bool get isDriver => me.role == UserRole.driver;

  @override
  State<NextStepCard> createState() => _NextStepCardState();
}

class _NextStepCardState extends State<NextStepCard> {
  bool _busy = false;

  Future<void> _startTrip() async {
    setState(() => _busy = true);
    try {
      await BookingRepository.instance.startTrip(widget.job);
      if (mounted) showMessage(context, 'Trip started. Drive safely!');
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Opens the scanner for this job only; the screen updates itself from Firestore afterwards.
  void _scan() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ScanScreen(me: widget.me, jobs: [widget.job], expected: widget.job)),
      );

  @override
  Widget build(BuildContext context) {
    final b = widget.job;
    final (String title, String text, IconData icon) = switch (b.status) {
      BookingStatus.assigned => (
          'Go to pickup',
          'Meet the customer at ${b.pickup.address}. Scan their shipment QR code before loading.',
          Icons.trip_origin
        ),
      BookingStatus.pickedUp => (
          'Cargo loaded',
          'The QR code was checked. Start the trip when you leave.',
          Icons.inventory_2_outlined
        ),
      BookingStatus.inTransit => (
          'On the way',
          'Deliver to ${b.drop.address}. Scan the QR code again at delivery.',
          Icons.local_shipping_outlined
        ),
      BookingStatus.delivered => ('Delivered', 'This job is complete. Well done!', Icons.task_alt),
      _ => ('No action needed', 'The admin has changed this job.', Icons.info_outline),
    };

    Widget? action;
    if (widget.isDriver) {
      action = switch (b.status) {
        BookingStatus.assigned => PrimaryButton(label: 'Scan QR at pickup', onPressed: _scan),
        BookingStatus.pickedUp => PrimaryButton(label: 'Start trip', loading: _busy, onPressed: _startTrip),
        BookingStatus.inTransit => PrimaryButton(label: 'Scan QR at delivery', onPressed: _scan),
        _ => null,
      };
    } else if (b.isActive) {
      action = const Text('The driver scans the QR codes and updates the job.',
          style: TextStyle(color: Colors.white70, fontSize: 13));
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: b.status == BookingStatus.delivered ? AppColors.successText : AppColors.navy,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: AppColors.orange),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          StatusChip(b.status),
        ]),
        const SizedBox(height: 8),
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 14.5)),
        const SizedBox(height: 12),
        StatusProgressBar(status: b.status),
        if (action != null) ...[const SizedBox(height: 14), action],
      ]),
    );
  }
}
