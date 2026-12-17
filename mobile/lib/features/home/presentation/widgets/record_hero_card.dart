import 'package:flutter/material.dart';

import '../../../../core/sport/sport_type.dart';

/// Prominent call to action that takes the user to the Record tab.
class RecordHeroCard extends StatelessWidget {
  const RecordHeroCard({super.key, required this.sport, this.onPressed});

  final SportType sport;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.tertiary],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mulai ${sport.label}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sport.usesGps
                      ? 'Rekam rute dan catat setiap kilometer.'
                      : 'Catat durasi dan detak jantung latihan Anda.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onPrimary.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onPressed,
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.onPrimary,
                    foregroundColor: scheme.primary,
                  ),
                  icon: const Icon(Icons.fiber_manual_record),
                  label: const Text('Record'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(
            sport.icon,
            size: 72,
            color: scheme.onPrimary.withValues(alpha: 0.25),
          ),
        ],
      ),
    );
  }
}
