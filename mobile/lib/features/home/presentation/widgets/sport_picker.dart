import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sport/sport_type.dart';

/// Horizontal list of sports; the selection feeds the Record tab.
class SportPicker extends ConsumerWidget {
  const SportPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedSportProvider);
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: SportType.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final sport = SportType.values[index];
          final isSelected = sport == selected;

          return Semantics(
            button: true,
            selected: isSelected,
            label: sport.label,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () =>
                  ref.read(selectedSportProvider.notifier).select(sport),
              child: Container(
                width: 76,
                decoration: BoxDecoration(
                  color: isSelected
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected ? scheme.primary : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      sport.icon,
                      color: isSelected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sport.label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
