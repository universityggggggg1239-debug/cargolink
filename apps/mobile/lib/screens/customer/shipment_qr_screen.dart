import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The shipment's QR code. The driver scans it at pickup and again at delivery,
/// so the right goods reach the right customer.
class ShipmentQrScreen extends StatelessWidget {
  const ShipmentQrScreen({super.key, required this.booking, this.updates});

  final Booking booking;
  final Stream<Booking?>? updates;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Booking?>(
      stream: updates ?? BookingRepository.instance.watchOne(booking.id),
      initialData: booking,
      builder: (context, snap) {
        final b = snap.data ?? booking;
        final (String title, String hint) = switch (b.status) {
          BookingStatus.assigned => (
              'Show this at pickup',
              '${b.driverName ?? 'Your driver'} scans it before loading your goods.'
            ),
          BookingStatus.pickedUp || BookingStatus.inTransit => (
              'Pickup checked ✓',
              'Show the same code again at delivery so the driver can confirm it reached you.'
            ),
          BookingStatus.delivered => ('Delivered ✓', 'Both scans are done. This code is no longer needed.'),
          _ => ('Not ready yet', 'Your QR code works once the admin assigns a driver.'),
        };
        final usable = b.isActive;

        return Scaffold(
          appBar: AppBar(title: Text('QR · ${b.code}')),
          body: ListView(padding: const EdgeInsets.all(20), children: [
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Opacity(
                  opacity: usable ? 1 : 0.15,
                  child: QrImageView(
                    data: QrPayload(b.id, b.qrToken).encode(),
                    size: 240,
                    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.navy),
                    dataModuleStyle:
                        const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.navy),
                  ),
                ),
              ),
            ),
            if (usable) ...[
              const SizedBox(height: 18),
              const Text('Camera not working? Tell the driver this code:',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              SelectableText(
                QrCheck.shortCode(b),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, letterSpacing: 6, fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 20),
            SectionCard(
              child: Column(children: [
                _Check('Pickup scan', b.pickupScannedAt != null || BookingProgress.indexOf(b.status) >= 3),
                const SizedBox(height: 8),
                _Check('Delivery scan', b.status == BookingStatus.delivered),
              ]),
            ),
            const SizedBox(height: 12),
            const Text('Never share this code in a phone call or message outside the app.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]),
        );
      },
    );
  }
}

class _Check extends StatelessWidget {
  const _Check(this.label, this.done);

  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
            color: done ? AppColors.successText : AppColors.hint),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
        Text(done ? 'Done' : 'Waiting',
            style: TextStyle(color: done ? AppColors.successText : AppColors.textSecondary)),
      ]);
}
