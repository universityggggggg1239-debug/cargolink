import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Live map for the customer: pickup, drop-off and the driver's vehicle.
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key, required this.booking});

  final Booking booking;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _map = MapController();

  /// Lahore, used when nothing has coordinates yet.
  static const _fallbackCenter = LatLng(31.5204, 74.3587);

  static LatLng? _ll(Place p) => p.lat == null || p.lng == null ? null : LatLng(p.lat!, p.lng!);

  static String _ago(DateTime t) {
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 1) return 'just now';
    if (m < 60) return '$m min ago';
    return '${m ~/ 60} h ago';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Booking?>(
      stream: BookingRepository.instance.watchOne(widget.booking.id),
      initialData: widget.booking,
      builder: (context, bSnap) {
        final b = bSnap.data ?? widget.booking;
        final driverId = b.driverId;
        return StreamBuilder<DriverLocation?>(
          // Permission errors (driver now on another job) are shown as "not sharing".
          stream: driverId == null || !b.isActive
              ? Stream.value(null)
              : LocationRepository.instance.watch(driverId).handleError((_) {}),
          builder: (context, lSnap) {
            final loc = lSnap.data;
            final driverHere = loc != null && loc.carries(b.id);
            final pickup = _ll(b.pickup);
            final drop = _ll(b.drop);
            final vehicle = driverHere ? LatLng(loc.lat, loc.lng) : null;
            final points = [pickup, drop, vehicle].whereType<LatLng>().toList();

            return Scaffold(
              appBar: AppBar(title: Text('Track ${b.code}')),
              body: Stack(children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: points.isEmpty ? _fallbackCenter : points.first,
                    initialZoom: 12,
                    initialCameraFit: points.length >= 2
                        ? CameraFit.coordinates(
                            coordinates: points, padding: const EdgeInsets.fromLTRB(50, 50, 50, 220), maxZoom: 16)
                        : null,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.cargolink.cargolink_mobile',
                    ),
                    if (pickup != null && drop != null)
                      PolylineLayer(polylines: [
                        Polyline(points: [pickup, drop], color: AppColors.navy.withValues(alpha: 0.5), strokeWidth: 3),
                      ]),
                    MarkerLayer(markers: [
                      if (pickup != null) _pin(pickup, Icons.trip_origin, AppColors.successText),
                      if (drop != null) _pin(drop, Icons.location_on, AppColors.dangerText),
                      if (vehicle != null)
                        Marker(
                          point: vehicle,
                          width: 46,
                          height: 46,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black26)],
                            ),
                            child: const Icon(Icons.local_shipping, color: Colors.white, size: 22),
                          ),
                        ),
                    ]),
                    SimpleAttributionLayer(builder: (_) => const Text('© OpenStreetMap contributors')),
                  ],
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: _InfoCard(
                    booking: b,
                    location: driverHere ? loc : null,
                    ago: driverHere ? _ago(loc.updatedAt) : null,
                    onCenter: vehicle == null ? null : () => _map.move(vehicle, 15),
                  ),
                ),
              ]),
            );
          },
        );
      },
    );
  }

  static Marker _pin(LatLng p, IconData icon, Color color) => Marker(
        point: p,
        width: 40,
        height: 40,
        child: Icon(icon, color: color, size: 34, shadows: const [Shadow(blurRadius: 4, color: Colors.white)]),
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.booking, required this.location, required this.ago, required this.onCenter});

  final Booking booking;
  final DriverLocation? location;
  final String? ago;
  final VoidCallback? onCenter;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final loc = location;
    final String line;
    if (b.status == BookingStatus.delivered) {
      line = 'Delivered. Tracking has ended.';
    } else if (!b.isActive) {
      line = 'Tracking starts when a driver is assigned.';
    } else if (loc == null) {
      line = '${b.driverName ?? 'The driver'} has not shared a location yet. It appears once they are online.';
    } else {
      final left =
          b.drop.lat == null ? null : Geo.haversineKm(loc.lat, loc.lng, b.drop.lat!, b.drop.lng!) * Geo.roadFactor;
      line = '${loc.isStale() ? 'Last seen' : 'Updated'} $ago'
          '${left == null || b.status == BookingStatus.assigned ? '' : ' · about ${left.toStringAsFixed(0)} km to go'}';
    }

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(b.driverName == null ? b.code : '${b.driverName} · ${b.code}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            StatusChip(b.status),
          ]),
          const SizedBox(height: 8),
          Text(line, style: TextStyle(color: loc?.isStale() == true ? AppColors.pendingText : AppColors.textSecondary)),
          const SizedBox(height: 10),
          StatusProgressBar(status: b.status),
          if (onCenter != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onCenter,
              icon: const Icon(Icons.my_location),
              label: const Text('Show vehicle'),
            ),
          ],
        ]),
      ),
    );
  }
}
