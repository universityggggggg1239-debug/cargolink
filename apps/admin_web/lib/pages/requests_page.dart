import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';
import '../widgets/booking_detail_drawer.dart';

/// Every booking request: the admin checks the price, picks Saver or Express, approves or rejects,
/// then assigns a verified driver and helpers.
class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key, required this.store, this.initialFilter = BookingStatus.pending});

  final AdminStore store;

  /// Status chip selected when the page opens (null = All).
  final BookingStatus? initialFilter;

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  late BookingStatus? _filter = widget.initialFilter;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final list = _filter == null ? store.bookings : store.bookings.where((b) => b.status == _filter).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          _FilterChip(label: 'All', selected: _filter == null, onTap: () => setState(() => _filter = null)),
          for (final s in BookingStatus.values)
            _FilterChip(
              label: '${s.label} (${store.countBy(s)})',
              selected: _filter == s,
              onTap: () => setState(() => _filter = s),
            ),
        ]),
        const SizedBox(height: 14),
        if (!store.bookingsLoaded)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Nothing here.', style: TextStyle(color: AppColors.textSecondary))),
          ),
        for (final b in list) ...[
          _RequestCard(key: ValueKey(b.id), booking: b, store: store),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.navy,
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.textPrimary),
        showCheckmark: false,
      );
}

class _RequestCard extends StatefulWidget {
  const _RequestCard({super.key, required this.booking, required this.store});

  final Booking booking;
  final AdminStore store;

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  late DeliveryMode _mode = widget.booking.mode;
  bool _busy = false;

  Future<void> _do(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AuthRepository.friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openAssign() async {
    final result = await showDialog<(AppUser, List<AppUser>)>(
      context: context,
      builder: (_) => AssignDialog(booking: widget.booking, store: widget.store),
    );
    if (result == null) return;
    await _do(() => widget.store.assign(widget.booking, result.$1, result.$2),
        '${widget.booking.code} assigned to ${result.$1.name}');
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final pending = b.status == BookingStatus.pending;
    final shownPrice = pending ? (_mode == DeliveryMode.saver ? b.priceSaver : b.priceExpress) : b.price;
    const muted = TextStyle(color: AppColors.textSecondary);

    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${b.code}  ${b.customerName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          Text(b.routeType.label, style: muted),
          const Spacer(),
          TextButton.icon(
            onPressed: () => showBookingDetail(context, b),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Details'),
          ),
          const SizedBox(width: 6),
          StatusChip(b.status),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 28, runSpacing: 8, children: [
          _Info('Route', '${b.pickup.address} → ${b.drop.address} (${b.distanceKm.toStringAsFixed(0)} km)'),
          if (b.items.isNotEmpty)
            _Info(
              b.items.length == 1 ? 'Cargo' : 'Cargo (${b.items.length} items)',
              [
                    for (final i in b.items)
                      '${i.label}, ${i.sizeLabel}, ${i.totalWeightKg.toStringAsFixed(0)} kg${i.measuredByAR ? ' (AR)' : ''}'
                  ].join('\n') +
                  (b.items.length > 1 ? '\nTotal ${b.totalKg.toStringAsFixed(0)} kg' : ''),
            ),
          _Info('Suggested', '${b.suggestedVehicle?.label ?? '-'} · ${b.suggestedHelpers} helper(s)'),
          _Info('Saver / Express', '${formatPkr(b.priceSaver)} / ${formatPkr(b.priceExpress)}'),
          if (b.driverName != null)
            _Info('Team', '${b.driverName}${b.helperNames.isEmpty ? '' : ' + ${b.helperNames.join(', ')}'}'),
        ]),
        if (b.overloadWarning)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('⚠ Load is more than the largest vehicle can carry.',
                style: TextStyle(color: AppColors.dangerText)),
          ),
        const SizedBox(height: 14),
        Row(children: [
          SizedBox(
            width: 260,
            child: SegmentedToggle(
              options: [for (final m in DeliveryMode.values) m.label],
              selectedIndex: (pending ? _mode : b.mode).index,
              onChanged: (i) {
                if (pending) setState(() => _mode = DeliveryMode.values[i]);
              },
            ),
          ),
          const SizedBox(width: 14),
          Text(formatPkr(shownPrice), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const Spacer(),
          if (_busy)
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
          else if (pending) ...[
            TextButton(
              onPressed: () => _do(() => widget.store.reject(b), '${b.code} rejected'),
              style: TextButton.styleFrom(foregroundColor: AppColors.dangerText),
              child: const Text('Reject'),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 140,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => _do(() => widget.store.approve(b, _mode), '${b.code} approved'),
                child: const Text('APPROVE'),
              ),
            ),
          ] else if (b.saverGroupId != null)
            // Reassigning one booking would split it from its shared vehicle.
            const Chip(
              avatar: Icon(Icons.groups_outlined, size: 18, color: AppColors.orange),
              label: Text('In a Saver group'),
              backgroundColor: AppColors.orangeTint,
              side: BorderSide.none,
            )
          else if (b.status == BookingStatus.approved || b.status == BookingStatus.assigned)
            SizedBox(
              width: 160,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: b.status == BookingStatus.assigned ? AppColors.navy : AppColors.orange,
                ),
                onPressed: _openAssign,
                child: Text(b.status == BookingStatus.assigned ? 'REASSIGN' : 'ASSIGN'),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// Pick one verified driver and the helpers. The suggested number of helpers is pre-ticked.
class AssignDialog extends StatefulWidget {
  const AssignDialog({super.key, required this.booking, required this.store});

  final Booking booking;
  final AdminStore store;

  @override
  State<AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<AssignDialog> {
  AppUser? _driver;
  final Set<String> _helperIds = {};

  @override
  void initState() {
    super.initState();
    final b = widget.booking;
    final drivers = widget.store.verifiedDriverList;
    // Prefer the current driver, else one whose vehicle matches the suggestion.
    _driver = drivers.where((d) => d.uid == b.driverId).firstOrNull ??
        drivers.where((d) => d.vehicleType == b.suggestedVehicle).firstOrNull;
    if (b.helperIds.isNotEmpty) {
      _helperIds.addAll(b.helperIds);
    } else {
      _helperIds.addAll(widget.store.verifiedHelperList.take(b.suggestedHelpers).map((h) => h.uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final drivers = widget.store.verifiedDriverList;
    final helpers = widget.store.verifiedHelperList;

    return AlertDialog(
      title: Text('Assign ${b.code}'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Suggested: ${b.suggestedVehicle?.label ?? '-'} with ${b.suggestedHelpers} helper(s) '
                '· ${b.totalKg.toStringAsFixed(0)} kg'),
            const SizedBox(height: 14),
            const Text('Driver', style: TextStyle(fontWeight: FontWeight.w600)),
            if (drivers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No verified drivers yet. Verify one on the Drivers page.',
                    style: TextStyle(color: AppColors.dangerText)),
              ),
            RadioGroup<String>(
              groupValue: _driver?.uid,
              onChanged: (uid) => setState(() => _driver = drivers.firstWhere((d) => d.uid == uid)),
              child: Column(children: [
                for (final d in drivers)
                  RadioListTile<String>(
                    value: d.uid,
                    dense: true,
                    title: Text(d.name),
                    subtitle: Text('${d.vehicleType?.label ?? '-'} · ${d.vehiclePlate ?? ''}'
                        '${d.vehicleType == b.suggestedVehicle ? '  ✓ matches' : ''}'),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            Text('Helpers (${_helperIds.length} selected, ${b.suggestedHelpers} suggested)',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (helpers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No verified helpers yet.', style: TextStyle(color: AppColors.textSecondary)),
              ),
            for (final h in helpers)
              CheckboxListTile(
                dense: true,
                value: _helperIds.contains(h.uid),
                title: Text(h.name),
                onChanged: (v) => setState(() => v == true ? _helperIds.add(h.uid) : _helperIds.remove(h.uid)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: _driver == null
              ? null
              : () => Navigator.pop(
                    context,
                    (_driver!, helpers.where((h) => _helperIds.contains(h.uid)).toList()),
                  ),
          child: const Text('ASSIGN'),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(fontSize: 14)),
    ]);
  }
}
