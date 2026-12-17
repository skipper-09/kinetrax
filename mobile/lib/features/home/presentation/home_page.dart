import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sport/sport_type.dart';
import '../../wearable/application/wearable_controller.dart';
import '../../wearable/presentation/wearable_sheet.dart';
import '../application/home_summary.dart';
import 'widgets/empty_section_card.dart';
import 'widgets/metric_card.dart';
import 'widgets/record_hero_card.dart';
import 'widgets/sport_picker.dart';
import 'widgets/watch_card.dart';
import 'widgets/weekly_chart.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key, this.onStartRecording});

  /// Switches the app to the Record tab.
  final VoidCallback? onStartRecording;

  static String _greeting(DateTime now) {
    final hour = now.hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  static String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    return hours > 0 ? '${hours}j ${minutes}m' : '${minutes}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summary = ref.watch(homeSummaryProvider);
    final sport = ref.watch(selectedSportProvider);
    final watch = ref.watch(watchStatusProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(homeSummaryProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              _Header(greeting: _greeting(DateTime.now())),
              const SizedBox(height: 20),
              const SportPicker(),
              const SizedBox(height: 16),
              RecordHeroCard(sport: sport, onPressed: onStartRecording),
              const SizedBox(height: 24),
              Text('Minggu ini', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              summary.when(
                loading: () => const _SummarySkeleton(),
                error: (error, _) => _SummaryError(
                  onRetry: () => ref.invalidate(homeSummaryProvider),
                ),
                data: (data) => Row(
                  children: [
                    Expanded(
                      child: MetricCard(
                        icon: Icons.route_outlined,
                        label: 'Jarak',
                        value: data.distanceKm.toStringAsFixed(1),
                        unit: 'km',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricCard(
                        icon: Icons.timer_outlined,
                        label: 'Durasi',
                        value: _formatDuration(data.movingTime),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricCard(
                        icon: Icons.directions_bike_outlined,
                        label: 'Aktivitas',
                        value: '${data.activityCount}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              summary.maybeWhen(
                data: (data) => WeeklyChart(
                  dailyKm: data.dailyDistanceKm,
                  today: DateTime.now().weekday,
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: 28),
              Text('Kesehatan & perangkat', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              WatchCard(
                status: watch,
                onConnect: () => showWearableSheet(context),
                onDisconnect: ref
                    .read(wearableControllerProvider.notifier)
                    .disconnect,
              ),
              const SizedBox(height: 28),
              Text('Rute tersimpan', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              const EmptySectionCard(
                icon: Icons.bookmark_border,
                title: 'Belum ada rute tersimpan',
                message:
                    'Rute yang Anda simpan akan muncul di sini. Pembuatan rute tersedia di tahap berikutnya.',
              ),
              const SizedBox(height: 28),
              Text('Aktivitas terbaru', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              EmptySectionCard(
                icon: Icons.directions_bike_outlined,
                title: 'Belum ada aktivitas',
                message:
                    'Rekam perjalanan pertama Anda dan hasilnya akan tampil di sini.',
                actionLabel: onStartRecording == null ? null : 'Mulai merekam',
                onAction: onStartRecording,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.greeting});

  final String greeting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(
            Icons.person,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                'Siap bersepeda?',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;

    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 96,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryError extends StatelessWidget {
  const _SummaryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptySectionCard(
      icon: Icons.error_outline,
      title: 'Gagal memuat ringkasan',
      message: 'Periksa koneksi Anda lalu coba lagi.',
      actionLabel: 'Coba lagi',
      onAction: onRetry,
    );
  }
}
