import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../../../core/sport/sport_type.dart';
import '../../../core/storage/activity_store.dart';
import '../../../core/tracking/activity_tracker.dart';
import '../../../core/tracking/track_point.dart';

enum RecordStatus { idle, starting, recording, paused, finished }

class RecordState {
  const RecordState({
    this.status = RecordStatus.idle,
    this.sport = SportType.cycling,
    this.stats = TrackingStats.empty,
    this.route = const [],
    this.latestAccuracyMeters,
    this.blockedBy,
    this.error,
    this.savedActivityId,
  });

  final RecordStatus status;
  final SportType sport;
  final TrackingStats stats;
  final List<TrackPoint> route;

  /// Accuracy of the most recent GPS sample, accepted or not.
  final double? latestAccuracyMeters;

  /// Set when recording could not start because of location access.
  final LocationAccess? blockedBy;
  final String? error;
  final String? savedActivityId;

  bool get isActive =>
      status == RecordStatus.recording || status == RecordStatus.paused;

  RecordState copyWith({
    RecordStatus? status,
    SportType? sport,
    TrackingStats? stats,
    List<TrackPoint>? route,
    double? latestAccuracyMeters,
    LocationAccess? blockedBy,
    String? error,
    String? savedActivityId,
    bool clearBlocked = false,
    bool clearError = false,
  }) => RecordState(
    status: status ?? this.status,
    sport: sport ?? this.sport,
    stats: stats ?? this.stats,
    route: route ?? this.route,
    latestAccuracyMeters: latestAccuracyMeters ?? this.latestAccuracyMeters,
    blockedBy: clearBlocked ? null : (blockedBy ?? this.blockedBy),
    error: clearError ? null : (error ?? this.error),
    savedActivityId: savedActivityId ?? this.savedActivityId,
  );
}

/// Clock used by recording; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class RecordController extends Notifier<RecordState> {
  static const _autosaveEvery = Duration(seconds: 15);

  ActivityTracker _tracker = ActivityTracker();
  StreamSubscription<TrackPoint>? _gps;
  Timer? _ticker;
  Timer? _autosave;
  String? _id;

  @override
  RecordState build() {
    ref.onDispose(_stopStreams);
    return const RecordState();
  }

  DateTime _now() => ref.read(clockProvider)();

  Future<void> start() async {
    if (state.status == RecordStatus.starting || state.isActive) return;

    final sport = ref.read(selectedSportProvider);
    state = RecordState(status: RecordStatus.starting, sport: sport);

    final service = ref.read(locationServiceProvider);
    final access = await service.ensureAccess();
    if (access != LocationAccess.granted) {
      state = RecordState(sport: sport, blockedBy: access);
      return;
    }

    final now = _now();
    _tracker = ActivityTracker()..start(now);
    _id = 'act_${now.toUtc().millisecondsSinceEpoch}';

    _listenToGps();
    _startTimers();
    state = state.copyWith(status: RecordStatus.recording);
  }

  void pause() {
    if (state.status != RecordStatus.recording) return;
    _tracker.pause(_now());
    _gps?.cancel(); // frees GPS and removes the foreground notification
    _gps = null;
    state = state.copyWith(
      status: RecordStatus.paused,
      stats: _tracker.statsAt(_now()),
    );
    unawaited(_save(finished: false));
  }

  void resume() {
    if (state.status != RecordStatus.paused) return;
    _tracker.resume(_now());
    _listenToGps();
    state = state.copyWith(status: RecordStatus.recording);
  }

  Future<void> finish() async {
    if (!state.isActive) return;

    final now = _now();
    _tracker.finish(now);
    _stopStreams();
    state = state.copyWith(
      status: RecordStatus.finished,
      stats: _tracker.statsAt(now),
      route: _tracker.points,
    );

    try {
      await _save(finished: true);
      state = state.copyWith(savedActivityId: _id);
    } catch (error) {
      // Keep the data in memory and tell the user; never fail silently.
      state = state.copyWith(error: 'Gagal menyimpan aktivitas: $error');
    }
  }

  /// Leaves the summary and returns to the idle screen.
  void reset() {
    if (state.isActive) return;
    state = RecordState(sport: ref.read(selectedSportProvider));
  }

  void _listenToGps() {
    final service = ref.read(locationServiceProvider);
    _gps = service
        .trackStream(notificationTitle: 'KineTrax sedang merekam')
        .listen(
          (point) {
            final accepted = _tracker.addPoint(point);
            state = state.copyWith(
              latestAccuracyMeters: point.accuracyMeters,
              route: accepted ? _tracker.points : null,
              stats: _tracker.statsAt(_now()),
              clearError: true,
            );
          },
          onError: (Object error) {
            debugPrint('[record] gps error: $error');
            state = state.copyWith(
              error: 'Sinyal GPS bermasalah. Rekaman tetap berjalan.',
            );
          },
        );
  }

  void _startTimers() {
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.status == RecordStatus.recording) {
        state = state.copyWith(stats: _tracker.statsAt(_now()));
      }
    });
    _autosave = Timer.periodic(_autosaveEvery, (_) {
      if (state.isActive) unawaited(_save(finished: false));
    });
  }

  void _stopStreams() {
    _gps?.cancel();
    _gps = null;
    _ticker?.cancel();
    _ticker = null;
    _autosave?.cancel();
    _autosave = null;
  }

  Future<void> _save({required bool finished}) async {
    final startedAt = _tracker.startedAt;
    final id = _id;
    if (startedAt == null || id == null) return;

    final stats = _tracker.statsAt(_now());
    try {
      await ref
          .read(activityStoreProvider)
          .save(
            StoredActivity(
              id: id,
              sport: state.sport,
              startedAt: startedAt,
              distanceMeters: stats.distanceMeters,
              elapsedSeconds: stats.elapsed.inSeconds,
              movingSeconds: stats.movingTime.inSeconds,
              points: _tracker.points,
              finished: finished,
            ),
          );
    } catch (error) {
      if (finished) rethrow;
      debugPrint('[record] autosave failed: $error');
    }
  }
}

final recordControllerProvider =
    NotifierProvider<RecordController, RecordState>(RecordController.new);
