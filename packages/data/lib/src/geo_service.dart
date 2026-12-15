import 'dart:convert';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:http/http.dart' as http;

/// Free map services, no API key:
///  * address search: OpenStreetMap Nominatim (max 1 request per second, so the UI debounces)
///  * road distance: the public OSRM demo server
/// Both fall back gracefully: no suggestions, or the straight-line estimate.
class GeoService {
  GeoService._();
  static final instance = GeoService._();

  /// Nominatim's usage policy asks apps to identify themselves. Generic name, no personal data.
  static const _headers = {'User-Agent': 'CargoLinkStudentApp/0.1 (Flutter)', 'Accept-Language': 'en'};
  static const _timeout = Duration(seconds: 8);

  http.Client _client = http.Client();

  /// Tests can swap in a fake client.
  set client(http.Client c) => _client = c;

  /// Up to 6 places in Pakistan matching [query]. Empty on error or for short queries.
  Future<List<AddressSuggestion>> search(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': q,
      'format': 'jsonv2',
      'addressdetails': '1',
      'countrycodes': 'pk',
      'limit': '6',
    });
    try {
      final res = await _client.get(uri, headers: _headers).timeout(_timeout);
      if (res.statusCode != 200) return const [];
      return Geo.parseNominatim(jsonDecode(res.body) as List<dynamic>);
    } catch (_) {
      return const [];
    }
  }

  /// Road distance between two places with coordinates. Falls back to the straight-line
  /// estimate when routing fails, and returns null if a place has no coordinates.
  Future<RouteDistance?> distance(Place a, Place b) async {
    final estimate = Geo.estimate(a, b);
    if (estimate == null) return null;
    final uri = Uri.https(
      'router.project-osrm.org',
      '/route/v1/driving/${a.lng},${a.lat};${b.lng},${b.lat}',
      {'overview': 'false'},
    );
    try {
      final res = await _client.get(uri, headers: _headers).timeout(_timeout);
      if (res.statusCode != 200) return estimate;
      final km = Geo.parseOsrmKm(jsonDecode(res.body) as Map<String, dynamic>);
      return km == null ? estimate : RouteDistance(km, byRoad: true);
    } catch (_) {
      return estimate;
    }
  }
}
