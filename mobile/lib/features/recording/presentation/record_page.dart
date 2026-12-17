import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../core/location/location_service.dart';
import '../../../core/map/map_overlays.dart';
import '../../../core/map/map_style.dart';
import '../../../core/sport/sport_type.dart';
import '../application/record_controller.dart';

class RecordPage extends ConsumerStatefulWidget {
  const RecordPage({super.key});

  @override
  ConsumerState<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends ConsumerState<RecordPage> {
  static const _fallbackCamera = CameraPosition(
    target: LatLng(-6.2088, 106.8456),
    zoom: 15,
  );

  MapLibreMapController? _map;
  Line? _line;

  Future<void> _drawRoute(RecordState state) async {
    final map = _map;
    if (map == null) return;

    final geometry = [
      for (final p in state.route) LatLng(p.latitude, p.longitude),
    ];

    if (geometry.length < 2) {
      if (_line != null) {
        await map.removeLine(_line!);
        _line = null;
      }
      return;
    }

    final options = LineOptions(
      geometry: geometry,
      lineColor: '#0E9F6E',
      lineWidth: 5,
      lineOpacity: 0.95,
    );
    if (_line == null) {
      _line = await map.addLine(options);
    } else {
      await map.updateLine(_line!, options);
    }

    if (state.status == RecordStatus.recording) {
      await map.animateCamera(CameraUpdate.newLatLng(geometry.last));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recordControllerProvider);

    ref.listen(recordControllerProvider, (previous, next) {
      if (previous?.route != next.route) _drawRoute(next);
      if (next.blockedBy != null && previous?.blockedBy != next.blockedBy) {
        _showBlocked(next.blockedBy!);
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          MapLibreMap(
            styleString: MapStyle.styleFor(ref.watch(mapLayerProvider)),
            onStyleLoadedCallback: () {
              // A new base map clears the route line; draw it again.
              _line = null;
              _drawRoute(ref.read(recordControllerProvider));
            },
            initialCameraPosition: _fallbackCamera,
            onMapCreated: (c) => _map = c,
            myLocationEnabled: state.isActive,
            myLocationTrackingMode: MyLocationTrackingMode.none,
          ),
          const Positioned(left: 8, top: 40, child: MapAttribution()),
          const Positioned(right: 12, top: 40, child: MapLayerButton()),
          Positioned(left: 0, right: 0, bottom: 0, child: _Panel(state: state)),
        ],
      ),
    );
  }

  void _showBlocked(LocationAccess access) {
    final service = ref.read(locationServiceProvider);
    final (message, label, action) = switch (access) {
      LocationAccess.serviceDisabled => (
        'GPS mati. Aktifkan layanan lokasi untuk merekam.',
        'Pengaturan',
        service.openLocationSettings,
      ),
      LocationAccess.deniedForever => (
        'Izin lokasi ditolak permanen. Aktifkan dari pengaturan aplikasi.',
        'Pengaturan',
        service.openAppSettings,
      ),
      _ => ('Izin lokasi diperlukan untuk merekam aktivitas.', null, null),
    };

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: label == null
              ? null
              : SnackBarAction(label: label, onPressed: action!),
        ),
      );
  }
}

class _Panel extends ConsumerWidget {
  const _Panel({required this.state});

  final RecordState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(recordControllerProvider.notifier);

    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: switch (state.status) {
            RecordStatus.idle || RecordStatus.starting => _IdleContent(
              starting: state.status == RecordStatus.starting,
              onStart: controller.start,
            ),
            RecordStatus.recording || RecordStatus.paused => _ActiveContent(
              state: state,
              onPause: controller.pause,
              onResume: controller.resume,
              onFinish: () => _confirmFinish(context, controller),
            ),
            RecordStatus.finished => _SummaryContent(
              state: state,
              onDone: controller.reset,
            ),
          },
        ),
      ),
    );
  }

  Future<void> _confirmFinish(
    BuildContext context,
    RecordController controller,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Selesaikan aktivitas?'),
        content: const Text('Rekaman akan dihentikan dan disimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjutkan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.finish();
  }
}

class _IdleContent extends ConsumerWidget {
  const _IdleContent({required this.starting, required this.onStart});

  final bool starting;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sport = ref.watch(selectedSportProvider);
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(sport.icon, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Text(
              sport.label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              'Ganti di Home',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            onPressed: starting ? null : onStart,
            icon: starting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: Text(starting ? 'Menyiapkan GPS…' : 'Mulai'),
          ),
        ),
      ],
    );
  }
}

class _ActiveContent extends StatelessWidget {
  const _ActiveContent({
    required this.state,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
  });

  final RecordState state;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final paused = state.status == RecordStatus.paused;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _GpsStatus(state: state, paused: paused),
        const SizedBox(height: 12),
        _MetricsRow(state: state),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton.tonalIcon(
                  onPressed: paused ? onResume : onPause,
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  label: Text(paused ? 'Lanjut' : 'Jeda'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: onFinish,
                  icon: const Icon(Icons.stop),
                  label: const Text('Selesai'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryContent extends StatelessWidget {
  const _SummaryContent({required this.state, required this.onDone});

  final RecordState state;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final saved = state.savedActivityId != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aktivitas selesai',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          state.error ??
              (saved
                  ? 'Tersimpan di perangkat. Belum disinkronkan ke server.'
                  : 'Menyimpan…'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: state.error != null
                ? theme.colorScheme.error
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        _MetricsRow(state: state),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(onPressed: onDone, child: const Text('Selesai')),
        ),
      ],
    );
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({required this.state});

  final RecordState state;

  static String _clock(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final stats = state.stats;
    final speedKmh = stats.currentSpeedMps * 3.6;

    return Row(
      children: [
        Expanded(
          child: _Metric(label: 'Waktu', value: _clock(stats.elapsed)),
        ),
        Expanded(
          child: _Metric(
            label: 'Jarak (km)',
            value: stats.distanceKm.toStringAsFixed(2),
          ),
        ),
        Expanded(
          child: _Metric(
            label: state.status == RecordStatus.finished
                ? 'Rata-rata (km/j)'
                : 'Kecepatan (km/j)',
            value:
                (state.status == RecordStatus.finished
                        ? stats.averageSpeedKmh
                        : speedKmh)
                    .toStringAsFixed(1),
          ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _GpsStatus extends StatelessWidget {
  const _GpsStatus({required this.state, required this.paused});

  final RecordState state;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accuracy = state.latestAccuracyMeters;

    final String label;
    final Color color;
    if (paused) {
      label = 'Dijeda';
      color = theme.colorScheme.onSurfaceVariant;
    } else if (accuracy == null) {
      label = 'Mencari sinyal GPS…';
      color = Colors.orange;
    } else if (accuracy <= 15) {
      label = 'GPS baik (±${accuracy.round()} m)';
      color = Colors.green;
    } else if (accuracy <= 35) {
      label = 'GPS cukup (±${accuracy.round()} m)';
      color = Colors.orange;
    } else {
      label = 'GPS lemah (±${accuracy.round()} m), jarak tidak dihitung';
      color = theme.colorScheme.error;
    }

    return Row(
      children: [
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            state.error ?? label,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
        Icon(state.sport.icon, size: 18, color: theme.colorScheme.primary),
      ],
    );
  }
}
