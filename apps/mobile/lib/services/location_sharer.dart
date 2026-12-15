import 'dart:async';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Shares the driver's position in `locations/{uid}` while they are online AND have a job.
/// Writes at most every [interval]; stops and removes the position as soon as either is false.
/// Only drivers share: the customer tracks the vehicle, and helpers ride in it.
class LocationSharer {
  LocationSharer(this.me, {this.interval = const Duration(seconds: 15)});

  final AppUser me;
  final Duration interval;

  /// What the driver sees under the online switch, e.g. "Sharing location for CL-1001".
  final ValueNotifier<String?> status = ValueNotifier(null);

  StreamSubscription<Position>? _sub;
  Booking? _job;
  DateTime? _lastWrite;
  bool _starting = false;
  bool _sharing = false;

  /// Every active job in the vehicle; their customers may track it.
  List<Booking> _active = const [];

  String _statusText(Booking job) => _active.length > 1
      ? 'Sharing your location with ${_active.length} customers (Saver run)'
      : 'Sharing your location for ${job.code}';

  /// Call whenever the online switch or the jobs change. Safe to call often.
  /// [job] is the one being driven now; [active] is every assigned / on-the-road job.
  Future<void> sync({required bool online, Booking? job, List<Booking> active = const []}) async {
    final want = me.role == UserRole.driver && online && job != null;
    if (!want) {
      await stop();
      return;
    }
    final ids = {for (final b in active) b.id, job.id};
    final changed = _job?.id != job.id || ids.length != _active.length || !_active.every((b) => ids.contains(b.id));
    _job = job;
    _active = [job, ...active.where((b) => b.id != job.id)];
    if (changed) _lastWrite = null; // write the new job list straight away
    if (_sub != null || _starting) {
      if (changed) status.value = _statusText(job);
      return;
    }
    _starting = true;
    try {
      final problem = await _permissionProblem();
      if (problem != null) {
        status.value = problem;
        return;
      }
      _sub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 20),
      ).listen(_onPosition, onError: (_) => status.value = 'Location unavailable. Check GPS.');
      _sharing = true;
      status.value = _statusText(job);
    } finally {
      _starting = false;
    }
  }

  /// Returns a message if location cannot be used, after asking for permission once.
  Future<String?> _permissionProblem() async {
    if (!await Geolocator.isLocationServiceEnabled()) return 'Turn on GPS so the customer can track you.';
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      return 'Allow location access so the customer can track you.';
    }
    return null;
  }

  void _onPosition(Position p) {
    final job = _job;
    if (job == null) return;
    final now = DateTime.now();
    if (_lastWrite != null && now.difference(_lastWrite!) < interval) return;
    _lastWrite = now;
    LocationRepository.instance
        .update(DriverLocation(
          uid: me.uid,
          name: me.name,
          role: me.role,
          lat: p.latitude,
          lng: p.longitude,
          heading: p.heading,
          speedKmh: p.speed * 3.6,
          vehicleType: me.vehicleType,
          bookingId: job.id,
          bookingCode: job.code,
          bookingIds: [for (final b in _active) b.id],
          customerIds: {for (final b in _active) b.customerId}.toList(),
          updatedAt: now,
        ))
        .catchError((Object _) {});
  }

  /// Stops sharing and removes the position from Firestore.
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _job = null;
    _active = const [];
    status.value = null;
    if (_sharing) {
      _sharing = false;
      try {
        await LocationRepository.instance.clear(me.uid);
      } catch (_) {}
    }
  }

  /// Screen closed: stop the GPS stream. The last position stays and turns "stale" after 10 minutes.
  void dispose() {
    _sub?.cancel();
    status.dispose();
  }
}
