import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../services/location_sharer.dart';
import '../shared/booking_info.dart';
import '../shared/booking_tile.dart';
import '../shared/profile_tab.dart';
import 'job_detail_screen.dart';
import 'scan_screen.dart';

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Driver / helper app: Home · Jobs · Profile.
class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key, required this.me, this.jobs});

  final AppUser me;

  /// Jobs assigned to this driver or helper (defaults to Firestore). Tests pass their own stream.
  final Stream<List<Booking>>? jobs;

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  int _tab = 0;
  late final Stream<List<Booking>> _stream = widget.jobs ?? BookingRepository.instance.watchAssigned(widget.me);

  /// Shown straight away when the switch is flipped, until Firestore confirms it.
  bool? _pendingOnline;
  bool get _online => _pendingOnline ?? widget.me.isOnline;

  late final LocationSharer _sharer = LocationSharer(widget.me);

  @override
  void didUpdateWidget(DriverHomeScreen old) {
    super.didUpdateWidget(old);
    // The profile stream delivered the saved value: stop overriding it.
    if (_pendingOnline != null && widget.me.isOnline == _pendingOnline) _pendingOnline = null;
  }

  @override
  void dispose() {
    _sharer.dispose();
    super.dispose();
  }

  /// Start or stop location sharing after this frame (online + current job decide it).
  void _syncLocation(List<Booking>? jobs) {
    if (jobs == null) return;
    final online = _online;
    final job = currentJob(jobs);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sharer.sync(online: online, job: job, active: [
        for (final b in jobs)
          if (b.isActive) b
      ]);
    });
  }

  Future<void> _setOnline(bool v) async {
    setState(() => _pendingOnline = v);
    try {
      await UserRepository.instance.setOnline(widget.me.uid, v);
    } catch (e) {
      if (!mounted) return;
      setState(() => _pendingOnline = null);
      showMessage(context, AuthRepository.friendlyError(e));
    }
  }

  void _open(Booking b) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => JobDetailScreen(job: b, me: widget.me)));

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final roleLine = me.role == UserRole.driver
        ? 'Driver · ${me.vehicleType?.label ?? ''} · ${me.vehiclePlate ?? ''}'
        : 'Loading helper';

    return StreamBuilder<List<Booking>>(
      stream: _stream,
      builder: (context, snap) {
        _syncLocation(snap.data);
        final body = switch (_tab) {
          0 => _HomeTab(
              me: me,
              roleLine: roleLine,
              snap: snap,
              sharingStatus: _sharer.status,
              online: _online,
              onOnline: _setOnline,
              onOpen: _open,
              onSeeAll: () => setState(() => _tab = 1),
            ),
          1 => _JobsTab(snap: snap, onOpen: _open),
          _ => SafeArea(
              child: ProfileTab(
                me: me,
                subtitle: roleLine,
                beforeSignOut: () async {
                  await _sharer.stop();
                  await UserRepository.instance.setOnline(me.uid, false);
                },
                extra: [
                  if (me.role == UserRole.driver)
                    SectionCard(
                      title: 'My vehicle',
                      child: Column(children: [
                        InfoLine(Icons.local_shipping_outlined, me.vehicleType?.label ?? '-'),
                        InfoLine(Icons.pin_outlined, me.vehiclePlate ?? '-'),
                        const InfoLine(Icons.verified_outlined, 'Verified by CargoLink', color: AppColors.successText),
                      ]),
                    ),
                ],
              ),
            ),
        };
        final jobs = snap.data ?? const <Booking>[];
        final canScan = me.role == UserRole.driver &&
            _tab == 0 &&
            jobs.any((b) => b.status == BookingStatus.assigned || b.status == BookingStatus.inTransit);
        return Scaffold(
          body: body,
          floatingActionButton: canScan
              ? FloatingActionButton.extended(
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => ScanScreen(me: me, jobs: jobs))),
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan'),
                )
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            indicatorColor: AppColors.orangeTint,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work), label: 'Jobs'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}

Widget _whenLoaded(AsyncSnapshot<List<Booking>> snap, Widget Function(List<Booking>) builder) {
  if (snap.hasError) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(AuthRepository.friendlyError(snap.error!), style: const TextStyle(color: AppColors.dangerText)),
    );
  }
  if (!snap.hasData) {
    return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
  }
  return builder(snap.data!);
}

/// The job to do now: one already on the road first, otherwise the oldest waiting pickup.
Booking? currentJob(List<Booking> jobs) {
  final moving = jobs.where((b) => b.status == BookingStatus.pickedUp || b.status == BookingStatus.inTransit);
  if (moving.isNotEmpty) return moving.first;
  final waiting = jobs.where((b) => b.status == BookingStatus.assigned).toList();
  return waiting.isEmpty ? null : waiting.last;
}

// ------------------------------------------------------------------ Home

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.me,
    required this.roleLine,
    required this.snap,
    required this.sharingStatus,
    required this.online,
    required this.onOnline,
    required this.onOpen,
    required this.onSeeAll,
  });

  final AppUser me;
  final String roleLine;
  final AsyncSnapshot<List<Booking>> snap;

  /// "Sharing your location for CL-1001", a permission hint, or null.
  final ValueListenable<String?> sharingStatus;
  final bool online;
  final ValueChanged<bool> onOnline;
  final ValueChanged<Booking> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Container(
          color: AppColors.navy,
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [LogoTile(size: 40), SizedBox(width: 10), CargoLinkWordmark(fontSize: 22)]),
            const SizedBox(height: 16),
            Text('Hello, ${me.name.split(' ').first}',
                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
            Text(roleLine, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 14),
            _OnlineSwitch(online: online, onChanged: onOnline),
            ValueListenableBuilder<String?>(
              valueListenable: sharingStatus,
              builder: (context, s, _) => s == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(children: [
                        Icon(s.startsWith('Sharing') ? Icons.my_location : Icons.location_disabled,
                            size: 16, color: s.startsWith('Sharing') ? Colors.white : AppColors.orange),
                        const SizedBox(width: 6),
                        Expanded(child: Text(s, style: const TextStyle(color: Colors.white, fontSize: 13))),
                      ]),
                    ),
            ),
          ]),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverToBoxAdapter(
          child: _whenLoaded(snap, (jobs) {
            final now = DateTime.now();
            final today = jobs.where((b) => _sameDay(b.assignedAt ?? b.createdAt, now)).length;
            final active = jobs.where((b) => b.isActive).length;
            final weekAgo = now.subtract(const Duration(days: 7));
            final doneWeek = jobs
                .where(
                    (b) => b.status == BookingStatus.delivered && (b.deliveryScannedAt ?? b.createdAt).isAfter(weekAgo))
                .length;
            final current = currentJob(jobs);

            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: StatTile(
                      value: '$today', label: "Today's jobs", icon: Icons.today_outlined, color: AppColors.orange),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                      value: '$active',
                      label: 'Active',
                      icon: Icons.local_shipping_outlined,
                      color: AppColors.infoText),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                      value: '$doneWeek', label: 'Done this week', icon: Icons.task_alt, color: AppColors.successText),
                ),
              ]),
              const SizedBox(height: 18),
              const Text('Current job', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              if (current == null)
                SectionCard(
                  child: Column(children: [
                    const SizedBox(height: 8),
                    Icon(online ? Icons.hourglass_empty : Icons.power_settings_new, size: 40, color: AppColors.hint),
                    const SizedBox(height: 10),
                    Text(
                      online
                          ? 'No job right now. The admin will assign one to you soon.'
                          : 'You are offline. Go online so the admin can give you jobs.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                  ]),
                )
              else ...[
                _CurrentJobCard(job: current, onOpen: () => onOpen(current)),
                if (current.saverGroupId != null) ...[
                  const SizedBox(height: 12),
                  SaverRunCard(
                    stops: [
                      for (final b in jobs)
                        if (b.saverGroupId == current.saverGroupId) b
                    ],
                    currentId: current.id,
                    onOpen: onOpen,
                  ),
                ],
              ],
              const SizedBox(height: 18),
              Row(children: [
                const Expanded(
                  child: Text('Upcoming', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                ),
                if (jobs.isNotEmpty) TextButton(onPressed: onSeeAll, child: const Text('All jobs')),
              ]),
              const SizedBox(height: 6),
              ...() {
                // Stops of the current Saver run are already listed in its card.
                final upcoming = jobs
                    .where((b) =>
                        b.status == BookingStatus.assigned &&
                        b.id != current?.id &&
                        (current?.saverGroupId == null || b.saverGroupId != current?.saverGroupId))
                    .take(3)
                    .toList();
                if (upcoming.isEmpty) {
                  return [
                    const Text('Nothing else waiting.', style: TextStyle(color: AppColors.textSecondary)),
                  ];
                }
                return [
                  for (final b in upcoming) ...[
                    BookingTile(booking: b, onTap: () => onOpen(b)),
                    const SizedBox(height: 10)
                  ],
                ];
              }(),
            ]);
          }),
        ),
      ),
    ]);
  }
}

class _OnlineSwitch extends StatelessWidget {
  const _OnlineSwitch({required this.online, required this.onChanged});

  final bool online;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      decoration: BoxDecoration(
        color: online ? AppColors.successText : AppColors.navyLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Icon(online ? Icons.wifi_tethering : Icons.wifi_tethering_off, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(online ? 'You are online' : 'You are offline',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            Text(online ? 'The admin can see you and assign jobs.' : 'Turn on to receive jobs.',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ]),
        ),
        Switch(
          value: online,
          onChanged: onChanged,
          activeThumbColor: Colors.white,
          activeTrackColor: AppColors.orange,
        ),
      ]),
    );
  }
}

class _CurrentJobCard extends StatelessWidget {
  const _CurrentJobCard({required this.job, required this.onOpen});

  final Booking job;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final b = job;
    final cargo = b.cargoSummary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.orange, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${b.code} · $cargo', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          StatusChip(b.status),
        ]),
        const SizedBox(height: 10),
        InfoLine(Icons.trip_origin, b.pickup.address, color: AppColors.successText),
        InfoLine(Icons.location_on_outlined, b.drop.address, color: AppColors.dangerText),
        InfoLine(Icons.person_outline, 'Customer: ${b.customerName.split(' ').first}'),
        InfoLine(Icons.scale_outlined,
            '${b.totalKg.toStringAsFixed(0)} kg · ${b.distanceKm.toStringAsFixed(0)} km · ${b.mode.label}'),
        if (b.helperNames.isNotEmpty) InfoLine(Icons.handyman_outlined, 'Helpers: ${b.helperNames.join(', ')}'),
        const SizedBox(height: 4),
        StatusProgressBar(status: b.status),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Open job', onPressed: onOpen),
      ]),
    );
  }
}

// ------------------------------------------------------------------ Jobs

class _JobsTab extends StatelessWidget {
  const _JobsTab({required this.snap, required this.onOpen});

  final AsyncSnapshot<List<Booking>> snap;
  final ValueChanged<Booking> onOpen;

  @override
  Widget build(BuildContext context) {
    final all = snap.data ?? const <Booking>[];
    final groups = [
      ('Upcoming', all.where((b) => b.status == BookingStatus.assigned).toList(), 'No jobs waiting for pickup.'),
      (
        'Active',
        all.where((b) => b.status == BookingStatus.pickedUp || b.status == BookingStatus.inTransit).toList(),
        'Nothing on the road right now.'
      ),
      ('Done', all.where((b) => b.status == BookingStatus.delivered).toList(), 'No completed jobs yet.'),
    ];
    return DefaultTabController(
      length: groups.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My jobs'),
          bottom: TabBar(
            labelColor: AppColors.navy,
            indicatorColor: AppColors.orange,
            tabs: [for (final g in groups) Tab(text: '${g.$1} (${g.$2.length})')],
          ),
        ),
        body: _whenLoaded(
          snap,
          (_) => TabBarView(children: [
            for (final g in groups)
              g.$2.isEmpty
                  ? Center(child: Text(g.$3, style: const TextStyle(color: AppColors.textSecondary)))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final b in g.$2) ...[
                          BookingTile(booking: b, onTap: () => onOpen(b)),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
          ]),
        ),
      ),
    );
  }
}

/// All stops of one Saver run (several customers' goods in this vehicle).
/// Each stop keeps its own QR code, scanned at its own pickup and drop-off.
class SaverRunCard extends StatelessWidget {
  const SaverRunCard({super.key, required this.stops, required this.currentId, required this.onOpen});

  final List<Booking> stops;
  final String currentId;
  final ValueChanged<Booking> onOpen;

  @override
  Widget build(BuildContext context) {
    final done = stops.where((b) => b.status == BookingStatus.delivered).length;
    final kg = stops.fold<double>(0, (s, b) => s + b.totalKg);
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.groups_outlined, color: AppColors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Saver run · ${stops.length} customers',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Text('$done/${stops.length} delivered', style: const TextStyle(color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 4),
        Text('${kg.toStringAsFixed(0)} kg in total. Scan each customer\'s own QR at their pickup and drop-off.',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: Column(children: [
            for (var i = 0; i < stops.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                onTap: () => onOpen(stops[i]),
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: stops[i].id == currentId ? AppColors.orange : AppColors.inputFill,
                  child: Text('${i + 1}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: stops[i].id == currentId ? Colors.white : AppColors.navy)),
                ),
                title: Text('${stops[i].code} · ${stops[i].customerName.split(' ').first}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${stops[i].pickup.address} → ${stops[i].drop.address}',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: StatusChip(stops[i].status),
              ),
          ]),
        ),
      ]),
    );
  }
}
