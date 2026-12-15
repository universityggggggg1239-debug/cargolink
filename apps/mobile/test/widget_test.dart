import 'dart:typed_data';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_mobile/app.dart';
import 'package:cargolink_mobile/screens/auth/documents_card.dart';
import 'package:cargolink_mobile/screens/auth/login_screen.dart';
import 'package:cargolink_mobile/screens/auth/pending_verification_screen.dart';
import 'package:cargolink_mobile/screens/customer/ar_measure_screen.dart';
import 'package:cargolink_mobile/screens/customer/booking_detail_screen.dart';
import 'package:cargolink_mobile/screens/customer/booking_screen.dart';
import 'package:cargolink_mobile/screens/customer/customer_home_screen.dart';
import 'package:cargolink_mobile/screens/driver/driver_home_screen.dart';
import 'package:cargolink_mobile/screens/customer/shipment_qr_screen.dart';
import 'package:cargolink_mobile/screens/driver/job_detail_screen.dart';
import 'package:cargolink_mobile/screens/driver/scan_screen.dart';
import 'package:cargolink_mobile/screens/shared/address_search_field.dart';
import 'package:cargolink_mobile/screens/shared/booking_tile.dart';
import 'package:cargolink_mobile/screens/shared/chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  setUp(() => AppTheme.useGoogleFonts = false);

  testWidgets('login screen shows the mockup texts', (tester) async {
    await tester.pumpWidget(const CargoLinkApp(home: LoginScreen()));
    await tester.pump();
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('LOG IN'), findsOneWidget);
  });

  const me =
      AppUser(uid: 'demo-Hina', name: 'Hina Khan', email: 'hina@test.com', phone: '0300', role: UserRole.customer);

  testWidgets('customer home shows stats, current shipment and tabs', (tester) async {
    final bookings = [
      DemoData.bookings[2].copyWith(status: BookingStatus.assigned, driverName: 'Ali'),
      ...DemoData.bookings,
    ];
    await tester.pumpWidget(CargoLinkApp(home: CustomerHomeScreen(me: me, bookings: Stream.value(bookings))));
    await tester.pump();

    expect(find.textContaining('Hina'), findsWidgets);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Current shipment'), findsOneWidget);
    expect(find.textContaining('Driver: Ali'), findsWidgets);

    await tester.tap(find.text('Shipments'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Active ('), findsOneWidget);
    expect(find.textContaining('Cancelled (1)'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Chat language'), findsOneWidget);
  });

  testWidgets('new customer sees how it works', (tester) async {
    await tester.pumpWidget(CargoLinkApp(home: CustomerHomeScreen(me: me, bookings: Stream.value(const []))));
    await tester.pump();
    expect(find.text('How CargoLink works'), findsOneWidget);
  });

  testWidgets('booking detail shows timeline and cancel for pending', (tester) async {
    final b = DemoData.bookings.first; // pending
    await tester.pumpWidget(CargoLinkApp(home: BookingDetailScreen(booking: b, me: me, updates: Stream.value(b))));
    await tester.pump();
    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Delivered'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Cancel request'), 200);
    expect(find.text('Cancel request'), findsOneWidget);
  });

  const driver = AppUser(
    uid: 'd1',
    name: 'Ali Raza',
    email: 'ali@test.com',
    phone: '0301',
    role: UserRole.driver,
    verified: true,
    vehicleType: VehicleType.loaderRickshaw,
    vehiclePlate: 'LEA-1234',
  );
  const helper =
      AppUser(uid: 'h1', name: 'Bilal', email: 'b@test.com', phone: '0302', role: UserRole.helper, verified: true);

  final assigned = DemoData.bookings[0].copyWith(status: BookingStatus.assigned, driverId: 'd1', driverName: 'Ali');
  final inTransit = DemoData.bookings[1].copyWith(status: BookingStatus.inTransit, driverId: 'd1', driverName: 'Ali');
  final delivered = DemoData.bookings[2].copyWith(status: BookingStatus.delivered, driverId: 'd1', driverName: 'Ali');

  testWidgets('driver home: offline switch, stats and current job', (tester) async {
    await tester.pumpWidget(
        CargoLinkApp(home: DriverHomeScreen(me: driver, jobs: Stream.value([assigned, inTransit, delivered]))));
    await tester.pump();

    expect(find.text('You are offline'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Current job'), findsOneWidget);
    // a job already on the road comes before a waiting pickup
    expect(find.textContaining(inTransit.code), findsWidgets);
    expect(find.text('OPEN JOB'), findsOneWidget);

    await tester.tap(find.text('Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming (1)'), findsOneWidget);
    expect(find.text('Done (1)'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('My vehicle'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('My vehicle'), findsOneWidget);
  });

  testWidgets('driver sees all stops of a Saver run', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = DemoData.bookings[2].copyWith(status: BookingStatus.pickedUp, driverId: 'd1', saverGroupId: 'g1');
    final b = DemoData.bookings[1].copyWith(status: BookingStatus.assigned, driverId: 'd1', saverGroupId: 'g1');
    final other = DemoData.bookings[0].copyWith(status: BookingStatus.assigned, driverId: 'd1');
    await tester.pumpWidget(CargoLinkApp(home: DriverHomeScreen(me: driver, jobs: Stream.value([a, b, other]))));
    await tester.pump();

    expect(find.text('Saver run · 2 customers'), findsOneWidget);
    expect(find.text('0/2 delivered'), findsOneWidget);
    // the other (non-group) job is still listed under Upcoming
    expect(find.textContaining(other.code), findsOneWidget);
  });

  testWidgets('driver with no jobs is told to go online', (tester) async {
    await tester.pumpWidget(CargoLinkApp(home: DriverHomeScreen(me: driver, jobs: Stream.value(const []))));
    await tester.pump();
    expect(find.textContaining('Go online so the admin can give you jobs'), findsOneWidget);
  });

  testWidgets('job detail: driver gets the next action, helper does not', (tester) async {
    await tester
        .pumpWidget(CargoLinkApp(home: JobDetailScreen(job: assigned, me: driver, updates: Stream.value(assigned))));
    await tester.pump();
    expect(find.text('Go to pickup'), findsOneWidget);
    expect(find.text('SCAN QR AT PICKUP'), findsOneWidget);

    await tester
        .pumpWidget(CargoLinkApp(home: JobDetailScreen(job: assigned, me: helper, updates: Stream.value(assigned))));
    await tester.pump();
    expect(find.text('SCAN QR AT PICKUP'), findsNothing);
    expect(find.textContaining('The driver scans'), findsOneWidget);
  });

  testWidgets('customer QR screen shows the QR and the short code', (tester) async {
    await tester.pumpWidget(CargoLinkApp(home: ShipmentQrScreen(booking: assigned, updates: Stream.value(assigned))));
    await tester.pump();
    expect(find.text('Show this at pickup'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text(QrCheck.shortCode(assigned)), findsOneWidget);
  });

  testWidgets('driver types the code: pickup is saved', (tester) async {
    final saved = <(String, ScanStep)>[];
    await tester.pumpWidget(CargoLinkApp(
      home: ScanScreen(
        me: driver,
        jobs: [assigned],
        expected: assigned,
        camera: false,
        save: (b, step) async => saved.add((b.id, step)),
      ),
    ));
    await tester.tap(find.text('Type the code instead'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), QrCheck.shortCode(assigned));
    await tester.tap(find.text('CHECK'));
    await tester.pumpAndSettle();

    expect(saved, [(assigned.id, ScanStep.pickup)]);
    expect(find.text('Pickup confirmed'), findsOneWidget);
  });

  testWidgets('driver types a wrong code: refused, nothing saved', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(CargoLinkApp(
      home: ScanScreen(
        me: driver,
        jobs: [assigned],
        expected: assigned,
        camera: false,
        save: (b, _) async => saved.add(b.id),
      ),
    ));
    await tester.tap(find.text('Type the code instead'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'XXXXXX');
    await tester.tap(find.text('CHECK'));
    await tester.pumpAndSettle();

    expect(saved, isEmpty);
    expect(find.text('Scan refused'), findsOneWidget);
    expect(find.text('SCAN AGAIN'), findsOneWidget);
  });

  testWidgets('address search shows suggestions after a pause and picks one', (tester) async {
    final controller = TextEditingController();
    AddressSuggestion? picked;
    final queries = <String>[];
    await tester.pumpWidget(CargoLinkApp(
      home: Scaffold(
        body: AddressSearchField(
          controller: controller,
          hint: 'Pickup address',
          icon: Icons.trip_origin,
          onPicked: (s) => picked = s,
          onEdited: () {},
          search: (q) async {
            queries.add(q);
            return const [AddressSuggestion(label: 'Gulberg III, Lahore', lat: 31.51, lng: 74.34)];
          },
        ),
      ),
    ));
    await tester.enterText(find.byType(TextField), 'Gul');
    await tester.enterText(find.byType(TextField), 'Gulberg');
    await tester.pump(const Duration(milliseconds: 800));
    expect(queries, ['Gulberg'], reason: 'typing is debounced into one search');
    await tester.pump();
    await tester.tap(find.text('Gulberg III, Lahore'));
    await tester.pump();
    expect(picked?.lat, 31.51);
    expect(controller.text, 'Gulberg III, Lahore');
  });

  group('chat', () {
    final urduMsg = ChatMessage(
      id: 'm1',
      senderId: 'demo-Hina',
      senderName: 'Hina',
      senderRole: UserRole.customer,
      text: 'میں گیٹ پر ہوں',
      lang: 'ur',
      createdAt: DateTime(2026, 12, 10, 9, 30),
    );

    testWidgets('driver reads the customer in English and can see the original', (tester) async {
      final asked = <(String, ChatLanguage)>[];
      await tester.pumpWidget(CargoLinkApp(
        home: ChatScreen(
          booking: assigned,
          me: driver,
          voiceInput: false,
          messages: Stream.value([urduMsg]),
          translate: (text, to) async {
            asked.add((text, to));
            return 'I am at the gate';
          },
          send: (_, __) async {},
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(asked, [(urduMsg.text, ChatLanguage.english)]);
      expect(find.text('I am at the gate'), findsOneWidget);
      await tester.tap(find.text('Show original'));
      await tester.pump();
      expect(find.text(urduMsg.text), findsOneWidget);
      expect(find.text('Show translation'), findsOneWidget);
    });

    testWidgets('a cached translation is used without asking Gemini again', (tester) async {
      var calls = 0;
      await tester.pumpWidget(CargoLinkApp(
        home: ChatScreen(
          booking: assigned,
          me: driver,
          voiceInput: false,
          messages: Stream.value([
            ChatMessage(
              id: urduMsg.id,
              senderId: urduMsg.senderId,
              senderName: urduMsg.senderName,
              senderRole: urduMsg.senderRole,
              text: urduMsg.text,
              lang: urduMsg.lang,
              createdAt: urduMsg.createdAt,
              translations: const {'en': 'I am at the gate'},
            ),
          ]),
          translate: (_, __) async {
            calls++;
            return 'x';
          },
          send: (_, __) async {},
        ),
      ));
      await tester.pump();
      expect(calls, 0);
      expect(find.text('I am at the gate'), findsOneWidget);
    });

    testWidgets('phone numbers are refused, normal messages are sent', (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(CargoLinkApp(
        home: ChatScreen(
          booking: assigned,
          me: me,
          voiceInput: false,
          messages: Stream.value(const []),
          translate: (_, __) async => null,
          send: (text, _) async => sent.add(text),
        ),
      ));
      await tester.pump();
      expect(find.textContaining('No messages yet'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Call me on 0300-1234567');
      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      expect(sent, isEmpty);
      expect(find.textContaining('phone numbers cannot be shared'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Please come at 5 pm');
      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      expect(sent, ['Please come at 5 pm']);
    });
  });

  testWidgets('new driver uploads the CNIC on the waiting screen', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const newDriver = AppUser(
        uid: 'd9', name: 'Kamran Ali', email: 'k@test.com', phone: '0303', role: UserRole.driver, verified: false);
    final saved = <DocKind>[];
    await tester.pumpWidget(CargoLinkApp(
      home: PendingVerificationScreen(
        me: newDriver,
        documents: DocumentsCard(
          me: newDriver,
          pick: (_) async => Uint8List.fromList(const [1, 2, 3]),
          save: (kind, _) async => saved.add(kind),
        ),
      ),
    ));
    expect(find.textContaining('Step 1: upload your documents'), findsOneWidget);
    expect(find.text('CNIC (front side)'), findsOneWidget);
    expect(find.text('Driving licence'), findsOneWidget);
    expect(find.text('Needed'), findsNWidgets(2));

    await tester.tap(find.text('Add photo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(saved, [DocKind.cnic]);
    expect(find.text('Uploaded'), findsOneWidget);
    expect(find.text('Needed'), findsOneWidget);
  });

  testWidgets('helper only needs the CNIC', (tester) async {
    await tester.pumpWidget(const CargoLinkApp(home: Scaffold(body: DocumentsCard(me: helper))));
    expect(find.text('CNIC (front side)'), findsOneWidget);
    expect(find.text('Driving licence'), findsNothing);
  });

  testWidgets('customer adds a second cargo item', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CargoLinkApp(home: BookingScreen(me: me, pricing: Stream.value(PricingConfig.defaults))));
    await tester.pump();

    expect(find.text('Item 1'), findsNothing, reason: 'no numbers while there is one item');
    await tester.tap(find.text('Add another item'));
    await tester.pump();
    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('Item 2'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Weight per piece (kg)').first, '50');
    await tester.enterText(find.widgetWithText(TextField, 'Weight per piece (kg)').last, '10');
    await tester.tap(find.byTooltip('More').last);
    await tester.pump();
    expect(find.text('2 items · 70 kg in total'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove item 2'));
    await tester.pump();
    expect(find.text('Item 2'), findsNothing);
  });

  testWidgets('AR screen measures three edges and returns the size', (tester) async {
    late ArViewEvents events;
    CargoSize? result;
    await tester.pumpWidget(CargoLinkApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await Navigator.of(context).push<CargoSize>(MaterialPageRoute(
              builder: (_) => ArMeasureScreen(
                itemName: 'Sofa',
                supported: true,
                arView: (e) {
                  events = e;
                  return const ColoredBox(color: Colors.black);
                },
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Measure: Sofa'), findsOneWidget);
    expect(find.text('Step 1 of 3 · Length'), findsOneWidget);

    const o = ArPoint(0, 0, 0);
    for (final p in [const ArPoint(2, 0, 0), const ArPoint(0, 0, 0.9), const ArPoint(0, 0.8, 0)]) {
      events.onPoint(o);
      await tester.pump();
      events.onPoint(p);
      await tester.pump();
    }
    expect(find.text('All three sides measured'), findsOneWidget);
    expect(find.text('200 cm'), findsOneWidget);
    expect(find.text('90 cm'), findsOneWidget);

    await tester.tap(find.text('USE THIS SIZE'));
    await tester.pumpAndSettle();
    expect([result!.lengthCm, result!.widthCm, result!.heightCm], [200, 90, 80]);
  });

  testWidgets('AR screen falls back to manual entry without ARCore', (tester) async {
    await tester.pumpWidget(CargoLinkApp(
      home: ArMeasureScreen(
        supported: true,
        arView: (e) {
          WidgetsBinding.instance.addPostFrameCallback((_) => e.onUnavailable('This phone does not support ARCore.'));
          return const SizedBox();
        },
      ),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('AR is not available on this phone'), findsOneWidget);
    expect(find.text('This phone does not support ARCore.'), findsOneWidget);
    expect(find.text('ENTER SIZE BY HAND'), findsOneWidget);
  });

  testWidgets('booking form fills the size from AR', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? askedFor;
    await tester.pumpWidget(CargoLinkApp(
      home: BookingScreen(
        me: me,
        pricing: Stream.value(PricingConfig.defaults),
        measure: (_, name) async {
          askedFor = name;
          return const CargoSize(120, 60, 45);
        },
      ),
    ));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Item name, e.g. Sofa set'), 'Table');
    await tester.tap(find.text('Scan with AR'));
    await tester.pump();

    expect(askedFor, 'Table');
    expect(find.text('Measured with AR'), findsOneWidget);
    expect(find.widgetWithText(TextField, '120'), findsOneWidget);
    expect(find.widgetWithText(TextField, '60'), findsOneWidget);
    expect(find.widgetWithText(TextField, '45'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '45'), '50');
    await tester.pump();
    expect(find.text('Measured with AR'), findsNothing, reason: 'changed by hand');
  });

  testWidgets('booking tile shows code, price and status', (tester) async {
    final b = DemoData.bookings.first;
    await tester.pumpWidget(CargoLinkApp(home: Scaffold(body: BookingTile(booking: b))));
    expect(find.textContaining(b.code), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
  });
}
