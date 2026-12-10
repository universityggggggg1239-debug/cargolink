import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

/// Opens the booking detail panel from the right edge of the screen.
Future<void> showBookingDetail(BuildContext context, Booking booking) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, __) => Align(
      alignment: Alignment.centerRight,
      child: BookingDetailPanel(booking: booking),
    ),
    transitionBuilder: (context, anim, _, child) => SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

/// Everything about one booking: status timeline, route, cargo, prices and team.
class BookingDetailPanel extends StatelessWidget {
  const BookingDetailPanel({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Material(
      color: AppColors.background,
      child: SizedBox(
        width: 440,
        height: double.infinity,
        child: Column(children: [
          Container(
            color: AppColors.navy,
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.code, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                  Text('${b.customerName} · ${b.routeType.label} · ${b.mode.label}',
                      style: const TextStyle(color: Colors.white70)),
                ]),
              ),
              StatusChip(b.status),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              SectionCard(title: 'Progress', child: StatusTimeline(booking: b)),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Route',
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Line(Icons.trip_origin, b.pickup.address),
                  _Line(Icons.location_on_outlined, b.drop.address),
                  _Line(Icons.straighten, '${b.distanceKm.toStringAsFixed(0)} km'),
                ]),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Cargo',
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final i in b.items)
                    _Line(
                      Icons.inventory_2_outlined,
                      '${i.quantity > 1 ? '${i.quantity} × ' : ''}${i.name} · '
                      '${i.lengthCm.toStringAsFixed(0)}×${i.widthCm.toStringAsFixed(0)}×${i.heightCm.toStringAsFixed(0)} cm · '
                      '${i.totalWeightKg.toStringAsFixed(0)} kg${i.measuredByAR ? ' · AR' : ''}',
                    ),
                  _Line(Icons.scale_outlined,
                      'Total ${b.totalKg.toStringAsFixed(0)} kg · ${b.totalVolumeM3.toStringAsFixed(2)} m³'),
                  _Line(Icons.local_shipping_outlined,
                      'Suggested: ${b.suggestedVehicle?.label ?? '-'} · ${b.suggestedHelpers} helper(s)'),
                  if (b.overloadWarning)
                    const _Line(Icons.warning_amber_rounded, 'Heavier than the largest vehicle',
                        color: AppColors.dangerText),
                ]),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Price',
                child: Column(children: [
                  _Pair('Saver', formatPkr(b.priceSaver)),
                  _Pair('Express', formatPkr(b.priceExpress)),
                  const Divider(height: 18),
                  _Pair('${b.mode.label} (${b.finalPrice == null ? 'estimate' : 'final'})', formatPkr(b.price),
                      bold: true),
                ]),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Team',
                child: b.driverName == null
                    ? const Text('Not assigned yet.', style: TextStyle(color: AppColors.textSecondary))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _Line(Icons.local_shipping_outlined, 'Driver: ${b.driverName}'),
                        for (final h in b.helperNames) _Line(Icons.handyman_outlined, 'Helper: $h'),
                      ]),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: 'QR check',
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Pair('Pickup scan', b.pickupScannedAt == null ? 'Not yet' : _fmt(b.pickupScannedAt!)),
                  _Pair('Delivery scan', b.deliveryScannedAt == null ? 'Not yet' : _fmt(b.deliveryScannedAt!)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _fmt(DateTime t) =>
      '${t.day}/${t.month}/${t.year} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text, {this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color ?? AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 14, color: color))),
        ]),
      );
}

class _Pair extends StatelessWidget {
  const _Pair(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(label, style: style.copyWith(color: bold ? null : AppColors.textSecondary))),
        Text(value, style: style),
      ]),
    );
  }
}
