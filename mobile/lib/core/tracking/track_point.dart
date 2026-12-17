/// One GPS sample.
class TrackPoint {
  const TrackPoint({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.accuracyMeters,
    this.altitudeMeters,
    this.heartRateBpm,
  });

  factory TrackPoint.fromJson(Map<String, dynamic> json) => TrackPoint(
    latitude: (json['lat'] as num).toDouble(),
    longitude: (json['lng'] as num).toDouble(),
    timestamp: DateTime.parse(json['t'] as String),
    accuracyMeters: (json['acc'] as num?)?.toDouble(),
    altitudeMeters: (json['alt'] as num?)?.toDouble(),
    heartRateBpm: json['hr'] as int?,
  );

  final double latitude;
  final double longitude;
  final DateTime timestamp;

  /// Horizontal accuracy radius reported by the device; null when unknown.
  final double? accuracyMeters;
  final double? altitudeMeters;

  /// Filled from a wearable when one is connected.
  final int? heartRateBpm;

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    't': timestamp.toUtc().toIso8601String(),
    if (accuracyMeters != null) 'acc': accuracyMeters,
    if (altitudeMeters != null) 'alt': altitudeMeters,
    if (heartRateBpm != null) 'hr': heartRateBpm,
  };
}
