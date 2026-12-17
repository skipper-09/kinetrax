import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../tracking/track_point.dart';

/// Outcome of asking for location access.
enum LocationAccess {
  /// Permission granted and the device location service is on.
  granted,

  /// The user declined; asking again is allowed.
  denied,

  /// The user declined permanently; only system settings can change it.
  deniedForever,

  /// Location services (GPS) are switched off on the device.
  serviceDisabled,
}

/// Thin wrapper over the platform location APIs so UI code can be tested.
abstract class LocationService {
  /// Checks the location service and permission, prompting when needed.
  Future<LocationAccess> ensureAccess();

  /// Current device position. Call only after [ensureAccess] returned granted.
  Future<({double latitude, double longitude})> currentPosition();

  /// Continuous GPS samples for recording. On Android this runs as a
  /// foreground service (with a notification) so it keeps working with the
  /// screen off.
  Stream<TrackPoint> trackStream({required String notificationTitle});

  Future<void> openAppSettings();

  Future<void> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return switch (permission) {
      LocationPermission.denied => LocationAccess.denied,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.granted,
    };
  }

  @override
  Future<({double latitude, double longitude})> currentPosition() async {
    debugPrint('[location] requesting position');
    // A cached fix is instant and good enough to centre the map.
    final last = await Geolocator.getLastKnownPosition();
    if (last != null) {
      return (latitude: last.latitude, longitude: last.longitude);
    }

    Position position;
    try {
      // Stage 1: Google fused provider (fast when Play Services is healthy).
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } on TimeoutException {
      debugPrint('[location] fused provider timed out, trying raw GPS stream');
      // Stage 2: Android's own LocationManager (raw GPS) via a continuous
      // update stream, which gets a first fix on devices where a one-shot
      // request returns nothing.
      position = await Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          forceLocationManager: true,
          intervalDuration: const Duration(seconds: 1),
        ),
      ).first.timeout(const Duration(seconds: 60));
    }
    debugPrint('[location] fix ${position.latitude},${position.longitude}');
    return (latitude: position.latitude, longitude: position.longitude);
  }

  @override
  Stream<TrackPoint> trackStream({required String notificationTitle}) {
    final settings = AndroidSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 0,
      intervalDuration: const Duration(seconds: 1),
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: notificationTitle,
        notificationText: 'Merekam lokasi Anda',
        enableWakeLock: true,
        setOngoing: true,
      ),
    );

    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => TrackPoint(
        latitude: p.latitude,
        longitude: p.longitude,
        timestamp: p.timestamp,
        accuracyMeters: p.accuracy,
        altitudeMeters: p.altitude,
      ),
    );
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);
