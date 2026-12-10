import '../logic/pricing_engine.dart';
import '../models/booking.dart';
import '../models/cargo_item.dart';
import '../models/enums.dart';

/// Sample data used by the UI until Firestore is connected (same names as the mockup).
class DemoData {
  DemoData._();

  static final List<Booking> bookings = [
    _b('1042', 'Hina', 'Gulberg, Lahore', 'DHA, Lahore', 12, BookingStatus.pending, DeliveryMode.express,
        const CargoItem(name: 'Sofa set', lengthCm: 120, widthCm: 80, heightCm: 70, weightKg: 60)),
    _b('1041', 'Usman', 'Johar Town, Lahore', 'Model Town, Lahore', 8, BookingStatus.pending, DeliveryMode.saver,
        const CargoItem(name: 'Fridge', lengthCm: 70, widthCm: 65, heightCm: 170, weightKg: 85)),
    _b('1038', 'Maryam', 'Lahore', 'Faisalabad', 180, BookingStatus.approved, DeliveryMode.saver,
        const CargoItem(name: 'Cartons', lengthCm: 50, widthCm: 40, heightCm: 40, weightKg: 15, quantity: 6),
        inter: true),
    _b('1037', 'Faisal', 'Township, Lahore', 'Bahria Town, Lahore', 20, BookingStatus.rejected,
        DeliveryMode.express,
        const CargoItem(name: 'Washing machine', lengthCm: 60, widthCm: 60, heightCm: 85, weightKg: 70)),
  ];

  /// Shipments per day, Mon → Sun ("Shipments this week" chart).
  static const List<int> shipmentsThisWeek = [9, 13, 10, 16, 12, 19, 8];
  static const List<String> weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static Booking _b(String n, String name, String from, String to, double km, BookingStatus status,
      DeliveryMode mode, CargoItem item,
      {bool inter = false}) {
    final route = inter ? RouteType.interCity : RouteType.intraCity;
    final q = PricingEngine.quote(items: [item], distanceKm: km, routeType: route);
    return Booking(
      id: 'demo$n',
      code: 'CL-$n',
      customerId: 'demo-$name',
      customerName: name,
      routeType: route,
      pickup: Place(address: from),
      drop: Place(address: to),
      distanceKm: km,
      items: [item],
      mode: mode,
      priceSaver: q.saverPrice,
      priceExpress: q.expressPrice,
      status: status,
      createdAt: DateTime(2026, 12, 1),
      qrToken: 'demo-token-$n',
      suggestedVehicle: q.vehicle.type,
      suggestedHelpers: q.helpers,
      overloadWarning: q.overloaded,
    );
  }
}
