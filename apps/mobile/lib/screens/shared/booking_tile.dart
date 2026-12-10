import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

/// One shipment in a list: code, route, price, assigned driver and status chip.
class BookingTile extends StatelessWidget {
  const BookingTile({super.key, required this.booking, this.onTap, this.onLongPress});

  final Booking booking;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    const muted = TextStyle(color: AppColors.textSecondary, fontSize: 13);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${b.code} · ${b.items.isEmpty ? 'Cargo' : b.items.first.name}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 4),
                Text('${b.pickup.address} → ${b.drop.address}', style: muted),
                const SizedBox(height: 4),
                Text('${b.mode.label} · ${formatPkr(b.price)}', style: const TextStyle(fontSize: 13)),
                if (b.driverName != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Driver: ${b.driverName}'
                    '${b.helperNames.isEmpty ? '' : ' · Helpers: ${b.helperNames.join(', ')}'}',
                    style: muted,
                  ),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            StatusChip(b.status),
          ]),
        ),
      ),
    );
  }
}
