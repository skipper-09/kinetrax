import 'package:flutter/material.dart';

/// Seven bars (Monday first) of daily distance, with today highlighted.
class WeeklyChart extends StatelessWidget {
  const WeeklyChart({super.key, required this.dailyKm, required this.today});

  final List<double> dailyKm;

  /// 1 = Monday ... 7 = Sunday, as in [DateTime.weekday].
  final int today;

  static const _days = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];
  static const _barAreaHeight = 96.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxKm = dailyKm.fold<double>(0, (a, b) => b > a ? b : a);
    final hasData = maxKm > 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: _barAreaHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: 14,
                        height: hasData
                            ? 6 + (_barAreaHeight - 6) * (dailyKm[i] / maxKm)
                            : 6,
                        decoration: BoxDecoration(
                          color: i + 1 == today
                              ? scheme.primary
                              : scheme.primary.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    _days[i],
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: i + 1 == today
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
          if (!hasData) ...[
            const SizedBox(height: 10),
            Text(
              'Belum ada aktivitas minggu ini.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
