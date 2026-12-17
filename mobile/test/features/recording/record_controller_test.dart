import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/location/location_service.dart';
import 'package:kinetrax/core/storage/activity_store.dart';
import 'package:kinetrax/core/tracking/track_point.dart';
import 'package:kinetrax/features/recording/application/record_controller.dart';

class FakeLocationService implements LocationService {
  FakeLocationService(this.access);

  LocationAccess access;
  final controller = StreamController<TrackPoint>.broadcast();
  int subscriptions = 0;

  @override
  Future<LocationAccess> ensureAccess() async => access;

  @override
  Stream<TrackPoint> trackStream({required String notificationTitle}) {
    subscriptions++;
    return controller.stream;
  }

  @override
  Future<({double latitude, double longitude})> currentPosition() async =>
      (latitude: 0.0, longitude: 0.0);

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> openLocationSettings() async {}
}

class FakeStore extends ActivityStore {
  final saved = <StoredActivity>[];
  bool failing = false;

  @override
  Future<void> save(StoredActivity activity) async {
    if (failing) throw Exception('disk full');
    saved.add(activity);
  }
}

void main() {
  late FakeLocationService gps;
  late FakeStore store;
  late DateTime now;
  late ProviderContainer container;

  final t0 = DateTime.utc(2026, 12, 17, 6);

  TrackPoint point(double lat, int seconds, {double accuracy = 5}) =>
      TrackPoint(
        latitude: lat,
        longitude: 106.8,
        timestamp: t0.add(Duration(seconds: seconds)),
        accuracyMeters: accuracy,
      );

  setUp(() {
    gps = FakeLocationService(LocationAccess.granted);
    store = FakeStore();
    now = t0;
    container = ProviderContainer(
      overrides: [
        locationServiceProvider.overrideWithValue(gps),
        activityStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
  });

  RecordController controller() =>
      container.read(recordControllerProvider.notifier);
  RecordState state() => container.read(recordControllerProvider);

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  test('does not start without location access and reports why', () async {
    gps.access = LocationAccess.deniedForever;

    await controller().start();

    expect(state().status, RecordStatus.idle);
    expect(state().blockedBy, LocationAccess.deniedForever);
    expect(gps.subscriptions, 0);
  });

  test('records points and updates distance', () async {
    await controller().start();
    expect(state().status, RecordStatus.recording);

    gps.controller.add(point(-6.2000, 0));
    gps.controller.add(point(-6.2001, 5));
    await pump();

    expect(state().route, hasLength(2));
    expect(state().stats.distanceMeters, closeTo(11.1, 0.5));
  });

  test('poor accuracy is shown but not counted', () async {
    await controller().start();

    gps.controller.add(point(-6.2000, 0));
    gps.controller.add(point(-6.2010, 5, accuracy: 150));
    await pump();

    expect(state().latestAccuracyMeters, 150);
    expect(state().route, hasLength(1));
    expect(state().stats.distanceMeters, 0);
  });

  test('pause releases GPS and resume re-subscribes', () async {
    await controller().start();
    expect(gps.subscriptions, 1);

    controller().pause();
    expect(state().status, RecordStatus.paused);

    controller().resume();
    expect(state().status, RecordStatus.recording);
    expect(gps.subscriptions, 2);
  });

  test('finish saves the activity to the local store', () async {
    await controller().start();
    gps.controller.add(point(-6.2000, 0));
    gps.controller.add(point(-6.2001, 5));
    await pump();

    now = t0.add(const Duration(seconds: 5));
    await controller().finish();

    expect(state().status, RecordStatus.finished);
    expect(state().savedActivityId, isNotNull);
    final finished = store.saved.last;
    expect(finished.finished, isTrue);
    expect(finished.synced, isFalse);
    expect(finished.points, hasLength(2));
    expect(finished.distanceMeters, closeTo(11.1, 0.5));
  });

  test('a failed save keeps the data and reports the error', () async {
    await controller().start();
    gps.controller.add(point(-6.2000, 0));
    gps.controller.add(point(-6.2001, 5));
    await pump();

    store.failing = true;
    await controller().finish();

    expect(state().status, RecordStatus.finished);
    expect(state().savedActivityId, isNull);
    expect(state().error, contains('Gagal menyimpan'));
    expect(state().route, hasLength(2));
  });

  test('StoredActivity survives a JSON round trip', () {
    final activity = StoredActivity(
      id: 'act_1',
      sport: container.read(recordControllerProvider).sport,
      startedAt: t0,
      distanceMeters: 1234.5,
      elapsedSeconds: 600,
      movingSeconds: 590,
      points: [point(-6.2, 0)],
    );

    final copy = StoredActivity.fromJson(activity.toJson());
    expect(copy.id, 'act_1');
    expect(copy.distanceMeters, 1234.5);
    expect(copy.points, hasLength(1));
    expect(copy.synced, isFalse);
  });
}
