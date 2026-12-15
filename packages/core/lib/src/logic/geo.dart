import 'dart:math' as math;

import '../models/booking.dart';

/// A search result from the address box.
class AddressSuggestion {
  const AddressSuggestion({required this.label, required this.lat, required this.lng});

  /// Short label, e.g. "Gulberg III, Lahore".
  final String label;
  final double lat;
  final double lng;

  Place toPlace() => Place(address: label, lat: lat, lng: lng);
}

/// Distance between two places plus where the number came from.
class RouteDistance {
  const RouteDistance(this.km, {required this.byRoad});

  final double km;

  /// True when it came from road routing (OSRM); false for the straight-line estimate.
  final bool byRoad;
}

/// Pure geography helpers (no network), unit-tested.
class Geo {
  Geo._();

  /// Roads are longer than a straight line; used when road routing is unavailable.
  static const roadFactor = 1.3;

  /// Great-circle distance in km.
  static double haversineKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a =
        math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  /// Straight line × [roadFactor], or null if either place has no coordinates.
  static RouteDistance? estimate(Place a, Place b) {
    if (a.lat == null || a.lng == null || b.lat == null || b.lng == null) return null;
    return RouteDistance(haversineKm(a.lat!, a.lng!, b.lat!, b.lng!) * roadFactor, byRoad: false);
  }

  /// Parses a Nominatim `/search?format=jsonv2&addressdetails=1` reply.
  static List<AddressSuggestion> parseNominatim(List<dynamic> json) {
    final out = <AddressSuggestion>[];
    for (final e in json) {
      if (e is! Map) continue;
      final lat = double.tryParse('${e['lat']}');
      final lng = double.tryParse('${e['lon']}');
      if (lat == null || lng == null) continue;
      out.add(AddressSuggestion(label: _shortLabel(e), lat: lat, lng: lng));
    }
    return out;
  }

  /// "Gulberg III, Lahore" instead of the full 8-part display name.
  static String _shortLabel(Map<dynamic, dynamic> e) {
    final a = e['address'];
    if (a is Map) {
      final place = a['road'] ?? a['neighbourhood'] ?? a['suburb'] ?? a['quarter'] ?? e['name'];
      final city = a['city'] ?? a['town'] ?? a['village'] ?? a['county'] ?? a['state'];
      final parts = [place, city].whereType<String>().where((s) => s.isNotEmpty).toSet().toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }
    final full = '${e['display_name'] ?? ''}'.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
    return full.take(3).join(', ');
  }

  /// Parses an OSRM `/route/v1/driving/...` reply into km, or null if there is no route.
  static double? parseOsrmKm(Map<String, dynamic> json) {
    if (json['code'] != 'Ok') return null;
    final routes = json['routes'];
    if (routes is! List || routes.isEmpty) return null;
    final meters = (routes.first as Map)['distance'];
    return meters is num ? meters / 1000 : null;
  }
}
