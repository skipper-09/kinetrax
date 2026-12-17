import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/tracking/activity_tracker.dart';
import 'package:kinetrax/core/tracking/track_point.dart';

final _t0 = DateTime.utc(2026, 12, 17, 6);

/// Roughly 11.1 m per 0.0001 degree of latitude.
TrackPoint _p(double lat, int seconds, {double? accuracy = 5}) => TrackPoint(
  latitude: lat,
  longitude: 106.8,
  timestamp: _t0.add(Duration(seconds: seconds)),
  accuracyMeters: accuracy,
);

void main() {
  late ActivityTracker tracker;

  setUp(() {
    tracker = ActivityTracker()..start(_t0);
  });

  test('accumulates distance and moving time while moving', () {
    tracker.addPoint(_p(-6.2000, 0));
    tracker.addPoint(_p(-6.2001, 5)); // ~11 m in 5 s
    tracker.addPoint(_p(-6.2002, 10));

    final stats = tracker.statsAt(_t0.add(const Duration(seconds: 10)));
    expect(stats.distanceMeters, closeTo(22.2, 0.5));
    expect(stats.movingTime, const Duration(seconds: 10));
    expect(stats.elapsed, const Duration(seconds: 10));
  });

  test('drops samples with poor accuracy', () {
    tracker.addPoint(_p(-6.2000, 0));
    final accepted = tracker.addPoint(_p(-6.2005, 5, accuracy: 120));

    expect(accepted, isFalse);
    expect(tracker.statsAt(_t0).distanceMeters, 0);
    expect(tracker.pointCount, 1);
  });

  test('ignores GPS jitter while standing still', () {
    tracker.addPoint(_p(-6.2000, 0));
    tracker.addPoint(_p(-6.200005, 5)); // ~0.5 m

    expect(tracker.statsAt(_t0).distanceMeters, 0);
    expect(tracker.pointCount, 1);
  });

  test('rejects impossible jumps', () {
    tracker.addPoint(_p(-6.2000, 0));
    final accepted = tracker.addPoint(_p(-6.3000, 2)); // ~11 km in 2 s

    expect(accepted, isFalse);
    expect(tracker.statsAt(_t0).distanceMeters, 0);
  });

  test('pause stops time and does not count distance across the gap', () {
    tracker.addPoint(_p(-6.2000, 0));
    tracker.addPoint(_p(-6.2001, 5));
    tracker.pause(_t0.add(const Duration(seconds: 10)));

    // Samples while paused are ignored.
    expect(tracker.addPoint(_p(-6.2050, 20)), isFalse);

    tracker.resume(_t0.add(const Duration(seconds: 70)));
    tracker.addPoint(_p(-6.2100, 71)); // far away, but first point after resume
    tracker.addPoint(_p(-6.2101, 76));

    final stats = tracker.statsAt(_t0.add(const Duration(seconds: 80)));
    // 60 s were paused: 80 - 60 = 20 s elapsed.
    expect(stats.elapsed, const Duration(seconds: 20));
    // ~11 m before the pause + ~11 m after; the long jump is not counted.
    expect(stats.distanceMeters, closeTo(22.2, 0.5));
  });

  test('elapsed freezes while paused', () {
    tracker.pause(_t0.add(const Duration(seconds: 30)));

    final stats = tracker.statsAt(_t0.add(const Duration(minutes: 10)));
    expect(stats.elapsed, const Duration(seconds: 30));
    expect(stats.currentSpeedMps, 0);
  });

  test('finish ends the recording and accepts no more points', () {
    tracker.addPoint(_p(-6.2000, 0));
    tracker.finish(_t0.add(const Duration(seconds: 5)));

    expect(tracker.isFinished, isTrue);
    expect(tracker.addPoint(_p(-6.2001, 6)), isFalse);
  });

  test('TrackPoint survives a JSON round trip', () {
    final point = TrackPoint(
      latitude: -6.2,
      longitude: 106.8,
      timestamp: _t0,
      accuracyMeters: 4.5,
      heartRateBpm: 150,
    );

    final copy = TrackPoint.fromJson(point.toJson());
    expect(copy.latitude, -6.2);
    expect(copy.heartRateBpm, 150);
    expect(copy.timestamp, _t0);
  });
}
