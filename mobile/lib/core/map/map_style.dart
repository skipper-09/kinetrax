import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Base maps the user can switch between.
///
/// These are community / free tile servers meant for development and light
/// use. Before a public release, set `MAP_STYLE_URL` to a provider that
/// permits app usage (or self-host tiles); the picker is then hidden.
enum MapLayer {
  standard(
    label: 'Standar',
    description: 'Peta jalan umum',
    icon: Icons.map_outlined,
    tiles: ['https://tile.openstreetmap.org/{z}/{x}/{y}.png'],
    maxZoom: 19,
    attribution: '© OpenStreetMap contributors',
  ),
  cycling(
    label: 'Sepeda',
    description: 'Jalur sepeda dan jalan kecil',
    icon: Icons.directions_bike_outlined,
    tiles: [
      'https://a.tile-cyclosm.openstreetmap.fr/cyclosm/{z}/{x}/{y}.png',
      'https://b.tile-cyclosm.openstreetmap.fr/cyclosm/{z}/{x}/{y}.png',
      'https://c.tile-cyclosm.openstreetmap.fr/cyclosm/{z}/{x}/{y}.png',
    ],
    maxZoom: 18,
    attribution: '© OpenStreetMap contributors, CyclOSM',
  ),
  terrain(
    label: 'Topografi',
    description: 'Kontur dan elevasi, cocok untuk hiking',
    icon: Icons.terrain,
    tiles: [
      'https://a.tile.opentopomap.org/{z}/{x}/{y}.png',
      'https://b.tile.opentopomap.org/{z}/{x}/{y}.png',
      'https://c.tile.opentopomap.org/{z}/{x}/{y}.png',
    ],
    maxZoom: 17,
    attribution:
        '© OpenStreetMap contributors, SRTM | © OpenTopoMap (CC-BY-SA)',
  ),
  satellite(
    label: 'Satelit',
    description: 'Citra udara',
    icon: Icons.satellite_alt_outlined,
    tiles: [
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    ],
    maxZoom: 19,
    attribution:
        'Tiles © Esri — Maxar, Earthstar Geographics, GIS User Community',
  );

  const MapLayer({
    required this.label,
    required this.description,
    required this.icon,
    required this.tiles,
    required this.maxZoom,
    required this.attribution,
  });

  final String label;
  final String description;
  final IconData icon;
  final List<String> tiles;
  final int maxZoom;
  final String attribution;

  /// Inline MapLibre style for this raster base map.
  String get styleJson => jsonEncode({
    'version': 8,
    'sources': {
      'base': {
        'type': 'raster',
        'tiles': tiles,
        'tileSize': 256,
        'maxzoom': maxZoom,
        'attribution': attribution,
      },
    },
    'layers': [
      {'id': 'base', 'type': 'raster', 'source': 'base'},
    ],
  });
}

/// Map style configuration, supplied with `--dart-define`.
///
/// Example:
/// `flutter run --dart-define=MAP_STYLE_URL=https://tiles.example.com/style.json`
class MapStyle {
  const MapStyle._();

  static const String _customStyleUrl = String.fromEnvironment('MAP_STYLE_URL');

  /// True when a production style was provided; the layer picker is hidden.
  static bool get hasCustomStyle => _customStyleUrl.isNotEmpty;

  /// Value for `MapLibreMap.styleString`.
  static String styleFor(MapLayer layer) =>
      hasCustomStyle ? _customStyleUrl : layer.styleJson;

  /// Attribution to show over the map; null when a custom style carries its own.
  static String? attributionFor(MapLayer layer) =>
      hasCustomStyle ? null : layer.attribution;
}

class MapLayerNotifier extends Notifier<MapLayer> {
  @override
  MapLayer build() => MapLayer.standard;

  void select(MapLayer layer) => state = layer;
}

/// The base map chosen by the user, shared by Explore and Record.
final mapLayerProvider = NotifierProvider<MapLayerNotifier, MapLayer>(
  MapLayerNotifier.new,
);
