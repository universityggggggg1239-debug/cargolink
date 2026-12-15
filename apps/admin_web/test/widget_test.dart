import 'package:cargolink_admin/admin_shell.dart';
import 'package:cargolink_admin/admin_store.dart';
import 'package:cargolink_admin/main.dart';
import 'package:cargolink_admin/pages/chats_page.dart';
import 'package:cargolink_admin/pages/drivers_page.dart';
import 'package:cargolink_admin/pages/requests_page.dart';
import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppTheme.useGoogleFonts = false);
  group('chats', chatTests);
  group('verification and items', verificationTests);

  testWidgets('dashboard shows stats and latest requests', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(AdminApp(home: AdminShell(store: AdminStore.demo())));
    expect(find.text('New requests'), findsOneWidget);
    expect(find.text('Shipments this week'), findsOneWidget);
    expect(find.text('CL-1042 Hina'), findsOneWidget);
  });

  testWidgets('dashboard shows the new panels', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(AdminApp(home: AdminShell(store: AdminStore.demo())));
    expect(find.text('Active trips'), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Booking pipeline'), findsOneWidget);
    expect(find.text('Booking mix'), findsOneWidget);
    expect(find.text('Vehicle demand'), findsOneWidget);
    expect(find.text('Team on duty'), findsOneWidget);
  });

  testWidgets('customers page lists customers from bookings', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(AdminApp(home: AdminShell(store: AdminStore.demo())));
    await tester.tap(find.text('Customers').first);
    await tester.pumpAndSettle();
    expect(find.text('Hina'), findsOneWidget);
    await tester.tap(find.text('Hina'));
    await tester.pumpAndSettle();
    expect(find.textContaining('CL-1042'), findsWidgets);
  });

  test('store numbers from demo data', () {
    final store = AdminStore.demo(); // 2 pending, 1 approved, 1 rejected
    expect(store.pipeline.first, (BookingStatus.pending, 2));
    expect(store.activeTrips, 0);
    final split = store.modeSplit; // rejected one is left out
    expect(split.saver + split.express, 3);
    expect(store.routeSplit.inter, 1);
    final attention = store.needsAttention(DateTime(2026, 12, 3));
    expect(attention.first.text, contains('waiting more than 2 hours'));
    expect(attention.first.count, 2);
    expect(store.customerSummaries.length, DemoData.bookings.length);
  });

  testWidgets('saver groups: tick bookings and see the vehicle capacity', (tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = AdminStore.demo();
    // demo has one approved Saver booking (CL-1038); approve the pending Saver one too
    final i = store.bookings.indexWhere((b) => b.code == 'CL-1041');
    store.bookings[i] = store.bookings[i].copyWith(status: BookingStatus.approved);
    expect(store.saverQueue.map((b) => b.code), ['CL-1038', 'CL-1041'], reason: 'oldest first');

    await tester.pumpWidget(AdminApp(home: AdminShell(store: store)));
    await tester.tap(find.text('Saver Groups'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for a shared vehicle (2)'), findsOneWidget);

    for (final box in find.byType(Checkbox).evaluate().toList()) {
      await tester.tap(find.byWidget(box.widget));
      await tester.pump();
    }
    expect(find.text('New Saver group · 2 booking(s)'), findsOneWidget);
    expect(find.text('Weight'), findsOneWidget);
    expect(find.text('Space'), findsOneWidget);
    // no verified drivers in demo data, so the group cannot be created yet
    expect(find.textContaining('No verified drivers yet'), findsOneWidget);
  });

  test('last seven days counts bookings per day', () {
    final store = AdminStore.demo(); // demo bookings are all on 2026-12-01
    final week = store.lastSevenDays(DateTime(2026, 12, 3));
    expect(week.counts, [0, 0, 0, 0, DemoData.bookings.length, 0, 0]);
    expect(week.labels.length, 7);
  });
}

void chatTests() {
  ChatMessage msg(String id, String sender, UserRole role, String text, String lang, int minute,
          {Map<String, String> translations = const {}}) =>
      ChatMessage(
        id: id,
        senderId: sender,
        senderName: sender,
        senderRole: role,
        text: text,
        lang: lang,
        createdAt: DateTime(2026, 12, 10, 9, minute),
        translations: translations,
      );

  test('chat threads: one per booking, most recent first, oldest message first', () {
    final store = AdminStore.demo();
    final a = DemoData.bookings[0].id;
    final b = DemoData.bookings[1].id;
    store.messages = [
      (b, msg('3', 'Ali', UserRole.driver, 'On my way', 'en', 3)),
      (a, msg('2', 'Hina', UserRole.customer, 'Thanks', 'en', 2)),
      (a, msg('1', 'Hina', UserRole.customer, 'Call 03001234567', 'en', 1)),
    ];
    final threads = store.chatThreads;
    expect(threads.map((t) => t.bookingId), [b, a]);
    expect(threads[1].messages.map((m) => m.id), ['1', '2']);
    expect(threads[1].flagged, 1);
    expect(threads[0].booking?.id, b);
  });

  testWidgets('chats page shows the conversation with English translations', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = AdminStore.demo();
    final booking = DemoData.bookings[0];
    store.messages = [
      (booking.id, msg('2', 'Ali', UserRole.driver, 'Je suis là', 'fr', 2)),
      (
        booking.id,
        msg('1', 'Hina', UserRole.customer, 'گیٹ پر آئیں', 'ur', 1, translations: {'en': 'Come to the gate'})
      ),
    ];
    await tester.pumpWidget(AdminApp(
      home: Scaffold(body: ChatsPage(store: store, translate: (_, __) async => 'I am here')),
    ));
    await tester.pump();

    expect(find.textContaining(booking.code), findsWidgets);
    expect(find.text('English: Come to the gate'), findsOneWidget);
    await tester.tap(find.text('Translate to English'));
    await tester.pump();
    await tester.pump();
    expect(find.text('English: I am here'), findsOneWidget);
  });
}

void verificationTests() {
  testWidgets('drivers page: missing documents are shown and VERIFY asks for a review', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = AdminStore.demo()
      ..staff = const [
        AppUser(
            uid: 'd1',
            name: 'Kamran Ali',
            email: 'k@test.com',
            phone: '0303',
            role: UserRole.driver,
            vehicleType: VehicleType.suzukiPickup,
            vehiclePlate: 'LEB-77'),
      ];
    await tester.pumpWidget(AdminApp(home: Scaffold(body: DriversPage(store: store))));
    expect(find.text('No documents'), findsOneWidget);
    expect(find.textContaining('1 waiting for verification · 0 with all documents'), findsOneWidget);

    await tester.tap(find.text('VERIFY'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Kamran Ali?'), findsOneWidget);
    expect(find.textContaining('CNIC and Licence not uploaded yet'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Kamran Ali?'), findsNothing);
  });

  testWidgets('requests card lists every cargo item', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = AdminStore.demo();
    store.bookings = [
      store.bookings.first.copyWith(items: const [
        CargoItem(name: 'Sofa set', lengthCm: 200, widthCm: 90, heightCm: 80, weightKg: 70),
        CargoItem(name: 'Chair', lengthCm: 50, widthCm: 50, heightCm: 90, weightKg: 8, quantity: 4),
      ]),
    ];
    await tester.pumpWidget(AdminApp(home: Scaffold(body: RequestsPage(store: store, initialFilter: null))));
    expect(find.text('Cargo (2 items)'), findsOneWidget);
    expect(find.textContaining('4 × Chair, 50 × 50 × 90 cm, 32 kg'), findsOneWidget);
    expect(find.textContaining('Total 102 kg'), findsOneWidget);
  });
}
