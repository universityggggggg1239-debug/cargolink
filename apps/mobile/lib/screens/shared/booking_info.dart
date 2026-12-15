import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

/// Route, cargo and team cards for one booking. Shared by the customer and driver detail screens.
/// Shows names only: phone numbers are never shared between customers and drivers.
class BookingInfoCards extends StatelessWidget {
  const BookingInfoCards({super.key, required this.booking, this.showPrice = true});

  final Booking booking;
  final bool showPrice;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Column(children: [
      SectionCard(
        title: 'Route',
        child: Column(children: [
          InfoLine(Icons.trip_origin, b.pickup.address, color: AppColors.successText),
          InfoLine(Icons.location_on_outlined, b.drop.address, color: AppColors.dangerText),
          InfoLine(Icons.straighten, '${b.distanceKm.toStringAsFixed(0)} km · ${b.routeType.label}'),
        ]),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Cargo',
        child: Column(children: [
          for (final i in b.items)
            InfoLine(
              Icons.inventory_2_outlined,
              '${i.quantity > 1 ? '${i.quantity} × ' : ''}${i.name}\n'
              '${i.lengthCm.toStringAsFixed(0)} × ${i.widthCm.toStringAsFixed(0)} × ${i.heightCm.toStringAsFixed(0)} cm'
              ' · ${i.totalWeightKg.toStringAsFixed(0)} kg',
            ),
          InfoLine(Icons.local_shipping_outlined,
              '${b.suggestedVehicle?.label ?? 'Vehicle'} · ${b.suggestedHelpers} helper(s)'),
        ]),
      ),
      if (showPrice) ...[
        const SizedBox(height: 12),
        SectionCard(
          title: 'Price',
          child: Row(children: [
            Expanded(
              child:
                  Text('${b.mode.label} · ${b.mode.subtitle}', style: const TextStyle(color: AppColors.textSecondary)),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatPkr(b.price), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(b.finalPrice == null ? 'estimate' : 'confirmed by admin',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      SectionCard(
        title: 'Team',
        child: b.driverName == null
            ? const Text('The admin will assign a verified driver and helpers.',
                style: TextStyle(color: AppColors.textSecondary))
            : Column(children: [
                InfoLine(Icons.badge_outlined, 'Driver: ${b.driverName}'),
                for (final h in b.helperNames) InfoLine(Icons.handyman_outlined, 'Helper: $h'),
                if (b.saverGroupId != null)
                  const InfoLine(Icons.groups_outlined,
                      'Shared Saver vehicle: your goods travel with other customers\' goods. Each shipment has its own QR check.',
                      color: AppColors.orange),
              ]),
      ),
    ]);
  }
}

class InfoLine extends StatelessWidget {
  const InfoLine(this.icon, this.text, {super.key, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color ?? AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14.5))),
        ]),
      );
}

/// Small number tile used on the customer and driver home screens.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, required this.icon, required this.color});

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppTheme.cardRadius)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
        Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
      ]),
    );
  }
}

/// Profile tab body (name, phone, chat language, log out). Shared by customers and drivers.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.me, this.subtitle});

  final AppUser me;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      CircleAvatar(
        radius: 30,
        backgroundColor: AppColors.orange,
        child: Text(me.name.isEmpty ? '?' : me.name[0].toUpperCase(),
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(me.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          Text(subtitle ?? me.email, style: const TextStyle(color: AppColors.textSecondary)),
        ]),
      ),
    ]);
  }
}
