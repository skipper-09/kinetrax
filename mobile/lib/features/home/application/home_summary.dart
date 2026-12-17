import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../wearable/application/wearable_controller.dart';

/// Totals shown on Home for the current week (Monday to Sunday).
class HomeSummary {
  const HomeSummary({
    required this.distanceKm,
    required this.movingTime,
    required this.activityCount,
    required this.dailyDistanceKm,
  });

  const HomeSummary.empty()
    : distanceKm = 0,
      movingTime = Duration.zero,
      activityCount = 0,
      dailyDistanceKm = const [0, 0, 0, 0, 0, 0, 0];

  final double distanceKm;
  final Duration movingTime;
  final int activityCount;

  /// Seven values, Monday first.
  final List<double> dailyDistanceKm;

  bool get isEmpty => activityCount == 0;
}

/// Weekly summary for the signed-in user.
///
/// No activity storage exists yet (GPS recording lands in Phase F and sync in
/// Phase G), so this is genuinely empty. Replace the body with the repository
/// call once activities can be read.
final homeSummaryProvider = FutureProvider<HomeSummary>(
  (ref) async => const HomeSummary.empty(),
);

/// Health readings that can only come from a connected wearable.
class WearableSnapshot {
  const WearableSnapshot({this.heartRateBpm, this.steps, this.sleep});

  final int? heartRateBpm;
  final int? steps;
  final Duration? sleep;
}

/// Connection state of the user's smartwatch, as shown on Home.
sealed class WatchStatus {
  const WatchStatus();
}

class WatchDisconnected extends WatchStatus {
  const WatchDisconnected();
}

class WatchConnected extends WatchStatus {
  const WatchConnected({required this.deviceName, required this.snapshot});

  final String deviceName;
  final WearableSnapshot snapshot;
}

final watchStatusProvider = Provider<WatchStatus>((ref) {
  final wearable = ref.watch(wearableControllerProvider);
  if (!wearable.isConnected) return const WatchDisconnected();

  return WatchConnected(
    deviceName: wearable.deviceName ?? 'Smartwatch',
    snapshot: WearableSnapshot(heartRateBpm: wearable.heartRateBpm),
  );
});
