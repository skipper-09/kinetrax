import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_exception.dart';
import '../data/place_repository.dart';

enum PlaceSearchStatus { idle, loading, ready, error }

class PlaceSearchState {
  const PlaceSearchState({
    this.status = PlaceSearchStatus.idle,
    this.query = '',
    this.results = const [],
    this.error,
  });

  final PlaceSearchStatus status;
  final String query;
  final List<PlaceResult> results;
  final String? error;

  bool get isOpen => status != PlaceSearchStatus.idle;
}

/// Searches on submit, never per keystroke: the public geocoder allows only
/// light use.
class PlaceSearchController extends Notifier<PlaceSearchState> {
  /// Guards against an older, slower answer replacing a newer one.
  int _generation = 0;

  @override
  PlaceSearchState build() => const PlaceSearchState();

  Future<void> search(String raw) async {
    final query = raw.trim();
    if (query.length < 2) return;

    final mine = ++_generation;
    state = PlaceSearchState(status: PlaceSearchStatus.loading, query: query);

    try {
      final results = await ref.read(placeRepositoryProvider).search(query);
      if (mine != _generation) return;
      state = PlaceSearchState(
        status: PlaceSearchStatus.ready,
        query: query,
        results: results,
      );
    } on ApiException catch (e) {
      if (mine != _generation) return;
      state = PlaceSearchState(
        status: PlaceSearchStatus.error,
        query: query,
        error: e.message,
      );
    }
  }

  void close() {
    _generation++;
    state = const PlaceSearchState();
  }
}

final placeSearchProvider =
    NotifierProvider<PlaceSearchController, PlaceSearchState>(
      PlaceSearchController.new,
    );
