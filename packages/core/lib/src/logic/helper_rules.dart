/// Suggests how many loading helpers a shipment needs, from its real weight.
/// The admin sees this suggestion on the dashboard and can change it.
class HelperRules {
  HelperRules._();

  static int suggest(double totalKg) {
    if (totalKg < 40) return 0;
    if (totalKg <= 150) return 1;
    if (totalKg <= 400) return 2;
    return 3;
  }
}
