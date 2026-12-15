import 'package:ar_flutter_plugin_plus/ar_flutter_plugin_plus.dart';
import 'package:ar_flutter_plugin_plus/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin_plus/datatypes/hittest_result_types.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin_plus/models/ar_hittest_result.dart';
import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What the camera view reports back to the measuring screen.
class ArViewEvents {
  const ArViewEvents({required this.onPoint, required this.onNoSurface, required this.onUnavailable});

  /// The user tapped a surface; [ArPoint] is its world position in metres.
  final ValueChanged<ArPoint> onPoint;

  /// The user tapped, but ARCore found no surface there.
  final VoidCallback onNoSurface;

  /// AR cannot run on this phone; the text says why.
  final ValueChanged<String> onUnavailable;
}

/// Builds the camera view. The real one uses ARCore; widget tests pass a fake.
typedef ArViewBuilder = Widget Function(ArViewEvents events);

Widget _liveArView(ArViewEvents events) => _LiveArView(events: events);

/// Measures one cargo item with the phone camera (ARCore): two taps per edge for
/// length, width and height. Pops with a [CargoSize], or null when the customer
/// gives up or AR is not available (the booking form then keeps manual entry).
class ArMeasureScreen extends StatefulWidget {
  const ArMeasureScreen({super.key, this.itemName = '', this.arView = _liveArView, this.supported});

  final String itemName;
  final ArViewBuilder arView;

  /// Overrides the platform check (tests). By default AR runs on Android only.
  final bool? supported;

  @override
  State<ArMeasureScreen> createState() => _ArMeasureScreenState();
}

class _ArMeasureScreenState extends State<ArMeasureScreen> {
  final _session = ArMeasureSession();
  String? _unavailable;
  String? _warning;

  @override
  void initState() {
    super.initState();
    final supported = widget.supported ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
    if (!supported) _unavailable = 'AR measuring needs an Android phone with Google Play Services for AR.';
  }

  void _onPoint(ArPoint p) {
    final outcome = _session.tap(p);
    setState(() {
      _warning = switch (outcome) {
        TapOutcome.tooClose => 'Those two points are almost the same. Tap the other end of the edge.',
        TapOutcome.tooFar => 'That point is too far away. Tap the other end again, closer to the item.',
        _ => null,
      };
    });
    if (outcome == TapOutcome.edgeDone) HapticFeedback.lightImpact();
  }

  void _onNoSurface() => setState(() => _warning = 'No surface found there. Move the phone slowly and tap again.');

  void _onUnavailable(String reason) {
    if (mounted) setState(() => _unavailable = reason);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.itemName.isEmpty ? 'Measure with AR' : 'Measure: ${widget.itemName}';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _unavailable != null
          ? _Unavailable(reason: _unavailable!)
          : Stack(children: [
              Positioned.fill(
                child: widget.arView(
                  ArViewEvents(onPoint: _onPoint, onNoSurface: _onNoSurface, onUnavailable: _onUnavailable),
                ),
              ),
              Positioned(left: 12, right: 12, top: 12, child: _Instructions(session: _session, warning: _warning)),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _ResultPanel(
                  session: _session,
                  onUndo: () => setState(() {
                    _session.undo();
                    _warning = null;
                  }),
                  onRedo: (e) => setState(() {
                    _session.redo(e);
                    _warning = null;
                  }),
                  onUse: () => Navigator.of(context).pop(_session.result),
                ),
              ),
            ]),
    );
  }
}

class _Instructions extends StatelessWidget {
  const _Instructions({required this.session, required this.warning});

  final ArMeasureSession session;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final edge = session.current;
    final String heading;
    final String body;
    if (edge == null) {
      heading = 'All three sides measured';
      body = 'Check the numbers below. Tap a size to measure it again.';
    } else {
      heading = 'Step ${edge.index + 1} of 3 · ${edge.label}';
      body = session.waitingForSecond
          ? 'First point set. Now tap the other end.'
          : '${edge.instruction}\nMove the phone slowly over the floor first until dots appear.';
    }
    return Material(
      color: Colors.black.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(heading, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35)),
          if (warning != null) ...[
            const SizedBox(height: 8),
            Text(warning!, style: const TextStyle(color: Color(0xFFFFC857), fontSize: 13.5, height: 1.35)),
          ],
        ]),
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.session, required this.onUndo, required this.onRedo, required this.onUse});

  final ArMeasureSession session;
  final VoidCallback onUndo;
  final ValueChanged<MeasureEdge> onRedo;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final canUndo = session.waitingForSecond || MeasureEdge.values.any((e) => session.sizeOf(e) != null);
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              for (final e in MeasureEdge.values) ...[
                if (e != MeasureEdge.length) const SizedBox(width: 8),
                Expanded(child: _EdgeBox(edge: e, cm: session.sizeOf(e), active: session.current == e, onTap: onRedo)),
              ],
            ]),
            const SizedBox(height: 6),
            const Text(
              'AR sizes can be a few cm off. Check them on the booking form.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                onPressed: canUndo ? onUndo : null,
                icon: const Icon(Icons.undo),
                label: const Text('Undo'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(label: 'Use this size', onPressed: session.isDone ? onUse : null),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _EdgeBox extends StatelessWidget {
  const _EdgeBox({required this.edge, required this.cm, required this.active, required this.onTap});

  final MeasureEdge edge;
  final double? cm;
  final bool active;
  final ValueChanged<MeasureEdge> onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: cm == null ? null : () => onTap(edge),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.inputFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? AppColors.orange : Colors.transparent, width: 2),
        ),
        child: Column(children: [
          Text(edge.label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            cm == null ? '–' : '${cm!.toStringAsFixed(0)} cm',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ]),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.view_in_ar_outlined, size: 56, color: AppColors.textSecondary),
        const SizedBox(height: 16),
        const Text('AR is not available on this phone',
            textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        const SizedBox(height: 8),
        Text(reason, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        const Text(
          'You can still enter the length, width and height by hand. A measuring tape works fine.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        PrimaryButton(label: 'Enter size by hand', onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }
}

/// The real ARCore camera view.
class _LiveArView extends StatefulWidget {
  const _LiveArView({required this.events});

  final ArViewEvents events;

  @override
  State<_LiveArView> createState() => _LiveArViewState();
}

class _LiveArViewState extends State<_LiveArView> {
  ARSessionManager? _session;

  @override
  void dispose() {
    _session?.dispose();
    super.dispose();
  }

  Future<void> _onCreated(
      ARSessionManager session, ARObjectManager objects, ARAnchorManager anchors, ARLocationManager _) async {
    _session = session;
    session.onPlaneOrPointTap = _onTap;
    try {
      await session.onInitialize(
        showFeaturePoints: true,
        showPlanes: true,
        showAnimatedGuide: false,
        handleTaps: true,
      );
    } on PlatformException catch (e) {
      widget.events.onUnavailable(_reason(e));
    } catch (_) {
      widget.events.onUnavailable('The AR camera could not start.');
    }
  }

  static String _reason(PlatformException e) {
    final m = (e.message ?? '').toLowerCase();
    if (m.contains('not compatible')) return 'This phone does not support ARCore.';
    if (m.contains('not installed') || m.contains('too old')) {
      return 'Install or update "Google Play Services for AR" from the Play Store, then try again.';
    }
    return 'The AR camera could not start (${e.message ?? e.code}).';
  }

  void _onTap(List<ARHitTestResult> hits) {
    if (hits.isEmpty) {
      widget.events.onNoSurface();
      return;
    }
    // Prefer a detected plane (floor, table, box top); otherwise the nearest feature point.
    final hit = hits.firstWhere((h) => h.type == ARHitTestResultType.plane, orElse: () => hits.first);
    final t = hit.worldTransform.getTranslation();
    widget.events.onPoint(ArPoint(t.x, t.y, t.z));
  }

  @override
  Widget build(BuildContext context) {
    return ARView(
      onARViewCreated: _onCreated,
      planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical,
      permissionPromptDescription: 'CargoLink needs the camera to measure your item.',
      permissionPromptButtonText: 'Allow camera',
    );
  }
}
