import 'dart:async';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/foundation.dart';

/// Bookings, revenue and labels for each day of a chart range.
typedef DailySeries = ({List<int> counts, List<double> revenue, List<String> labels});

/// One customer row on the Customers page.
class CustomerSummary {
  const CustomerSummary({
    required this.id,
    required this.name,
    required this.email,
    required this.bookings,
    required this.spent,
    required this.lastBooking,
  });

  final String id;
  final String name;
  final String email;

  /// This customer's bookings, newest first.
  final List<Booking> bookings;
  final double spent;
  final DateTime? lastBooking;
}

/// The chat of one booking, oldest message first.
class ChatThread {
  const ChatThread({required this.bookingId, required this.booking, required this.messages});

  final String bookingId;

  /// Null if the booking was deleted.
  final Booking? booking;
  final List<ChatMessage> messages;

  ChatMessage get last => messages.last;

  /// Messages that broke the chat rules (a phone number slipped in), for the admin to notice.
  int get flagged => messages.where((m) => ChatRules.containsPhoneNumber(m.text)).length;
}

/// Where a "Needs attention" row sends the admin.
enum AttentionTarget { requests, drivers }

class AttentionItem {
  const AttentionItem({required this.count, required this.text, required this.target, this.filter});

  final int count;
  final String text;
  final AttentionTarget target;
  final BookingStatus? filter;
}

/// Live dashboard state from Firestore: all bookings, staff, customers and pricing.
class AdminStore extends ChangeNotifier {
  /// Listens to Firestore.
  AdminStore() {
    _subs = [
      BookingRepository.instance.watchAll().listen((v) {
        bookings = v;
        bookingsLoaded = true;
        notifyListeners();
      }, onError: _onError),
      UserRepository.instance.watchStaff().listen((v) {
        staff = v;
        notifyListeners();
      }, onError: _onError),
      UserRepository.instance.watchCustomers().listen((v) {
        customers = v;
        notifyListeners();
      }, onError: _onError),
      LocationRepository.instance.watchAll().listen((v) {
        locations = v;
        notifyListeners();
      }, onError: _onError),
      SaverGroupRepository.instance.watchAll().listen((v) {
        saverGroups = v;
        notifyListeners();
      }, onError: _onError),
      PricingRepository.instance.watch().listen((v) {
        pricing = v;
        notifyListeners();
      }, onError: _onError),
      ChatRepository.instance.watchRecentAll().listen((v) {
        messages = v;
        notifyListeners();
      }, onError: _onError),
    ];
  }

  /// Sample data, no Firebase (used by widget tests).
  AdminStore.demo()
      : bookings = List.of(DemoData.bookings),
        bookingsLoaded = true;

  List<StreamSubscription<Object?>> _subs = [];
  List<Booking> bookings = [];
  bool bookingsLoaded = false;
  List<AppUser> staff = [];
  List<AppUser> customers = [];

  /// Drivers currently sharing their position (live map), freshest first.
  List<DriverLocation> locations = [];

  /// Saver groups, newest first.
  List<SaverGroup> saverGroups = [];
  PricingConfig pricing = PricingConfig.defaults;

  /// Latest chat messages across all bookings, newest first: (bookingId, message).
  List<(String, ChatMessage)> messages = [];

  /// One conversation per booking, the most recently active first.
  List<ChatThread> get chatThreads {
    final byBooking = <String, List<ChatMessage>>{};
    for (final (id, m) in messages) {
      (byBooking[id] ??= []).add(m);
    }
    final bookingById = {for (final b in bookings) b.id: b};
    return [
      for (final e in byBooking.entries)
        ChatThread(
          bookingId: e.key,
          booking: bookingById[e.key],
          messages: e.value.reversed.toList(),
        ),
    ];
  }

  String? error;

  /// Approved Saver bookings waiting to be put in a shared vehicle, oldest first.
  List<Booking> get saverQueue => bookings.where(SaverPlanner.isGroupable).toList().reversed.toList();

  /// The bookings of [g], in the group's order (any that were deleted are skipped).
  List<Booking> bookingsOf(SaverGroup g) {
    final byId = {for (final b in bookings) b.id: b};
    return [
      for (final id in g.bookingIds)
        if (byId[id] != null) byId[id]!
    ];
  }

  Future<String> createSaverGroup({
    required List<Booking> bookings,
    required VehicleType vehicleType,
    required AppUser driver,
    required List<AppUser> helpers,
  }) =>
      SaverGroupRepository.instance
          .create(bookings: bookings, vehicleType: vehicleType, driver: driver, helpers: helpers);

  void _onError(Object e) {
    error = AuthRepository.friendlyError(e);
    notifyListeners();
  }

  // ---------------------------------------------------------------- counts

  int countBy(BookingStatus s) => bookings.where((b) => b.status == s).length;
  int get pendingStaff => staff.where((u) => !u.verified).length;
  int get verifiedDrivers => staff.where((u) => u.verified && u.role == UserRole.driver).length;
  List<AppUser> get verifiedDriverList => staff.where((u) => u.verified && u.role == UserRole.driver).toList();
  List<AppUser> get verifiedHelperList => staff.where((u) => u.verified && u.role == UserRole.helper).toList();

  /// Verified drivers and helpers who switched themselves online in the app.
  List<AppUser> get onlineStaff => staff.where((u) => u.verified && u.isOnline).toList();

  /// Assigned, picked up or in transit.
  int get activeTrips => bookings.where((b) => b.isActive).length;

  /// The normal flow, in order, with how many bookings are at each stage.
  List<(BookingStatus, int)> get pipeline => [
        for (final s in const [
          BookingStatus.pending,
          BookingStatus.approved,
          BookingStatus.assigned,
          BookingStatus.pickedUp,
          BookingStatus.inTransit,
          BookingStatus.delivered,
        ])
          (s, countBy(s)),
      ];

  // ---------------------------------------------------------------- money

  static const _earning = {
    BookingStatus.approved,
    BookingStatus.assigned,
    BookingStatus.pickedUp,
    BookingStatus.inTransit,
    BookingStatus.delivered,
  };

  static bool earns(Booking b) => _earning.contains(b.status);

  Iterable<Booking> get _earningBookings => bookings.where(earns);

  double get revenue => _earningBookings.fold<double>(0, (s, b) => s + b.price);

  double get avgOrderValue {
    final n = _earningBookings.length;
    return n == 0 ? 0 : revenue / n;
  }

  /// Saver vs Express among bookings that were not rejected or cancelled.
  ({int saver, int express, double saverRevenue, double expressRevenue}) get modeSplit {
    final live = bookings.where((b) => b.status != BookingStatus.rejected && b.status != BookingStatus.cancelled);
    final saver = live.where((b) => b.mode == DeliveryMode.saver);
    final express = live.where((b) => b.mode == DeliveryMode.express);
    double rev(Iterable<Booking> l) => l.where(earns).fold<double>(0, (s, b) => s + b.price);
    return (saver: saver.length, express: express.length, saverRevenue: rev(saver), expressRevenue: rev(express));
  }

  ({int intra, int inter}) get routeSplit {
    final live = bookings.where((b) => b.status != BookingStatus.rejected && b.status != BookingStatus.cancelled);
    final inter = live.where((b) => b.routeType == RouteType.interCity).length;
    return (intra: live.length - inter, inter: inter);
  }

  /// How many requests needed each vehicle type, largest first (rejected / cancelled left out).
  List<(VehicleType, int)> get vehicleDemand {
    final counts = <VehicleType, int>{};
    for (final b in bookings) {
      final v = b.suggestedVehicle;
      if (v == null || b.status == BookingStatus.rejected || b.status == BookingStatus.cancelled) continue;
      counts[v] = (counts[v] ?? 0) + 1;
    }
    return [
      for (final v in VehicleType.values)
        if (counts[v] != null) (v, counts[v]!)
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  // ---------------------------------------------------------------- charts

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// Bookings created and revenue earned on each of the last [days] days, oldest first.
  DailySeries daily(int days, [DateTime? now]) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final n = now ?? DateTime.now();
    final dates = [for (var i = days - 1; i >= 0; i--) DateTime(n.year, n.month, n.day - i)];
    return (
      counts: [for (final d in dates) bookings.where((b) => _sameDay(b.createdAt, d)).length],
      revenue: [
        for (final d in dates)
          bookings.where((b) => earns(b) && _sameDay(b.createdAt, d)).fold<double>(0, (s, b) => s + b.price),
      ],
      labels: [for (final d in dates) days <= 7 ? names[d.weekday - 1] : '${d.day}/${d.month}'],
    );
  }

  /// Bookings created on each of the last 7 days, oldest first, with day labels.
  ({List<int> counts, List<String> labels}) lastSevenDays([DateTime? now]) {
    final d = daily(7, now);
    return (counts: d.counts, labels: d.labels);
  }

  // ---------------------------------------------------------------- attention

  /// Things the admin should act on now. Empty when all is in order.
  List<AttentionItem> needsAttention([DateTime? now]) {
    final n = now ?? DateTime.now();
    final pending = bookings.where((b) => b.status == BookingStatus.pending);
    final oldPending = pending.where((b) => n.difference(b.createdAt).inHours >= 2).length;
    final newPending = pending.length - oldPending;
    final unassigned = countBy(BookingStatus.approved);
    final overloaded = bookings
        .where((b) => b.overloadWarning && (b.status == BookingStatus.pending || b.status == BookingStatus.approved))
        .length;

    String s(int c) => c == 1 ? '' : 's';
    return [
      if (oldPending > 0)
        AttentionItem(
            count: oldPending,
            text: 'request${s(oldPending)} waiting more than 2 hours',
            target: AttentionTarget.requests,
            filter: BookingStatus.pending),
      if (newPending > 0)
        AttentionItem(
            count: newPending,
            text: 'new request${s(newPending)} to review',
            target: AttentionTarget.requests,
            filter: BookingStatus.pending),
      if (unassigned > 0)
        AttentionItem(
            count: unassigned,
            text: 'approved booking${s(unassigned)} without a driver',
            target: AttentionTarget.requests,
            filter: BookingStatus.approved),
      if (overloaded > 0)
        AttentionItem(
            count: overloaded,
            text: 'load${s(overloaded)} heavier than the largest vehicle',
            target: AttentionTarget.requests),
      if (pendingStaff > 0)
        AttentionItem(
            count: pendingStaff,
            text: 'driver${s(pendingStaff)} / helper${s(pendingStaff)} waiting for verification',
            target: AttentionTarget.drivers),
    ];
  }

  // ---------------------------------------------------------------- customers

  /// Every customer with their bookings. Customers who booked but whose profile is not loaded
  /// (e.g. demo data) still appear, using the name on the booking.
  List<CustomerSummary> get customerSummaries {
    final byId = <String, List<Booking>>{};
    for (final b in bookings) {
      (byId[b.customerId] ??= []).add(b);
    }
    CustomerSummary make(String id, String name, String email) {
      final list = byId[id] ?? const <Booking>[];
      return CustomerSummary(
        id: id,
        name: name,
        email: email,
        bookings: list,
        spent: list.where(earns).fold<double>(0, (s, b) => s + b.price),
        lastBooking: list.isEmpty ? null : list.first.createdAt,
      );
    }

    final known = {for (final c in customers) c.uid};
    return [
      for (final c in customers) make(c.uid, c.name, c.email),
      for (final id in byId.keys)
        if (!known.contains(id)) make(id, byId[id]!.first.customerName, ''),
    ]..sort((a, b) => (b.lastBooking ?? DateTime(0)).compareTo(a.lastBooking ?? DateTime(0)));
  }

  // ---------------------------------------------------------------- actions

  Future<void> approve(Booking b, DeliveryMode mode) => BookingRepository.instance.approve(b, mode);
  Future<void> reject(Booking b) => BookingRepository.instance.reject(b);
  Future<void> assign(Booking b, AppUser driver, List<AppUser> helpers) =>
      BookingRepository.instance.assign(b, driver, helpers);
  Future<void> setVerified(AppUser u, bool v) => UserRepository.instance.setVerified(u.uid, v);
  Future<void> savePricing(PricingConfig c) => PricingRepository.instance.save(c);

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs = [];
    super.dispose();
  }
}
