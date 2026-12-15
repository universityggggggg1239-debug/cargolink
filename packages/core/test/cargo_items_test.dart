import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sofa = CargoItem(name: 'Sofa set', lengthCm: 200, widthCm: 90, heightCm: 80, weightKg: 70);
  const chair = CargoItem(name: 'Chair', lengthCm: 50, widthCm: 50, heightCm: 90, weightKg: 8, quantity: 4);

  Booking withItems(List<CargoItem> items) => DemoData.bookings.first.copyWith(items: items);

  test('item labels', () {
    expect(sofa.label, 'Sofa set');
    expect(chair.label, '4 × Chair');
    expect(sofa.sizeLabel, '200 × 90 × 80 cm');
  });

  test('cargo summary for one or several items', () {
    expect(withItems(const []).cargoSummary, 'Cargo');
    expect(withItems(const [chair]).cargoSummary, '4 × Chair');
    expect(withItems(const [sofa, chair]).cargoSummary, 'Sofa set + 1 more');
  });

  test('booking totals add up every item and its quantity', () {
    final b = withItems(const [sofa, chair]);
    expect(b.totalKg, 70 + 4 * 8);
    expect(b.totalVolumeM3, closeTo(1.44 + 4 * 0.225, 1e-9));
  });

  test('the quote for several items is at least the quote for each one', () {
    PriceQuote q(List<CargoItem> items) =>
        PricingEngine.quote(items: items, distanceKm: 12, routeType: RouteType.intraCity);
    final both = q(const [sofa, chair]);
    expect(both.expressPrice, greaterThanOrEqualTo(q(const [sofa]).expressPrice));
    expect(both.expressPrice, greaterThanOrEqualTo(q(const [chair]).expressPrice));
  });

  test('documents: drivers need CNIC and licence, helpers only CNIC', () {
    const driver = AppUser(uid: 'd', name: 'D', email: '', phone: '', role: UserRole.driver, cnicUrl: 'c');
    const helper = AppUser(uid: 'h', name: 'H', email: '', phone: '', role: UserRole.helper, cnicUrl: 'c');
    expect(driver.hasDocuments, isFalse);
    expect(helper.hasDocuments, isTrue);
    final full = AppUser.fromMap('d', {...driver.toMap(), 'licenceUrl': 'l'});
    expect(full.hasDocuments, isTrue);
    expect(full.licenceUrl, 'l');
  });
}
