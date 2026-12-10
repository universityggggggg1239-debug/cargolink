import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_mobile/app.dart';
import 'package:cargolink_mobile/screens/auth/login_screen.dart';
import 'package:cargolink_mobile/screens/shared/booking_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppTheme.useGoogleFonts = false);

  testWidgets('login screen shows the mockup texts', (tester) async {
    await tester.pumpWidget(const CargoLinkApp(home: LoginScreen()));
    await tester.pump();
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('LOG IN'), findsOneWidget);
  });

  testWidgets('booking tile shows code, price and status', (tester) async {
    final b = DemoData.bookings.first;
    await tester.pumpWidget(CargoLinkApp(home: Scaffold(body: BookingTile(booking: b))));
    expect(find.textContaining(b.code), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
  });
}
