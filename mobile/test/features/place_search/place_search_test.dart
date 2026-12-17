import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/geo/geo_point.dart';
import 'package:kinetrax/core/networking/api_exception.dart';
import 'package:kinetrax/features/place_search/application/place_search_controller.dart';
import 'package:kinetrax/features/place_search/data/place_repository.dart';
import 'package:kinetrax/features/place_search/presentation/place_search_bar.dart';

const monas = PlaceResult(
  name: 'Monumen Nasional',
  address: 'Jalan Medan Merdeka Utara, Jakarta Pusat',
  point: GeoPoint(-6.1754, 106.8272),
  type: 'monument',
);

class FakePlaceRepository extends PlaceRepository {
  FakePlaceRepository() : super(Dio());

  final queries = <String>[];
  Object? failWith;
  List<PlaceResult> results = const [monas];

  /// When set, search waits on this before answering.
  Completer<List<PlaceResult>>? gate;

  @override
  Future<List<PlaceResult>> search(String query) async {
    queries.add(query);
    if (failWith != null) throw failWith!;
    return gate != null ? gate!.future : results;
  }
}

void main() {
  late FakePlaceRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = FakePlaceRepository();
    container = ProviderContainer(
      overrides: [placeRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
  });

  PlaceSearchController controller() =>
      container.read(placeSearchProvider.notifier);
  PlaceSearchState state() => container.read(placeSearchProvider);

  test('ignores queries shorter than two characters', () async {
    await controller().search(' a ');

    expect(repo.queries, isEmpty);
    expect(state().status, PlaceSearchStatus.idle);
  });

  test('searches the trimmed query and exposes the results', () async {
    await controller().search('  Monas  ');

    expect(repo.queries, ['Monas']);
    expect(state().status, PlaceSearchStatus.ready);
    expect(state().results.single.name, 'Monumen Nasional');
  });

  test('an empty result is ready, not an error', () async {
    repo.results = const [];

    await controller().search('zzzz');

    expect(state().status, PlaceSearchStatus.ready);
    expect(state().results, isEmpty);
  });

  test('a server error is surfaced', () async {
    repo.failWith = const ApiException(
      message: 'Pencarian tempat sedang tidak tersedia. Coba lagi nanti.',
      statusCode: 503,
    );

    await controller().search('monas');

    expect(state().status, PlaceSearchStatus.error);
    expect(state().error, contains('tidak tersedia'));
  });

  test('a slow older search cannot overwrite a newer one', () async {
    const lembang = PlaceResult(
      name: 'Lembang',
      address: 'Jawa Barat',
      point: GeoPoint(-6.81, 107.61),
      type: 'village',
    );

    // First search is held back by the gate.
    final gate = Completer<List<PlaceResult>>();
    repo.gate = gate;
    final slow = controller().search('lembang');

    // A second search starts and finishes while the first is still waiting.
    repo.gate = null;
    repo.results = const [monas];
    await controller().search('monas');
    expect(state().query, 'monas');

    // Now the old answer finally arrives.
    gate.complete(const [lembang]);
    await slow;

    expect(state().query, 'monas');
    expect(state().results.single.name, 'Monumen Nasional');
  });

  testWidgets('submitting shows results and tapping one reports it', (
    tester,
  ) async {
    PlaceResult? picked;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [placeRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: PlaceSearchBar(onSelected: (p) => picked = p),
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Monas');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Monumen Nasional'), findsWidgets);
    expect(find.textContaining('Jalan Medan Merdeka Utara'), findsOneWidget);

    await tester.tap(find.text('Jalan Medan Merdeka Utara, Jakarta Pusat'));
    await tester.pumpAndSettle();

    expect(picked?.point, const GeoPoint(-6.1754, 106.8272));
    // The list closes after a pick.
    expect(find.textContaining('Jalan Medan Merdeka Utara'), findsNothing);
  });

  testWidgets('shows a friendly message when nothing matches', (tester) async {
    repo.results = const [];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [placeRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(body: PlaceSearchBar(onSelected: (_) {})),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada hasil untuk "zzzz".'), findsOneWidget);
  });

  test('PlaceResult parses the API payload', () {
    final place = PlaceResult.fromJson({
      'name': 'Lembang',
      'address': 'Jawa Barat',
      'lat': -6.81,
      'lng': 107.61,
      'type': 'village',
    });

    expect(place.point, const GeoPoint(-6.81, 107.61));
    expect(place.address, 'Jawa Barat');
  });
}
