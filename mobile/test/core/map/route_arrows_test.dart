import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/map/route_arrows.dart';

void main() {
  testWidgets('arrow image is a valid 48x48 PNG that is not blank', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bytes = await RouteArrows.buildImage();

      // PNG signature.
      expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);

      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      expect(image.width, 48);
      expect(image.height, 48);

      // Something is drawn: the centre is opaque, a corner is transparent.
      final data = (await image.toByteData())!;
      int alphaAt(int x, int y) => data.getUint8((y * 48 + x) * 4 + 3);
      expect(alphaAt(24, 24), 255);
      expect(alphaAt(1, 1), 0);
    });
  });

  test('layer and source ids are stable', () {
    expect(RouteArrows.layerId, isNot(RouteArrows.sourceId));
    expect(RouteArrows.imageName, isNotEmpty);
  });
}
