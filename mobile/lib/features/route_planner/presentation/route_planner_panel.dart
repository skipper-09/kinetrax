import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sport/sport_type.dart';
import '../application/route_planner_controller.dart';
import '../data/route_repository.dart';
import 'elevation_chart.dart';

/// Bottom card on Explore: choose sport, mode and distance, then plan routes.
class RoutePlannerPanel extends ConsumerWidget {
  const RoutePlannerPanel({super.key});

  static final _routable = SportType.values.where((s) => s.usesGps).toList();

  static String _duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return h > 0 ? '${h}j ${m}m' : '${m}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final planner = ref.watch(routePlannerProvider);
    final controller = ref.read(routePlannerProvider.notifier);
    final sport = ref.watch(selectedSportProvider);
    final routable = sport.usesGps;

    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _routable.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final s = _routable[i];
                    return ChoiceChip(
                      avatar: Icon(s.icon, size: 18),
                      label: Text(s.label),
                      selected: s == sport,
                      onSelected: (_) =>
                          ref.read(selectedSportProvider.notifier).select(s),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<PlanMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: PlanMode.loop,
                    icon: Icon(Icons.loop),
                    label: Text('Rute keliling'),
                  ),
                  ButtonSegment(
                    value: PlanMode.pointToPoint,
                    icon: Icon(Icons.alt_route),
                    label: Text('A ke B'),
                  ),
                ],
                selected: {planner.mode},
                onSelectionChanged: (v) => controller.setMode(v.first),
              ),
              const SizedBox(height: 8),
              if (planner.mode == PlanMode.loop) ...[
                Row(
                  children: [
                    Text(
                      'Jarak ${planner.distanceKm.round()} km',
                      style: theme.textTheme.titleSmall,
                    ),
                    Expanded(
                      child: Slider(
                        value: planner.distanceKm,
                        min: 2,
                        max: 100,
                        divisions: 98,
                        label: '${planner.distanceKm.round()} km',
                        onChanged: controller.setDistance,
                      ),
                    ),
                  ],
                ),
              ],
              Text(
                _hint(planner),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: planner.canPlan && routable
                            ? () => controller.plan(sport)
                            : null,
                        icon: planner.status == PlanStatus.loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                          planner.status == PlanStatus.loading
                              ? 'Mencari rute…'
                              : 'Buat rute rekomendasi',
                        ),
                      ),
                    ),
                  ),
                  if (planner.hasAnythingToReset) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: controller.reset,
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('Reset'),
                      ),
                    ),
                  ],
                ],
              ),
              if (!routable)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Pilih olahraga luar ruangan untuk membuat rute.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (planner.status == PlanStatus.error)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    planner.error ?? 'Gagal membuat rute.',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (planner.routes.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 78,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: planner.routes.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _RouteCard(
                      index: i,
                      route: planner.routes[i],
                      selected: i == planner.selected,
                      onTap: () => controller.select(i),
                    ),
                  ),
                ),
                if (planner.selectedRoute != null) ...[
                  const SizedBox(height: 14),
                  ElevationChart(route: planner.selectedRoute!),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _hint(RoutePlannerState p) {
    if (p.start == null) return 'Tap peta untuk menandai titik awal.';
    if (p.mode == PlanMode.pointToPoint && p.end == null) {
      return 'Tap peta lagi untuk menandai tujuan.';
    }
    if (p.mode == PlanMode.pointToPoint) {
      return 'Tap peta untuk memindahkan tujuan.';
    }
    return 'Rute dibuat dari titik awal yang ditandai. Tap peta untuk memindahkannya.';
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.index,
    required this.route,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final PlannedRoute route;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rute ${index + 1}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            Text(
              '${route.distanceKm.toStringAsFixed(1)} km',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              [
                RoutePlannerPanel._duration(route.duration),
                if (route.ascentMeters != null)
                  '↑${route.ascentMeters!.round()} m',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
