import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/wearable/heart_rate_monitor.dart';
import 'package:kinetrax/features/home/application/home_summary.dart';
import 'package:kinetrax/features/wearable/application/wearable_controller.dart';
import 'package:kinetrax/features/wearable/presentation/wearable_sheet.dart';

const watch = BleDevice(
  id: 'AA:BB',
  name: 'HUAWEI WATCH FIT 5-A8A',
  rssi: -55,
  advertisesHeartRate: true,
);

const speaker = BleDevice(
  id: 'CC:DD',
  name: 'Reno8 SoundBokz',
  rssi: -70,
  advertisesHeartRate: false,
);

class FakeMonitor implements HeartRateMonitor {
  BleReadiness readiness = BleReadiness.ready;
  Object? readinessError;
  final scanController = StreamController<List<BleDevice>>.broadcast();
  final beatControllers = <String, StreamController<int>>{};
  bool scanCancelled = false;
  int settingsOpened = 0;

  StreamController<int> beats(String id) => beatControllers[id]!;

  @override
  Future<BleReadiness> ensureReady() async {
    if (readinessError != null) throw readinessError!;
    return readiness;
  }

  @override
  Stream<List<BleDevice>> scan() => scanController.stream;

  @override
  Stream<int> heartRate(String deviceId) {
    final c = StreamController<int>();
    beatControllers[deviceId] = c;
    return c.stream;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  late FakeMonitor monitor;
  late ProviderContainer container;

  setUp(() {
    monitor = FakeMonitor();
    container = ProviderContainer(
      overrides: [heartRateMonitorProvider.overrideWithValue(monitor)],
    );
    addTearDown(container.dispose);
  });

  WearableController controller() =>
      container.read(wearableControllerProvider.notifier);
  WearableState state() => container.read(wearableControllerProvider);
  Future<void> pump() => Future<void>.delayed(Duration.zero);

  group('scanning', () {
    test('reports Bluetooth being off', () async {
      monitor.readiness = BleReadiness.bluetoothOff;

      await controller().startScan();

      expect(state().status, WearableStatus.error);
      expect(state().message, contains('Bluetooth mati'));
    });

    test(
      'an app built without the Bluetooth plugin says so, not crashes',
      () async {
        monitor.readinessError = MissingPluginException('requestPermissions');

        await controller().startScan();

        expect(state().status, WearableStatus.error);
        expect(state().message, contains('jalankan ulang'));
        expect(state().message, contains('bukan hot reload'));
      },
    );

    test('an unexpected permission error is reported, not thrown', () async {
      monitor.readinessError = StateError('boom');

      await controller().startScan();

      expect(state().status, WearableStatus.error);
      expect(state().message, contains('Tidak bisa memeriksa Bluetooth'));
    });

    test(
      'permission denied can be retried; blocked points to settings',
      () async {
        monitor.readiness = BleReadiness.permissionDenied;
        await controller().startScan();
        expect(state().blockedBySettings, isFalse);
        expect(state().message, contains('Izin Bluetooth'));

        monitor.readiness = BleReadiness.permissionBlocked;
        await controller().startScan();
        expect(state().blockedBySettings, isTrue);

        await controller().openSettings();
        expect(monitor.settingsOpened, 1);
      },
    );

    test(
      'lists devices as they appear and keeps them after stopping',
      () async {
        await controller().startScan();
        expect(state().status, WearableStatus.scanning);

        monitor.scanController.add([watch]);
        await pump();
        monitor.scanController.add([watch, speaker]);
        await pump();
        expect(state().devices, hasLength(2));

        controller().stopScan();

        expect(state().status, WearableStatus.idle);
        expect(state().devices, hasLength(2));
      },
    );
  });

  group('connecting', () {
    test(
      'stays connecting until the first beat, then shows live bpm',
      () async {
        await controller().connect(watch);
        expect(state().status, WearableStatus.connecting);
        expect(container.read(watchStatusProvider), isA<WatchDisconnected>());

        monitor.beats('AA:BB').add(72);
        await pump();

        expect(state().status, WearableStatus.connected);
        expect(state().heartRateBpm, 72);

        final status = container.read(watchStatusProvider);
        expect(status, isA<WatchConnected>());
        expect((status as WatchConnected).snapshot.heartRateBpm, 72);
        expect(status.deviceName, 'HUAWEI WATCH FIT 5-A8A');

        monitor.beats('AA:BB').add(75);
        await pump();
        expect(state().heartRateBpm, 75);
      },
    );

    test('a connection failure is explained, not silent', () async {
      await controller().connect(watch);

      monitor.beats('AA:BB').addError(Exception('GATT 133'));
      await pump();

      expect(state().status, WearableStatus.error);
      expect(state().message, contains('siaran detak jantung'));
      expect(container.read(watchStatusProvider), isA<WatchDisconnected>());
    });

    test(
      'a device without the heart-rate service gets a clear message',
      () async {
        await controller().connect(speaker);

        monitor.beats('CC:DD').addError(const NoHeartRateServiceException());
        await pump();

        expect(state().status, WearableStatus.error);
        expect(state().message, contains('layanan detak jantung standar'));
      },
    );

    test('losing the connection returns to idle with a note', () async {
      await controller().connect(watch);
      monitor.beats('AA:BB').add(70);
      await pump();

      await monitor.beats('AA:BB').close();
      await pump();

      expect(state().status, WearableStatus.idle);
      expect(state().message, contains('terputus'));
      expect(container.read(watchStatusProvider), isA<WatchDisconnected>());
    });

    test('disconnect clears the reading', () async {
      await controller().connect(watch);
      monitor.beats('AA:BB').add(70);
      await pump();

      await controller().disconnect();

      expect(state().status, WearableStatus.idle);
      expect(state().heartRateBpm, isNull);
      expect(container.read(watchStatusProvider), isA<WatchDisconnected>());
    });

    test('beats from a connection the user already left are ignored', () async {
      await controller().connect(watch);
      final old = monitor.beats('AA:BB');

      await controller().connect(speaker);
      old.add(99);
      await pump();

      expect(state().heartRateBpm, isNull);
      expect(state().deviceName, 'Reno8 SoundBokz');
    });
  });

  testWidgets('sheet separates heart-rate broadcasters from other devices', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: WearableSheet())),
      ),
    );

    expect(find.text('Hubungkan smartwatch'), findsOneWidget);
    expect(find.textContaining('HR Data Broadcasts'), findsWidgets);

    await controller().startScan();
    monitor.scanController.add([watch, speaker]);
    await tester.pump();

    expect(find.text('Siaran detak jantung'), findsOneWidget);
    expect(find.text('Perangkat lain di sekitar'), findsOneWidget);
    expect(find.text('HUAWEI WATCH FIT 5-A8A'), findsOneWidget);

    await tester.tap(find.text('HUAWEI WATCH FIT 5-A8A'));
    await tester.pump();
    expect(
      find.textContaining('Menghubungkan ke HUAWEI WATCH FIT 5-A8A'),
      findsOneWidget,
    );

    monitor.beats('AA:BB').add(88);
    await tester.pump();
    expect(find.text('88 bpm'), findsOneWidget);
    expect(find.text('Putuskan'), findsOneWidget);

    // Not awaited on purpose: awaiting a stream cancel never completes under
    // the widget-test fake clock.
    unawaited(controller().disconnect());
    await tester.pump();
  });

  testWidgets('sheet explains when a scan finds no broadcasting device', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: WearableSheet())),
      ),
    );

    await controller().startScan();
    monitor.scanController.add([speaker]);
    await tester.pump();
    controller().stopScan();
    await tester.pump();

    expect(
      find.textContaining('Belum ada perangkat yang menyiarkan'),
      findsOneWidget,
    );
  });
}
