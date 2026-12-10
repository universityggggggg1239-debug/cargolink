import 'package:cargolink_admin/admin_shell.dart';
import 'package:cargolink_admin/admin_store.dart';
import 'package:cargolink_admin/main.dart';
import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppTheme.useGoogleFonts = false);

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

  test('last seven days counts bookings per day', () {
    final store = AdminStore.demo(); // demo bookings are all on 2026-12-01
    final week = store.lastSevenDays(DateTime(2026, 12, 3));
    expect(week.counts, [0, 0, 0, 0, DemoData.bookings.length, 0, 0]);
    expect(week.labels.length, 7);
  });
}
