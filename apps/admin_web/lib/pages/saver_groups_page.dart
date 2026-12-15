import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';
import '../widgets/booking_detail_drawer.dart';

/// Saver Mode: the admin puts several approved Saver bookings into one vehicle,
/// checks it is not overloaded, and assigns one driver and helpers to all of them.
class SaverGroupsPage extends StatefulWidget {
  const SaverGroupsPage({super.key, required this.store});

  final AdminStore store;

  @override
  State<SaverGroupsPage> createState() => _SaverGroupsPageState();
}

class _SaverGroupsPageState extends State<SaverGroupsPage> {
  final Set<String> _picked = {};
  VehicleType? _vehicle; // null = smallest that fits
  String? _driverId;
  Set<String>? _helperIds; // null = suggested helpers
  bool _saving = false;

  AdminStore get store => widget.store;

  List<Booking> get _selected => [
        for (final b in store.saverQueue)
          if (_picked.contains(b.id)) b
      ];

  void _toggle(Booking b, bool on) => setState(() {
        on ? _picked.add(b.id) : _picked.remove(b.id);
        _helperIds = null; // re-suggest helpers for the new load
      });

  Future<void> _create(List<Booking> selected, VehicleRate vehicle, AppUser driver, List<AppUser> helpers) async {
    setState(() => _saving = true);
    String msg;
    try {
      final code =
          await store.createSaverGroup(bookings: selected, vehicleType: vehicle.type, driver: driver, helpers: helpers);
      msg = '$code created: ${selected.length} bookings assigned to ${driver.name}.';
      _picked.clear();
      _vehicle = null;
      _driverId = null;
      _helperIds = null;
    } catch (e) {
      msg = AuthRepository.friendlyError(e);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final queue = store.saverQueue;
    _picked.removeWhere((id) => !queue.any((b) => b.id == id)); // assigned elsewhere meanwhile
    final selected = _selected;

    final queueCard = SectionCard(
      title: 'Waiting for a shared vehicle (${queue.length})',
      padding: const EdgeInsets.all(16),
      child: queue.isEmpty
          ? const Text(
              'No Saver bookings are waiting. Approved requests in Saver mode appear here.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          : Material(
              color: Colors.transparent,
              child: Column(children: [
                for (final b in queue)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _picked.contains(b.id),
                    onChanged: (v) => _toggle(b, v ?? false),
                    title: Text('${b.code} · ${b.customerName} · ${b.cargoSummary}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${b.pickup.address} → ${b.drop.address}\n'
                        '${b.totalKg.toStringAsFixed(0)} kg · ${b.totalVolumeM3.toStringAsFixed(2)} m³ · '
                        '${b.routeType.label} · ${formatPkr(b.price)}'),
                    isThreeLine: true,
                    secondary: IconButton(
                      tooltip: 'Details',
                      icon: const Icon(Icons.open_in_new, size: 18),
                      onPressed: () => showBookingDetail(context, b),
                    ),
                  ),
              ]),
            ),
    );

    final groupsCard = SectionCard(
      title: 'Saver groups (${store.saverGroups.length})',
      padding: const EdgeInsets.all(16),
      child: store.saverGroups.isEmpty
          ? const Text('No groups yet. Tick two or more bookings above to build one.',
              style: TextStyle(color: AppColors.textSecondary))
          : Column(children: [
              for (final g in store.saverGroups) _GroupTile(group: g, bookings: store.bookingsOf(g)),
            ]),
    );

    final builder = _Builder(
      store: store,
      selected: selected,
      vehicleType: _vehicle,
      driverId: _driverId,
      helperIds: _helperIds,
      saving: _saving,
      onVehicle: (v) => setState(() => _vehicle = v),
      onDriver: (id) => setState(() => _driverId = id),
      onHelpers: (ids) => setState(() => _helperIds = ids),
      onCreate: _create,
    );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1050;
      return ListView(padding: const EdgeInsets.all(20), children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(children: [queueCard, const SizedBox(height: 14), groupsCard])),
            const SizedBox(width: 14),
            SizedBox(width: 400, child: builder),
          ])
        else ...[
          queueCard,
          const SizedBox(height: 14),
          builder,
          const SizedBox(height: 14),
          groupsCard,
        ],
      ]);
    });
  }
}

/// Right-hand panel: vehicle, capacity, driver, helpers, create.
class _Builder extends StatelessWidget {
  const _Builder({
    required this.store,
    required this.selected,
    required this.vehicleType,
    required this.driverId,
    required this.helperIds,
    required this.saving,
    required this.onVehicle,
    required this.onDriver,
    required this.onHelpers,
    required this.onCreate,
  });

  final AdminStore store;
  final List<Booking> selected;
  final VehicleType? vehicleType;
  final String? driverId;
  final Set<String>? helperIds;
  final bool saving;
  final ValueChanged<VehicleType?> onVehicle;
  final ValueChanged<String?> onDriver;
  final ValueChanged<Set<String>> onHelpers;
  final Future<void> Function(List<Booking>, VehicleRate, AppUser, List<AppUser>) onCreate;

  @override
  Widget build(BuildContext context) {
    if (selected.isEmpty) {
      return const SectionCard(
        title: 'New Saver group',
        padding: EdgeInsets.all(16),
        child: Text(
          'Tick the bookings that can travel together (similar route), then choose a vehicle and a driver. '
          'The capacity bar stops you from overloading the vehicle.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    final config = store.pricing;
    final auto = SaverPlanner.smallestFitting(config, selected);
    final vehicle = config.vehicles.firstWhere((v) => v.type == vehicleType, orElse: () => auto);
    final load = SaverPlanner.load(vehicle, selected);
    final mixedRoutes = selected.map((b) => b.routeType).toSet().length > 1;

    final drivers = [...store.verifiedDriverList]
      ..sort((a, b) => (b.vehicleType == vehicle.type ? 1 : 0).compareTo(a.vehicleType == vehicle.type ? 1 : 0));
    final driver = drivers.where((d) => d.uid == driverId).firstOrNull;
    final helpers = store.verifiedHelperList;
    final chosenHelpers = helperIds ?? helpers.take(load.helpers).map((h) => h.uid).toSet();

    return SectionCard(
      title: 'New Saver group · ${selected.length} booking(s)',
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Vehicle', style: TextStyle(fontWeight: FontWeight.w600)),
        DropdownButton<VehicleType>(
          isExpanded: true,
          value: vehicle.type,
          items: [
            for (final v in config.vehicles)
              DropdownMenuItem(
                value: v.type,
                child: Text('${v.type.label} · up to ${v.maxKg.toStringAsFixed(0)} kg, ${v.maxVolumeM3} m³'
                    '${v.type == auto.type ? '  (smallest that fits)' : ''}'),
              ),
          ],
          onChanged: onVehicle,
        ),
        const SizedBox(height: 10),
        _CapacityBar(label: 'Weight', used: load.kg, max: vehicle.maxKg, unit: 'kg', share: load.kgShare),
        const SizedBox(height: 8),
        _CapacityBar(label: 'Space', used: load.m3, max: vehicle.maxVolumeM3, unit: 'm³', share: load.m3Share),
        if (!load.fits)
          const _Warning('Too much for this vehicle. Choose a bigger one or untick a booking.', danger: true),
        if (mixedRoutes) const _Warning('These bookings mix intra-city and inter-city routes.'),
        const SizedBox(height: 14),
        const Text('Driver', style: TextStyle(fontWeight: FontWeight.w600)),
        if (drivers.isEmpty) const _Warning('No verified drivers yet. Verify one on the Drivers page.', danger: true),
        RadioGroup<String>(
          groupValue: driver?.uid,
          onChanged: onDriver,
          child: Column(children: [
            for (final d in drivers)
              RadioListTile<String>(
                value: d.uid,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(d.name),
                subtitle: Text('${d.vehicleType?.label ?? '-'} · ${d.vehiclePlate ?? ''}'
                    '${d.vehicleType == vehicle.type ? '  ✓ matches' : ''}${d.isOnline ? '  · online' : ''}'),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Text('Helpers (${chosenHelpers.length} selected, ${load.helpers} suggested by weight)',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        if (helpers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text('No verified helpers yet.', style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final h in helpers)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: chosenHelpers.contains(h.uid),
            title: Text(h.name),
            onChanged: (v) {
              final next = {...chosenHelpers};
              v == true ? next.add(h.uid) : next.remove(h.uid);
              onHelpers(next);
            },
          ),
        const SizedBox(height: 14),
        if (saving)
          const Center(child: CircularProgressIndicator())
        else
          PrimaryButton(
            label: 'Create group & assign',
            onPressed: selected.length < 2 || !load.fits || driver == null
                ? null
                : () => onCreate(selected, vehicle, driver, [
                      for (final h in helpers)
                        if (chosenHelpers.contains(h.uid)) h
                    ]),
          ),
        if (selected.length < 2)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Pick at least two bookings to share a vehicle.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
      ]),
    );
  }
}

class _CapacityBar extends StatelessWidget {
  const _CapacityBar(
      {required this.label, required this.used, required this.max, required this.unit, required this.share});

  final String label;
  final double used;
  final double max;
  final String unit;
  final double share;

  @override
  Widget build(BuildContext context) {
    final color = share > 1 ? AppColors.dangerText : (share > 0.8 ? AppColors.pendingText : AppColors.successText);
    final fmt = unit == 'kg' ? (double v) => v.toStringAsFixed(0) : (double v) => v.toStringAsFixed(2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
        Text('${fmt(used)} / ${fmt(max)} $unit · ${(share * 100).round()}%',
            style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: share.clamp(0, 1).toDouble(),
          minHeight: 10,
          backgroundColor: AppColors.inputFill,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      ),
    ]);
  }
}

class _Warning extends StatelessWidget {
  const _Warning(this.text, {this.danger = false});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: danger ? AppColors.dangerText : AppColors.pendingText),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 13, color: danger ? AppColors.dangerText : AppColors.pendingText)),
          ),
        ]),
      );
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.bookings});

  final SaverGroup group;
  final List<Booking> bookings;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final delivered = bookings.where((b) => b.status == BookingStatus.delivered).length;
    final done = bookings.isNotEmpty && delivered == bookings.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(g.code, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(width: 10),
          Expanded(
            child: Text('${g.vehicleType.label} · ${g.driverName}'
                '${g.helperNames.isEmpty ? '' : ' + ${g.helperNames.join(', ')}'}'),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: done ? AppColors.successTint : AppColors.infoTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(done ? 'Completed' : '$delivered/${bookings.length} delivered',
                style: TextStyle(color: done ? AppColors.successText : AppColors.infoText, fontSize: 12.5)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('${g.totalKg.toStringAsFixed(0)} kg · ${g.totalM3.toStringAsFixed(2)} m³',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in bookings)
            ActionChip(
              onPressed: () => showBookingDetail(context, b),
              backgroundColor: b.status.tint,
              side: BorderSide.none,
              label: Text('${b.code} · ${b.customerName.split(' ').first} · ${b.status.label}',
                  style: TextStyle(color: b.status.textColor, fontSize: 12.5)),
            ),
        ]),
      ]),
    );
  }
}
