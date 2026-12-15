import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../shared/booking_info.dart';
import '../shared/booking_tile.dart';
import '../shared/profile_tab.dart';
import 'booking_detail_screen.dart';
import 'booking_screen.dart';

/// Still moving through the flow (not delivered, rejected or cancelled).
bool _inProgress(Booking b) => const {
      BookingStatus.pending,
      BookingStatus.approved,
      BookingStatus.assigned,
      BookingStatus.pickedUp,
      BookingStatus.inTransit,
    }.contains(b.status);

bool _stopped(Booking b) => b.status == BookingStatus.rejected || b.status == BookingStatus.cancelled;

/// Customer app: Home · Shipments · Profile.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key, required this.me, this.bookings});

  final AppUser me;

  /// The customer's bookings, newest first (defaults to Firestore). Tests pass their own stream.
  final Stream<List<Booking>>? bookings;

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  int _tab = 0;
  late final Stream<List<Booking>> _stream = widget.bookings ?? BookingRepository.instance.watchMine(widget.me.uid);

  void _openBooking(Booking b) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => BookingDetailScreen(booking: b, me: widget.me)));

  void _book() => Navigator.push(context, MaterialPageRoute(builder: (_) => BookingScreen(me: widget.me)));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Booking>>(
      stream: _stream,
      builder: (context, snap) {
        final body = switch (_tab) {
          0 => _HomeTab(
              me: widget.me,
              snap: snap,
              onBook: _book,
              onOpen: _openBooking,
              onSeeAll: () => setState(() => _tab = 1),
            ),
          1 => _ShipmentsTab(snap: snap, onOpen: _openBooking, onBook: _book),
          _ => SafeArea(child: ProfileTab(me: widget.me)),
        };
        return Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            indicatorColor: AppColors.orangeTint,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Shipments'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}

/// Shows loading / error until bookings arrive, then [builder].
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

// ------------------------------------------------------------------ Home

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.me,
    required this.snap,
    required this.onBook,
    required this.onOpen,
    required this.onSeeAll,
  });

  final AppUser me;
  final AsyncSnapshot<List<Booking>> snap;
  final VoidCallback onBook;
  final ValueChanged<Booking> onOpen;
  final VoidCallback onSeeAll;

  static String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Container(
          color: AppColors.navy,
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              LogoTile(size: 40),
              SizedBox(width: 10),
              CargoLinkWordmark(fontSize: 22),
            ]),
            const SizedBox(height: 16),
            Text('${_greeting()}, ${me.name.split(' ').first}',
                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            const Text('Where are we moving your goods today?', style: TextStyle(color: Colors.white70)),
          ]),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverToBoxAdapter(
          child: _whenLoaded(snap, (bookings) {
            final inProgress = bookings.where(_inProgress).toList();
            final delivered = bookings.where((b) => b.status == BookingStatus.delivered).length;
            final spent = bookings
                .where((b) => !_stopped(b) && b.status != BookingStatus.pending)
                .fold<double>(0, (s, b) => s + b.price);
            final current = inProgress.isEmpty ? null : inProgress.first;

            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: StatTile(
                      value: '${inProgress.length}',
                      label: 'In progress',
                      icon: Icons.local_shipping_outlined,
                      color: AppColors.orange),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                      value: '$delivered', label: 'Delivered', icon: Icons.task_alt, color: AppColors.successText),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                      value: formatThousands(spent),
                      label: 'Spent (PKR)',
                      icon: Icons.payments_outlined,
                      color: AppColors.navy),
                ),
              ]),
              const SizedBox(height: 16),
              if (current != null) ...[
                const Text('Current shipment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                _CurrentShipmentCard(booking: current, onTap: () => onOpen(current)),
                const SizedBox(height: 16),
              ],
              _BookCta(onTap: onBook),
              const SizedBox(height: 20),
              Row(children: [
                const Expanded(
                  child: Text('Recent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                ),
                if (bookings.length > 3) TextButton(onPressed: onSeeAll, child: const Text('See all')),
              ]),
              const SizedBox(height: 6),
              if (bookings.isEmpty)
                const _EmptyState(
                  icon: Icons.inventory_2_outlined,
                  text: 'No shipments yet.\nTap "Book a Shipment" to get a fair price in seconds.',
                ),
              for (final b in bookings.take(3)) ...[
                BookingTile(booking: b, onTap: () => onOpen(b)),
                const SizedBox(height: 10),
              ],
              if (bookings.isEmpty) ...[
                const SizedBox(height: 8),
                const _HowItWorks(),
              ],
            ]);
          }),
        ),
      ),
    ]);
  }
}

class _CurrentShipmentCard extends StatelessWidget {
  const _CurrentShipmentCard({required this.booking, required this.onTap});

  final Booking booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final steps = BookingProgress.steps(b);
    final current = steps.where((s) => s.state == ProgressState.current).firstOrNull;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${b.code} · ${b.cargoSummary}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              StatusChip(b.status),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.trip_origin, size: 16, color: AppColors.successText),
              const SizedBox(width: 6),
              Expanded(child: Text(b.pickup.address, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.location_on_outlined, size: 16, color: AppColors.dangerText),
              const SizedBox(width: 6),
              Expanded(child: Text(b.drop.address, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 12),
            StatusProgressBar(status: b.status),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Text(
                  b.driverName == null ? 'Now: ${current?.label ?? b.status.label}' : 'Driver: ${b.driverName}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ),
              const Text('View', style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
              const Icon(Icons.chevron_right, color: AppColors.orange),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _BookCta extends StatelessWidget {
  const _BookCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.orange,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(18),
          child: Row(children: [
            Icon(Icons.add_box_outlined, color: Colors.white, size: 34),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Book a Shipment',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text('Fair price by size, weight and distance', style: TextStyle(color: Colors.white, fontSize: 13)),
              ]),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
          ]),
        ),
      ),
    );
  }
}

/// Shown to new customers: the four steps of a CargoLink delivery.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (Icons.straighten, 'Enter size and weight', 'Type it in or measure with the camera.'),
      (Icons.verified_outlined, 'Admin confirms the price', 'No bargaining with drivers.'),
      (Icons.groups_outlined, 'Verified driver and helpers', 'Chosen by the weight of your cargo.'),
      (Icons.qr_code_2, 'QR check at pickup and delivery', 'The right goods reach the right person.'),
    ];
    return SectionCard(
      title: 'How CargoLink works',
      child: Column(children: [
        for (final s in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.orangeTint,
                child: Icon(s.$1, color: AppColors.orange, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(s.$3, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Column(children: [
            Icon(icon, size: 44, color: AppColors.hint),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
      );
}

// ------------------------------------------------------------------ Shipments

class _ShipmentsTab extends StatelessWidget {
  const _ShipmentsTab({required this.snap, required this.onOpen, required this.onBook});

  final AsyncSnapshot<List<Booking>> snap;
  final ValueChanged<Booking> onOpen;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final all = snap.data ?? const <Booking>[];
    final groups = [
      ('Active', all.where(_inProgress).toList(), 'No active shipments.'),
      ('Completed', all.where((b) => b.status == BookingStatus.delivered).toList(), 'Nothing delivered yet.'),
      ('Cancelled', all.where(_stopped).toList(), 'No cancelled or rejected requests.'),
    ];
    return DefaultTabController(
      length: groups.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My shipments'),
          bottom: TabBar(
            labelColor: AppColors.navy,
            indicatorColor: AppColors.orange,
            tabs: [for (final g in groups) Tab(text: '${g.$1} (${g.$2.length})')],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: onBook,
          backgroundColor: AppColors.orange,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Book'),
        ),
        body: _whenLoaded(
          snap,
          (_) => TabBarView(children: [
            for (final g in groups)
              g.$2.isEmpty
                  ? _EmptyState(icon: Icons.inbox_outlined, text: g.$3)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                      children: [
                        for (final b in g.$2) ...[
                          BookingTile(
                            booking: b,
                            onTap: () => onOpen(b),
                            onLongPress:
                                b.status == BookingStatus.pending ? () => confirmCancelBooking(context, b) : null,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (g.$1 == 'Active' && g.$2.any((b) => b.status == BookingStatus.pending))
                          const Text('Long-press a pending request to cancel it.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
          ]),
        ),
      ),
    );
  }
}
