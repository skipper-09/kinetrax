import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Start and finish badges on the map: a green play badge for the departure
/// point and a chequered flag for the destination. Drawn in code.
class RouteMarkers {
  RouteMarkers._();

  static const startImage = 'marker-start';
  static const finishImage = 'marker-finish';
  static const sourceId = 'route-markers-src';
  static const layerId = 'route-markers';

  /// Physical pixels; shown at half that in logical pixels.
  static const _size = 72;
  static const _pixelRatio = 2.0;

  static const _startColor = Color(0xFF0E9F6E);
  static const _finishColor = Color(0xFF202124);

  static Future<Uint8List> buildStart() => _badge(_startColor, _drawPlay);

  static Future<Uint8List> buildFinish() => _badge(_finishColor, _drawFlag);

  static Future<Uint8List> _badge(
    Color color,
    void Function(Canvas canvas) glyph,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, _size.toDouble(), _size.toDouble()),
    );
    const center = Offset(_size / 2, _size / 2);

    canvas
      // Soft shadow so the badge reads on satellite imagery too.
      ..drawCircle(
        center.translate(0, 2),
        _size / 2 - 5,
        Paint()..color = Colors.black.withValues(alpha: 0.25),
      )
      ..drawCircle(center, _size / 2 - 5, Paint()..color = Colors.white)
      ..drawCircle(center, _size / 2 - 11, Paint()..color = color);
    glyph(canvas);

    final image = await recorder.endRecording().toImage(_size, _size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  static void _drawPlay(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(30, 22)
        ..lineTo(53, 36)
        ..lineTo(30, 50)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  static void _drawFlag(Canvas canvas) {
    final white = Paint()..color = Colors.white;
    final dark = Paint()..color = _finishColor;

    // Pole.
    canvas.drawRect(const Rect.fromLTWH(26, 20, 3, 32), white);

    // 3x3 chequered cloth.
    const cell = 6.0;
    const left = 29.0;
    const top = 20.0;
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        final rect = Rect.fromLTWH(
          left + col * cell,
          top + row * cell,
          cell,
          cell,
        );
        canvas.drawRect(rect, (row + col).isEven ? white : dark);
      }
    }
    // Outline so the dark squares stay visible against the dark badge.
    canvas.drawRect(
      const Rect.fromLTWH(left, top, cell * 3, cell * 3),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  /// Registers both images. Call again after the base map (style) changes.
  static Future<void> registerImages(MapLibreMapController map) async {
    await map.addImage(startImage, await buildStart(), false, _pixelRatio);
    await map.addImage(finishImage, await buildFinish(), false, _pixelRatio);
  }

  /// Shows the start badge and, when given, the finish badge.
  static Future<void> show(
    MapLibreMapController map, {
    LatLng? start,
    LatLng? finish,
  }) async {
    await hide(map);
    if (start == null && finish == null) return;

    Map<String, dynamic> feature(LatLng p, String icon) => {
      'type': 'Feature',
      'properties': {'icon': icon},
      'geometry': {
        'type': 'Point',
        // GeoJSON order is [lng, lat].
        'coordinates': [p.longitude, p.latitude],
      },
    };

    await map.addGeoJsonSource(sourceId, {
      'type': 'FeatureCollection',
      'features': [
        if (finish != null) feature(finish, finishImage),
        if (start != null) feature(start, startImage),
      ],
    });

    await map.addSymbolLayer(
      sourceId,
      layerId,
      const SymbolLayerProperties(
        iconImage: ['get', 'icon'],
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        iconAnchor: 'center',
        iconSize: 1,
      ),
      enableInteraction: false,
    );
  }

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
