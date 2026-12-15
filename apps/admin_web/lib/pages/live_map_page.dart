import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../admin_store.dart';
import '../widgets/booking_detail_drawer.dart';

/// Every driver sharing a location, on an OpenStreetMap map, with the drop-off of their job.
class LiveMapPage extends StatefulWidget {
  const LiveMapPage({super.key, required this.store});

  final AdminStore store;

  @override
  State<LiveMapPage> createState() => _LiveMapPageState();
}

class _LiveMapPageState extends State<LiveMapPage> {
  final _map = MapController();
  String? _selected;

  /// Lahore.
  static const _center = LatLng(31.5204, 74.3587);

  static String _ago(DateTime t) {
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 1) return 'just now';
    if (m < 60) return '$m min ago';
    return '${m ~/ 60} h ago';
  }

  void _focus(DriverLocation l) {
    setState(() => _selected = l.uid);
    _map.move(LatLng(l.lat, l.lng), 14);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final locs = [...store.locations]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final byId = {for (final b in store.bookings) b.id: b};

    final map = ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: _center,
          initialZoom: 11,
          initialCameraFit: locs.length >= 2
              ? CameraFit.coordinates(
                  coordinates: [for (final l in locs) LatLng(l.lat, l.lng)],
                  padding: const EdgeInsets.all(60),
                  maxZoom: 15,
                )
              : null,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.cargolink.admin',
          ),
          MarkerLayer(markers: [
            for (final l in locs)
              if (byId[l.bookingId]?.drop case final drop? when drop.lat != null && drop.lng != null)
                Marker(
                  point: LatLng(drop.lat!, drop.lng!),
                  width: 30,
                  height: 30,
                  child: Tooltip(
                    message: 'Drop-off ${l.bookingCode ?? ''}',
                    child: const Icon(Icons.location_on, color: AppColors.dangerText, size: 28),
                  ),
                ),
            for (final l in locs)
              Marker(
                point: LatLng(l.lat, l.lng),
                width: 150,
                height: 64,
                child: GestureDetector(
                  onTap: () => _focus(l),
                  child: _VehicleMarker(location: l, selected: l.uid == _selected),
                ),
              ),
          ]),
          SimpleAttributionLayer(builder: (_) => const Text('© OpenStreetMap contributors')),
        ],
      ),
    );

    final list = SectionCard(
      title: 'On the road (${locs.where((l) => !l.isStale()).length})',
      padding: const EdgeInsets.all(16),
      child: locs.isEmpty
          ? const Text(
              'No driver is sharing a location. Drivers share automatically while they are online '
              'and have an active job.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          : Material(
              color: Colors.transparent,
              child: Column(children: [
                for (final l in locs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    selected: l.uid == _selected,
                    selectedTileColor: AppColors.orangeTint,
                    onTap: () => _focus(l),
                    leading: CircleAvatar(
                      backgroundColor: l.isStale() ? AppColors.inputFill : AppColors.orange,
                      child: Icon(Icons.local_shipping,
                          color: l.isStale() ? AppColors.textSecondary : Colors.white, size: 20),
                    ),
                    title: Text(l.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${l.bookingCode ?? 'No job'} · ${l.vehicleType?.label ?? 'Vehicle'}\n'
                        '${l.isStale() ? 'Last seen' : 'Updated'} ${_ago(l.updatedAt)}'
                        '${l.speedKmh != null && !l.isStale() ? ' · ${l.speedKmh!.round()} km/h' : ''}'),
                    isThreeLine: true,
                    trailing: byId[l.bookingId] == null
                        ? null
                        : IconButton(
                            tooltip: 'Booking details',
                            icon: const Icon(Icons.open_in_new, size: 18),
                            onPressed: () => showBookingDetail(context, byId[l.bookingId]!),
                          ),
                  ),
              ]),
            ),
    );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1000;
      return Padding(
        padding: const EdgeInsets.all(20),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(flex: 3, child: map),
                const SizedBox(width: 14),
                SizedBox(width: 340, child: SingleChildScrollView(child: list)),
              ])
            : Column(children: [
                Expanded(child: map),
                const SizedBox(height: 14),
                SizedBox(height: 260, child: SingleChildScrollView(child: list)),
              ]),
      );
    });
  }
}

class _VehicleMarker extends StatelessWidget {
  const _VehicleMarker({required this.location, required this.selected});

  final DriverLocation location;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final stale = location.isStale();
    final color = stale ? AppColors.textSecondary : (selected ? AppColors.navy : AppColors.orange);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Text(
          '${location.name.split(' ').first} · ${location.bookingCode ?? ''}',
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 2),
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 5, color: Colors.black26)],
        ),
        child: const Icon(Icons.local_shipping, color: Colors.white, size: 17),
      ),
    ]);
  }
}
