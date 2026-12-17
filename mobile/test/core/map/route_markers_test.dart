import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/map/route_markers.dart';

Future<ui.Image> _decode(Uint8List bytes) async =>
    (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;

void main() {
  testWidgets('start and finish badges are valid, different images', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final start = await RouteMarkers.buildStart();
      final finish = await RouteMarkers.buildFinish();

      for (final bytes in [start, finish]) {
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
        final image = await _decode(bytes);
        expect(image.width, 72);
        expect(image.height, 72);

        final data = (await image.toByteData())!;
        int alpha(int x, int y) => data.getUint8((y * 72 + x) * 4 + 3);
        expect(alpha(36, 36), 255, reason: 'badge centre is drawn');
        expect(alpha(1, 1), 0, reason: 'corner stays transparent');
      }

      expect(start, isNot(finish));
    });
  });

  testWidgets('start badge is green and finish badge is dark', (tester) async {
    await tester.runAsync(() async {
      Future<List<int>> pixel(Uint8List bytes, int x, int y) async {
        final data = (await (await _decode(bytes)).toByteData())!;
        final i = (y * 72 + x) * 4;
        return [data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2)];
      }

      // A point on the coloured disc, left of the glyph.
      final start = await pixel(await RouteMarkers.buildStart(), 18, 36);
      final finish = await pixel(await RouteMarkers.buildFinish(), 18, 36);

      expect(start[1], greaterThan(start[0]), reason: 'green dominates');
      expect(finish.every((c) => c < 80), isTrue, reason: 'dark badge');
    });
  });

  test('ids do not collide with the arrow layer', () {
    expect(RouteMarkers.layerId, 'route-markers');
    expect(RouteMarkers.startImage, isNot(RouteMarkers.finishImage));
  });
}
