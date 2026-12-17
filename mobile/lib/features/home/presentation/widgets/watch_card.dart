import 'package:flutter/material.dart';

import '../../application/home_summary.dart';

/// Smartwatch status and the health readings it provides.
class WatchCard extends StatelessWidget {
  const WatchCard({
    super.key,
    required this.status,
    this.onConnect,
    this.onDisconnect,
  });

  final WatchStatus status;
  final VoidCallback? onConnect;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final connected = status is WatchConnected
        ? status as WatchConnected
        : null;
    final snapshot = connected?.snapshot;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.watch_outlined,
                color: connected == null
                    ? scheme.onSurfaceVariant
                    : scheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connected?.deviceName ?? 'Smartwatch',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      connected == null ? 'Belum terhubung' : 'Terhubung',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (connected == null)
                OutlinedButton(
                  onPressed: onConnect,
                  child: const Text('Hubungkan'),
                )
              else
                TextButton(
                  onPressed: onDisconnect,
                  child: const Text('Putuskan'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Reading(
                  icon: Icons.favorite_border,
                  label: 'Detak jantung',
                  value: snapshot?.heartRateBpm?.toString(),
                  unit: 'bpm',
                ),
              ),
              Expanded(
                child: _Reading(
                  icon: Icons.directions_walk,
                  label: 'Langkah',
                  value: snapshot?.steps?.toString(),
                ),
              ),
              Expanded(
                child: _Reading(
                  icon: Icons.bedtime_outlined,
                  label: 'Tidur',
                  value: snapshot?.sleep == null
                      ? null
                      : '${snapshot!.sleep!.inHours}j ${snapshot.sleep!.inMinutes.remainder(60)}m',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.icon,
    required this.label,
    required this.value,
    this.unit,
  });

  final IconData icon;
  final String label;
  final String? value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        Icon(icon, size: 20, color: scheme.primary),
        const SizedBox(height: 6),
        Text(
          value == null ? '—' : (unit == null ? value! : '$value $unit'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
