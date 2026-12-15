import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const origin = ArPoint(0, 0, 0);

  test('distance is in centimetres', () {
    expect(origin.distanceCmTo(const ArPoint(0.3, 0.4, 0)), closeTo(50, 0.0001));
    expect(origin.distanceCmTo(const ArPoint(0, 1.2, 0)), closeTo(120, 0.0001));
  });

  test('measures length, width and height in order', () {
    final s = ArMeasureSession();
    expect(s.current, MeasureEdge.length);

    expect(s.tap(origin), TapOutcome.firstPoint);
    expect(s.waitingForSecond, isTrue);
    expect(s.tap(const ArPoint(2.004, 0, 0)), TapOutcome.edgeDone);
    expect(s.sizeOf(MeasureEdge.length), 200);
    expect(s.current, MeasureEdge.width);

    s.tap(origin);
    s.tap(const ArPoint(0, 0, 0.9));
    s.tap(origin);
    expect(s.result, isNull);
    s.tap(const ArPoint(0, 0.8, 0));

    expect(s.isDone, isTrue);
    final r = s.result!;
    expect([r.lengthCm, r.widthCm, r.heightCm], [200, 90, 80]);
    expect(s.tap(origin), TapOutcome.alreadyDone);
  });

  test('ignores points that are too close or too far apart', () {
    final s = ArMeasureSession();
    s.tap(origin);
    expect(s.tap(const ArPoint(0.01, 0, 0)), TapOutcome.tooClose);
    expect(s.tap(const ArPoint(20, 0, 0)), TapOutcome.tooFar);
    expect(s.waitingForSecond, isTrue, reason: 'the first point is kept');
    expect(s.tap(const ArPoint(0.5, 0, 0)), TapOutcome.edgeDone);
    expect(s.sizeOf(MeasureEdge.length), 50);
  });

  test('undo removes a lone first point, then the last edge', () {
    final s = ArMeasureSession();
    s.tap(origin);
    s.tap(const ArPoint(1, 0, 0));
    s.tap(origin);
    s.undo();
    expect(s.waitingForSecond, isFalse);
    expect(s.current, MeasureEdge.width);
    s.undo();
    expect(s.current, MeasureEdge.length);
    expect(s.sizeOf(MeasureEdge.length), isNull);
  });

  test('redo measures one edge again and keeps the others', () {
    final s = ArMeasureSession();
    for (final p in [const ArPoint(1, 0, 0), const ArPoint(0, 0, 0.5), const ArPoint(0, 0.4, 0)]) {
      s.tap(origin);
      s.tap(p);
    }
    s.redo(MeasureEdge.width);
    expect(s.current, MeasureEdge.width);
    expect(s.sizeOf(MeasureEdge.length), 100);
    expect(s.sizeOf(MeasureEdge.height), 40);
    s.tap(origin);
    s.tap(const ArPoint(0, 0, 0.6));
    expect(s.result!.widthCm, 60);
  });
}
