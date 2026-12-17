import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../sport/sport_type.dart';
import '../tracking/track_point.dart';

/// A finished (or in-progress snapshot of a) recording, stored on the device.
class StoredActivity {
  const StoredActivity({
    required this.id,
    required this.sport,
    required this.startedAt,
    required this.distanceMeters,
    required this.elapsedSeconds,
    required this.movingSeconds,
    required this.points,
    this.finished = true,
    this.synced = false,
  });

  factory StoredActivity.fromJson(Map<String, dynamic> json) => StoredActivity(
    id: json['id'] as String,
    sport: SportType.values.firstWhere(
      (s) => s.apiValue == json['sport'],
      orElse: () => SportType.workout,
    ),
    startedAt: DateTime.parse(json['started_at'] as String),
    distanceMeters: (json['distance_m'] as num).toDouble(),
    elapsedSeconds: json['elapsed_s'] as int,
    movingSeconds: json['moving_s'] as int,
    finished: json['finished'] as bool? ?? true,
    synced: json['synced'] as bool? ?? false,
    points: [
      for (final p in json['points'] as List<dynamic>)
        TrackPoint.fromJson(p as Map<String, dynamic>),
    ],
  );

  final String id;
  final SportType sport;
  final DateTime startedAt;
  final double distanceMeters;
  final int elapsedSeconds;
  final int movingSeconds;
  final List<TrackPoint> points;
  final bool finished;

  /// Set to true only after the server confirmed receipt (Phase G).
  final bool synced;

  Map<String, dynamic> toJson() => {
    'id': id,
    'sport': sport.apiValue,
    'started_at': startedAt.toUtc().toIso8601String(),
    'distance_m': distanceMeters,
    'elapsed_s': elapsedSeconds,
    'moving_s': movingSeconds,
    'finished': finished,
    'synced': synced,
    'points': [for (final p in points) p.toJson()],
  };
}

/// File-based storage. One JSON file per activity; works fully offline.
///
/// Local data is never deleted before the server has confirmed the upload.
class ActivityStore {
  ActivityStore({Future<Directory> Function()? rootProvider})
    : _rootProvider = rootProvider ?? _defaultRoot;

  final Future<Directory> Function() _rootProvider;

  static Future<Directory> _defaultRoot() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/activities').create(recursive: true);
  }

  Future<File> _file(String id) async =>
      File('${(await _rootProvider()).path}/$id.json');

  Future<void> save(StoredActivity activity) async {
    final file = await _file(activity.id);
    // Write to a temp file first so a crash cannot leave a half-written file.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(activity.toJson()), flush: true);
    await tmp.rename(file.path);
  }

  Future<List<StoredActivity>> loadAll() async {
    final root = await _rootProvider();
    final result = <StoredActivity>[];
    await for (final entity in root.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await entity.readAsString());
        result.add(StoredActivity.fromJson(json as Map<String, dynamic>));
      } catch (_) {
        // Skip unreadable files rather than losing the whole list.
      }
    }
    result.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return result;
  }
}

final activityStoreProvider = Provider<ActivityStore>((ref) => ActivityStore());
