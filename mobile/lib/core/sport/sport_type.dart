import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kinds of workouts the app can record.
///
/// Keep [apiValue] stable: it is what will be sent to / stored by the backend.
enum SportType {
  cycling('cycling', 'Bersepeda', Icons.directions_bike),
  running('running', 'Lari', Icons.directions_run),
  walking('walking', 'Jalan', Icons.directions_walk),
  hiking('hiking', 'Hiking', Icons.terrain),
  swimming('swimming', 'Renang', Icons.pool),
  workout('workout', 'Latihan', Icons.fitness_center);

  const SportType(this.apiValue, this.label, this.icon);

  final String apiValue;
  final String label;
  final IconData icon;

  /// Whether the sport is tracked with GPS (outdoor distance and route).
  bool get usesGps => this != swimming && this != workout;
}

class SelectedSportNotifier extends Notifier<SportType> {
  @override
  SportType build() => SportType.cycling;

  void select(SportType sport) => state = sport;
}

/// The sport chosen on Home; Record will start with this one.
final selectedSportProvider =
    NotifierProvider<SelectedSportNotifier, SportType>(
      SelectedSportNotifier.new,
    );
