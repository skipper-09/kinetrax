import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/wearable/heart_rate_monitor.dart';

enum WearableStatus { idle, scanning, connecting, connected, error }

class WearableState {
  const WearableState({
    this.status = WearableStatus.idle,
    this.devices = const [],
    this.deviceName,
    this.heartRateBpm,
    this.message,
    this.blockedBySettings = false,
  });

  final WearableStatus status;
  final List<BleDevice> devices;
  final String? deviceName;

  /// Latest reading; null until the first beat arrives.
  final int? heartRateBpm;
  final String? message;

  /// The user must change app permissions in system settings.
  final bool blockedBySettings;

  bool get isConnected => status == WearableStatus.connected;
}

class WearableController extends Notifier<WearableState> {
  static const scanDuration = Duration(seconds: 20);

  StreamSubscription<List<BleDevice>>? _scan;
  StreamSubscription<int>? _beats;
  Timer? _scanTimeout;

  /// Ignores callbacks from a connection the user already left.
  int _session = 0;

  @override
  WearableState build() {
    ref.onDispose(() {
      _scan?.cancel();
      _beats?.cancel();
      _scanTimeout?.cancel();
    });
    return const WearableState();
  }

  HeartRateMonitor get _monitor => ref.read(heartRateMonitorProvider);

  Future<void> startScan() async {
    if (state.status == WearableStatus.scanning ||
        state.status == WearableStatus.connecting) {
      return;
    }

    final BleReadiness readiness;
    try {
      readiness = await _monitor.ensureReady();
    } on MissingPluginException {
      // The installed app was built before the Bluetooth plugins were added.
      state = const WearableState(
        status: WearableStatus.error,
        message:
            'Komponen Bluetooth belum terpasang di aplikasi ini. Hentikan aplikasi, lalu jalankan ulang (bukan hot reload).',
      );
      return;
    } catch (e) {
      state = WearableState(
        status: WearableStatus.error,
        message: 'Tidak bisa memeriksa Bluetooth: $e',
      );
      return;
    }
    switch (readiness) {
      case BleReadiness.ready:
        break;
      case BleReadiness.bluetoothOff:
        state = const WearableState(
          status: WearableStatus.error,
          message: 'Bluetooth mati. Nyalakan Bluetooth lalu coba lagi.',
        );
        return;
      case BleReadiness.permissionDenied:
        state = const WearableState(
          status: WearableStatus.error,
          message: 'Izin Bluetooth diperlukan untuk mencari perangkat.',
        );
        return;
      case BleReadiness.permissionBlocked:
        state = const WearableState(
          status: WearableStatus.error,
          message:
              'Izin Bluetooth ditolak permanen. Aktifkan di pengaturan aplikasi.',
          blockedBySettings: true,
        );
        return;
    }

    state = const WearableState(status: WearableStatus.scanning);

    _scan = _monitor.scan().listen(
      (devices) {
        if (state.status == WearableStatus.scanning) {
          state = WearableState(
            status: WearableStatus.scanning,
            devices: devices,
          );
        }
      },
      onError: (Object e) {
        state = WearableState(
          status: WearableStatus.error,
          message: 'Pemindaian gagal: $e',
        );
        _stopScan();
      },
    );

    _scanTimeout = Timer(scanDuration, stopScan);
  }

  /// Ends scanning but keeps the list so the user can still pick a device.
  void stopScan() {
    _stopScan();
    if (state.status == WearableStatus.scanning) {
      state = WearableState(
        status: WearableStatus.idle,
        devices: state.devices,
      );
    }
  }

  void _stopScan() {
    _scanTimeout?.cancel();
    _scanTimeout = null;
    _scan?.cancel();
    _scan = null;
  }

  Future<void> connect(BleDevice device) async {
    _stopScan();
    final session = ++_session;
    await _beats?.cancel();

    // Stays "connecting" until the first beat proves data is really flowing.
    state = WearableState(
      status: WearableStatus.connecting,
      devices: state.devices,
      deviceName: device.name,
    );

    _beats = _monitor
        .heartRate(device.id)
        .listen(
          (bpm) {
            if (session != _session) return;
            state = WearableState(
              status: WearableStatus.connected,
              devices: state.devices,
              deviceName: device.name,
              heartRateBpm: bpm,
            );
          },
          onError: (Object e) {
            if (session != _session) return;
            state = WearableState(
              status: WearableStatus.error,
              devices: state.devices,
              deviceName: device.name,
              message: e is NoHeartRateServiceException
                  ? e.toString()
                  : 'Tidak bisa terhubung ke ${device.name}. Pastikan siaran detak jantung aktif di jam.',
            );
          },
          onDone: () {
            if (session != _session) return;
            // Dropped without an error (out of range, watch left broadcast mode).
            if (state.status != WearableStatus.error) {
              state = WearableState(
                status: WearableStatus.idle,
                devices: state.devices,
                message: '${device.name} terputus.',
              );
            }
          },
        );
  }

  Future<void> disconnect() async {
    _session++;
    await _beats?.cancel();
    _beats = null;
    state = WearableState(devices: state.devices);
  }

  Future<void> openSettings() => _monitor.openSettings();
}

final wearableControllerProvider =
    NotifierProvider<WearableController, WearableState>(WearableController.new);
