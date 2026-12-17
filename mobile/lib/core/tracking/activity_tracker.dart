import 'dart:math' as math;

import 'track_point.dart';

/// Live numbers for a recording.
class TrackingStats {
  const TrackingStats({
    required this.distanceMeters,
    required this.elapsed,
    required this.movingTime,
    required this.currentSpeedMps,
  });

  static const empty = TrackingStats(
    distanceMeters: 0,
    elapsed: Duration.zero,
    movingTime: Duration.zero,
    currentSpeedMps: 0,
  );

  final double distanceMeters;

  /// Time since start, excluding paused periods.
  final Duration elapsed;

  /// Part of [elapsed] spent actually moving.
  final Duration movingTime;
  final double currentSpeedMps;

  double get distanceKm => distanceMeters / 1000;

  double get averageSpeedKmh {
    final seconds = movingTime.inMilliseconds / 1000;
    return seconds <= 0 ? 0 : (distanceMeters / seconds) * 3.6;
  }
}

/// Pure recording logic: no GPS, timers or UI, so it is fully unit-testable.
///
/// Rules that protect against fake distance:
/// - samples with poor accuracy are dropped;
/// - tiny moves (GPS jitter while standing still) are not added;
/// - impossible jumps (speed above [maxSpeedMps]) are dropped;
/// - no distance is counted across a pause.
class ActivityTracker {
  ActivityTracker({
    this.maxAccuracyMeters = 35,
    this.minSegmentMeters = 3,
    this.maxSpeedMps = 30,
    this.movingSpeedMps = 0.5,
  });

  final double maxAccuracyMeters;
  final double minSegmentMeters;
  final double maxSpeedMps;

  /// Below this speed the athlete is considered stopped.
  final double movingSpeedMps;

  final List<TrackPoint> _points = [];
  DateTime? _startedAt;
  DateTime? _pausedAt;
  Duration _pausedTotal = Duration.zero;
  Duration _moving = Duration.zero;
  double _distance = 0;
  double _speed = 0;
  TrackPoint? _last;
  bool _paused = false;
  bool _finished = false;

  List<TrackPoint> get points => List.unmodifiable(_points);
  int get pointCount => _points.length;
  DateTime? get startedAt => _startedAt;
  bool get isStarted => _startedAt != null && !_finished;
  bool get isPaused => _paused;
  bool get isFinished => _finished;

  void start(DateTime now) {
    _startedAt = now;
  }

  void pause(DateTime now) {
    if (!isStarted || _paused) return;
    _paused = true;
    _pausedAt = now;
    _speed = 0;
  }

  void resume(DateTime now) {
    if (!isStarted || !_paused) return;
    _pausedTotal += now.difference(_pausedAt!);
    _pausedAt = null;
    _paused = false;
    // Do not connect the point before the pause to the one after it.
    _last = null;
  }

  void finish(DateTime now) {
    if (!isStarted) return;
    if (_paused) resume(now);
    _finished = true;
    _speed = 0;
  }

  /// Offers a GPS sample. Returns true when it was accepted into the route.
  bool addPoint(TrackPoint point) {
    if (!isStarted || _paused) return false;

    final accuracy = point.accuracyMeters;
    if (accuracy != null && accuracy > maxAccuracyMeters) return false;

    final last = _last;
    if (last == null) {
      _accept(point);
      return true;
    }

    final seconds =
        point.timestamp.difference(last.timestamp).inMilliseconds / 1000;
    if (seconds <= 0) return false;

    final meters = distanceBetween(last, point);
    final speed = meters / seconds;

    if (speed > maxSpeedMps) return false;
    if (meters < minSegmentMeters) {
      _speed = 0;
      return false;
    }

    _distance += meters;
    _speed = speed;
    if (speed >= movingSpeedMps) {
      _moving += Duration(milliseconds: (seconds * 1000).round());
    }
    _accept(point);
    return true;
  }

  void _accept(TrackPoint point) {
    _points.add(point);
    _last = point;
  }

  TrackingStats statsAt(DateTime now) {
    final started = _startedAt;
    if (started == null) return TrackingStats.empty;

    final reference = _paused ? _pausedAt! : now;
    var elapsed = reference.difference(started) - _pausedTotal;
    if (elapsed.isNegative) elapsed = Duration.zero;

    return TrackingStats(
      distanceMeters: _distance,
      elapsed: elapsed,
      movingTime: _moving > elapsed ? elapsed : _moving,
      currentSpeedMps: _paused || _finished ? 0 : _speed,
    );
  }

  /// Great-circle distance in meters (haversine).
  static double distanceBetween(TrackPoint a, TrackPoint b) {
    const earthRadius = 6371000.0;
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.latitude)) *
            math.cos(_rad(b.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadius * math.asin(math.sqrt(h));
  }

  static double _rad(double degrees) => degrees * math.pi / 180;
}
