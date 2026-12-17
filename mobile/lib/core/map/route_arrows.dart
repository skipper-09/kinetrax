import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Direction arrows repeated along a route line, pointing the way of travel.
///
/// The arrow image is drawn in code. MapLibre rotates it to follow the line
/// (`symbolPlacement: line`), so it always faces from start to finish.
class RouteArrows {
  RouteArrows._();

  static const imageName = 'route-arrow';
  static const sourceId = 'route-arrows-src';
  static const layerId = 'route-arrows';

  /// Image size in physical pixels; shown at half that in logical pixels.
  static const _size = 48;
  static const _pixelRatio = 2.0;

  /// A white chevron with a coloured outline, pointing east (right).
  static Future<Uint8List> buildImage({
    Color outline = const Color(0xFF0B7A55),
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, _size.toDouble(), _size.toDouble()),
    );

    final path = Path()
      ..moveTo(10, 9)
      ..lineTo(40, 24)
      ..lineTo(10, 39)
      ..lineTo(17, 24)
      ..close();

    canvas
      ..drawPath(
        path,
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(path, Paint()..color = Colors.white);

    final image = await recorder.endRecording().toImage(_size, _size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Registers the arrow image with the map. Call again after the base map
  /// (style) changes, because a new style drops its images.
  static Future<void> registerImage(MapLibreMapController map) async {
    await map.addImage(imageName, await buildImage(), false, _pixelRatio);
  }

  /// Draws arrows along [points]. Replaces any arrows already shown.
  static Future<void> show(
    MapLibreMapController map,
    List<LatLng> points,
  ) async {
    await hide(map);
    if (points.length < 2) return;

    await map.addGeoJsonSource(sourceId, {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': <String, dynamic>{},
          'geometry': {
            'type': 'LineString',
            // GeoJSON order is [lng, lat].
            'coordinates': [
              for (final p in points) [p.longitude, p.latitude],
            ],
          },
        },
      ],
    });

    await map.addSymbolLayer(
      sourceId,
      layerId,
      const SymbolLayerProperties(
        iconImage: imageName,
        symbolPlacement: 'line',
        symbolSpacing: 90,
        iconRotationAlignment: 'map',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        iconSize: 1,
      ),
      enableInteraction: false,
    );
  }

  /// Removes the arrows, if any.
  static Future<void> hide(MapLibreMapController map) async {
    try {
      await map.removeLayer(layerId);
    } catch (_) {
      // Not present yet.
    }
    try {
      await map.removeSource(sourceId);
    } catch (_) {
      // Not present yet.
    }
  }
}
