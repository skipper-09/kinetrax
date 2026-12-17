import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'heart_rate_parser.dart';

/// A Bluetooth LE device seen while scanning.
class BleDevice {
  const BleDevice({
    required this.id,
    required this.name,
    required this.rssi,
    required this.advertisesHeartRate,
    this.isHuawei = false,
  });

  final String id;
  final String name;
  final int rssi;

  /// True when the device advertises the standard Heart Rate service (0x180D).
  final bool advertisesHeartRate;

  /// The advertisement carries Huawei's Bluetooth company id (0x027D), so an
  /// unnamed device is still shown: a watch may not advertise its name.
  final bool isHuawei;
}

enum BleReadiness { ready, permissionDenied, permissionBlocked, bluetoothOff }

/// Everything the app needs from Bluetooth LE, behind an interface so the UI
/// and controller can be tested without a radio.
abstract class HeartRateMonitor {
  /// Checks permissions and that Bluetooth is on, asking when needed.
  Future<BleReadiness> ensureReady();

  /// Devices found so far, re-emitted as the list grows. Cancel to stop.
  Stream<List<BleDevice>> scan();

  /// Connects and streams beats per minute. Completes when the device
  /// disconnects; errors if it cannot connect or has no heart-rate service.
  Stream<int> heartRate(String deviceId);

  Future<void> openSettings();
}

class NoHeartRateServiceException implements Exception {
  const NoHeartRateServiceException();

  @override
  String toString() =>
      'Perangkat ini tidak menyediakan layanan detak jantung standar.';
}

class ReactiveBleHeartRateMonitor implements HeartRateMonitor {
  ReactiveBleHeartRateMonitor([FlutterReactiveBle? ble])
    : _ble = ble ?? FlutterReactiveBle();

  final FlutterReactiveBle _ble;

  static final _heartRateService = Uuid.parse('180D');
  static final _heartRateMeasurement = Uuid.parse('2A37');

  @override
  Future<BleReadiness> ensureReady() async {
    final results = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();

    if (results.values.any((s) => s.isPermanentlyDenied)) {
      return BleReadiness.permissionBlocked;
    }
    if (results.values.any((s) => !s.isGranted)) {
      return BleReadiness.permissionDenied;
    }

    final status = await _ble.statusStream
        .firstWhere((s) => s != BleStatus.unknown)
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () => BleStatus.unknown,
        );

    return switch (status) {
      BleStatus.poweredOff => BleReadiness.bluetoothOff,
      BleStatus.unauthorized => BleReadiness.permissionDenied,
      _ => BleReadiness.ready,
    };
  }

  /// Bluetooth SIG company identifier of Huawei Technologies.
  static const _huaweiCompanyId = 0x027D;

  @visibleForTesting
  static bool hasHuaweiCompanyId(List<int> manufacturerData) =>
      manufacturerData.length >= 2 &&
      (manufacturerData[0] | (manufacturerData[1] << 8)) == _huaweiCompanyId;

  @override
  Stream<List<BleDevice>> scan() {
    final found = <String, BleDevice>{};
    final logged = <String>{};

    return _ble
        .scanForDevices(
          withServices: const [],
          scanMode: ScanMode.lowLatency,
          // Wearables do not need GPS; do not demand it for scanning.
          requireLocationServicesEnabled: false,
        )
        .map((d) {
          final advertisesHr = d.serviceUuids.contains(_heartRateService);
          final huawei = hasHuaweiCompanyId(d.manufacturerData);

          if (kDebugMode && logged.add(d.id)) {
            debugPrint(
              '[ble] ${d.id} name="${d.name}" rssi=${d.rssi} '
              'hr=$advertisesHr huawei=$huawei '
              'services=${d.serviceUuids} mfr=${d.manufacturerData}',
            );
          }

          // Plain unnamed devices are noise, but a nameless Huawei device may
          // well be the watch.
          if (d.name.isNotEmpty || advertisesHr || huawei) {
            found[d.id] = BleDevice(
              id: d.id,
              name: d.name.isEmpty
                  ? (huawei
                        ? 'Perangkat Huawei (tanpa nama)'
                        : 'Perangkat tanpa nama')
                  : d.name,
              rssi: d.rssi,
              advertisesHeartRate: advertisesHr,
              isHuawei: huawei || d.name.toUpperCase().contains('HUAWEI'),
            );
          }

          return found.values.toList()..sort(_byRelevance);
        });
  }

  static int _byRelevance(BleDevice a, BleDevice b) {
    if (a.advertisesHeartRate != b.advertisesHeartRate) {
      return a.advertisesHeartRate ? -1 : 1;
    }
    if (a.isHuawei != b.isHuawei) return a.isHuawei ? -1 : 1;
    return b.rssi.compareTo(a.rssi);
  }

  @override
  Stream<int> heartRate(String deviceId) {
    final controller = StreamController<int>();
    StreamSubscription<ConnectionStateUpdate>? connection;
    StreamSubscription<List<int>>? notifications;

    controller.onListen = () {
      connection = _ble
          .connectToDevice(
            id: deviceId,
            connectionTimeout: const Duration(seconds: 20),
          )
          .listen(
            (update) {
              switch (update.connectionState) {
                case DeviceConnectionState.connected:
                  notifications ??= _ble
                      .subscribeToCharacteristic(
                        QualifiedCharacteristic(
                          serviceId: _heartRateService,
                          characteristicId: _heartRateMeasurement,
                          deviceId: deviceId,
                        ),
                      )
                      .listen(
                        (data) {
                          final bpm = parseHeartRate(data);
                          if (isPlausibleHeartRate(bpm)) controller.add(bpm!);
                        },
                        onError: (Object e) {
                          debugPrint('[hr] subscribe failed: $e');
                          controller.addError(
                            const NoHeartRateServiceException(),
                          );
                          controller.close();
                        },
                      );
                case DeviceConnectionState.disconnected:
                  controller.close();
                case DeviceConnectionState.connecting:
                case DeviceConnectionState.disconnecting:
                  break;
              }
            },
            onError: (Object e) {
              debugPrint('[hr] connect failed: $e');
              controller.addError(e);
              controller.close();
            },
          );
    };

    controller.onCancel = () async {
      await notifications?.cancel();
      // Cancelling the connection stream is what disconnects the device.
      await connection?.cancel();
    };

    return controller.stream;
  }

  @override
  Future<void> openSettings() => openAppSettings();
}

final heartRateMonitorProvider = Provider<HeartRateMonitor>(
  (ref) => ReactiveBleHeartRateMonitor(),
);
