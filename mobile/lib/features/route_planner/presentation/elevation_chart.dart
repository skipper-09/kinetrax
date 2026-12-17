import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/route_repository.dart';

/// Elevation profile of a route with total climb and descent.
class ElevationChart extends StatelessWidget {
  const ElevationChart({super.key, required this.route});

  final PlannedRoute route;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (!route.hasElevation) {
      return Text(
        'Data elevasi tidak tersedia untuk rute ini.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    final heights = route.profile.map((p) => p.elevationMeters);
    final low = heights.reduce(math.min);
    final high = heights.reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.trending_up, size: 18, color: scheme.primary),
            const SizedBox(width: 4),
            Text(
              '${route.ascentMeters!.round()} m',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 16),
            Icon(Icons.trending_down, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(
              '${(route.descentMeters ?? 0).round()} m',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              '${low.round()}–${high.round()} m dpl',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 72,
          width: double.infinity,
          child: CustomPaint(
            painter: _ElevationPainter(
              profile: route.profile,
              line: scheme.primary,
              fill: scheme.primary.withValues(alpha: 0.18),
              grid: scheme.outlineVariant,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0 km', style: theme.textTheme.labelSmall),
            Text(
              '${route.profile.last.distanceMeters / 1000 >= 10 ? (route.profile.last.distanceMeters / 1000).round() : (route.profile.last.distanceMeters / 1000).toStringAsFixed(1)} km',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
        Text(
          'Perkiraan dari model medan 90 m.',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ElevationPainter extends CustomPainter {
  _ElevationPainter({
    required this.profile,
    required this.line,
    required this.fill,
    required this.grid,
  });

  final List<ElevationPoint> profile;
  final Color line;
  final Color fill;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final heights = profile.map((p) => p.elevationMeters);
    final low = heights.reduce(math.min);
    var high = heights.reduce(math.max);
    // A flat route would divide by zero; show it as a flat line.
    if (high - low < 5) high = low + 5;

    final totalDistance = profile.last.distanceMeters;
    if (totalDistance <= 0) return;

    Offset at(ElevationPoint p) => Offset(
      p.distanceMeters / totalDistance * size.width,
      size.height -
          (p.elevationMeters - low) / (high - low) * (size.height - 6) -
          3,
    );

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final path = Path()..moveTo(at(profile.first).dx, at(profile.first).dy);
    for (final p in profile.skip(1)) {
      final o = at(p);
      path.lineTo(o.dx, o.dy);
    }

    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas
      ..drawPath(area, Paint()..color = fill)
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_ElevationPainter old) => old.profile != profile;
}
