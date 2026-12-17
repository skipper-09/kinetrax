import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'map_style.dart';

/// Round button that opens the base-map chooser. Hidden when a custom style
/// is configured.
class MapLayerButton extends ConsumerWidget {
  const MapLayerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (MapStyle.hasCustomStyle) return const SizedBox.shrink();

    return FloatingActionButton.small(
      heroTag: null,
      tooltip: 'Pilihan peta',
      onPressed: () => _open(context, ref),
      child: const Icon(Icons.layers_outlined),
    );
  }

  void _open(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final selected = ref.watch(mapLayerProvider);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pilihan peta',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final layer in MapLayer.values)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(layer.icon),
                      title: Text(layer.label),
                      subtitle: Text(layer.description),
                      trailing: layer == selected
                          ? Icon(
                              Icons.check_circle,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : null,
                      selected: layer == selected,
                      onTap: () {
                        ref.read(mapLayerProvider.notifier).select(layer);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Attribution text required by the active tile provider.
class MapAttribution extends ConsumerWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = MapStyle.attributionFor(ref.watch(mapLayerProvider));
    if (text == null) return const SizedBox.shrink();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          text,
          style: const TextStyle(fontSize: 10, color: Colors.black87),
        ),
      ),
    );
  }
}
