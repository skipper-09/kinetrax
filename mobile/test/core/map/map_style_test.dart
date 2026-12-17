import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/map/map_style.dart';

void main() {
  test('offers several base maps', () {
    expect(MapLayer.values.length, greaterThanOrEqualTo(4));
    expect(
      MapLayer.values.map((l) => l.label).toSet().length,
      MapLayer.values.length,
    );
  });

  test('every base map is a valid raster style with attribution', () {
    for (final layer in MapLayer.values) {
      final style = jsonDecode(layer.styleJson) as Map<String, dynamic>;
      final source =
          (style['sources'] as Map<String, dynamic>)['base']
              as Map<String, dynamic>;

      expect(style['version'], 8, reason: layer.label);
      expect(source['type'], 'raster', reason: layer.label);
      expect(source['attribution'], layer.attribution, reason: layer.label);
      expect(layer.attribution, isNotEmpty, reason: layer.label);
      for (final url in source['tiles'] as List<dynamic>) {
        expect(url as String, startsWith('https://'), reason: layer.label);
        expect(url, contains('{z}'), reason: layer.label);
      }
    }
  });

  test('without MAP_STYLE_URL the built-in layer is used', () {
    expect(MapStyle.hasCustomStyle, isFalse);
    expect(MapStyle.styleFor(MapLayer.satellite), MapLayer.satellite.styleJson);
    expect(MapStyle.attributionFor(MapLayer.cycling), contains('CyclOSM'));
  });
}
