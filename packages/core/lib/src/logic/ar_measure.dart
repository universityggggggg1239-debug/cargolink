import 'dart:math' as math;

/// A point in the AR world, in metres (as ARCore reports it).
class ArPoint {
  const ArPoint(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  /// Straight-line distance to [other], in centimetres.
  double distanceCmTo(ArPoint other) {
    final dx = x - other.x, dy = y - other.y, dz = z - other.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz) * 100;
  }
}

/// The three edges measured, in this order.
enum MeasureEdge {
  length('Length', 'Tap one end of the longest side, then the other end.'),
  width('Width', 'Tap one end of the short side, then the other end.'),
  height('Height', 'Tap the floor right next to the item, then the top edge of the item.');

  const MeasureEdge(this.label, this.instruction);
  final String label;
  final String instruction;
}

/// The size an AR measurement gives back to the booking form.
class CargoSize {
  const CargoSize(this.lengthCm, this.widthCm, this.heightCm);

  final double lengthCm;
  final double widthCm;
  final double heightCm;
}

/// What happened when a point was tapped.
enum TapOutcome {
  /// First point of an edge saved; waiting for the second.
  firstPoint,

  /// Second point saved; the edge is measured.
  edgeDone,

  /// The two points were too close together; the second one was ignored.
  tooClose,

  /// The two points were unrealistically far apart; the second one was ignored.
  tooFar,

  /// All three edges are measured already.
  alreadyDone,
}

/// Step-by-step logic of the AR measuring screen. It has no AR or Flutter
/// code, so it can be unit-tested.
///
/// For each edge (length, width, height) the user taps two points; the
/// distance between them is that edge's size, rounded to whole centimetres.
class ArMeasureSession {
  /// Points closer than this are treated as a double tap.
  static const double minCm = 2;

  /// Nothing CargoLink moves is longer than this; a bigger value is a bad hit.
  static const double maxCm = 1500;

  final Map<MeasureEdge, double> _sizes = {};
  ArPoint? _first;

  /// The edge being measured now, or null when all three are done.
  MeasureEdge? get current {
    for (final e in MeasureEdge.values) {
      if (!_sizes.containsKey(e)) return e;
    }
    return null;
  }

  bool get isDone => current == null;

  /// True when the first point of the current edge has been tapped.
  bool get waitingForSecond => _first != null;

  /// Measured size of [edge] in cm, or null if not measured yet.
  double? sizeOf(MeasureEdge edge) => _sizes[edge];

  /// The finished size, or null until all three edges are measured.
  CargoSize? get result => isDone
      ? CargoSize(_sizes[MeasureEdge.length]!, _sizes[MeasureEdge.width]!, _sizes[MeasureEdge.height]!)
      : null;

  TapOutcome tap(ArPoint p) {
    final edge = current;
    if (edge == null) return TapOutcome.alreadyDone;
    final first = _first;
    if (first == null) {
      _first = p;
      return TapOutcome.firstPoint;
    }
    final cm = first.distanceCmTo(p);
    if (cm < minCm) return TapOutcome.tooClose;
    if (cm > maxCm) return TapOutcome.tooFar;
    _sizes[edge] = cm.roundToDouble();
    _first = null;
    return TapOutcome.edgeDone;
  }

  /// Takes back the last step: a lone first point, or else the last measured edge.
  void undo() {
    if (_first != null) {
      _first = null;
      return;
    }
    for (final e in MeasureEdge.values.reversed) {
      if (_sizes.remove(e) != null) return;
    }
  }

  /// Measures [edge] again (and keeps the others).
  void redo(MeasureEdge edge) {
    _sizes.remove(edge);
    _first = null;
  }

  void reset() {
    _sizes.clear();
    _first = null;
  }
}
