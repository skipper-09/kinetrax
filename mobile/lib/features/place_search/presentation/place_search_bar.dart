import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/place_search_controller.dart';
import '../data/place_repository.dart';

/// Search field with a results list. Lets people place the start of a route
/// without GPS.
class PlaceSearchBar extends ConsumerStatefulWidget {
  const PlaceSearchBar({super.key, required this.onSelected});

  final void Function(PlaceResult place) onSelected;

  @override
  ConsumerState<PlaceSearchBar> createState() => _PlaceSearchBarState();
}

class _PlaceSearchBarState extends ConsumerState<PlaceSearchBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    ref.read(placeSearchProvider.notifier).close();
  }

  void _pick(PlaceResult place) {
    _focus.unfocus();
    _controller.text = place.name;
    ref.read(placeSearchProvider.notifier).close();
    widget.onSelected(place);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(placeSearchProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(28),
          color: theme.colorScheme.surface,
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            onSubmitted: ref.read(placeSearchProvider.notifier).search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari tempat, jalan, atau kota',
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _controller.text.isEmpty && !state.isOpen
                  ? null
                  : IconButton(
                      tooltip: 'Hapus',
                      icon: const Icon(Icons.close),
                      onPressed: _clear,
                    ),
            ),
          ),
        ),
        if (state.isOpen) ...[
          const SizedBox(height: 6),
          Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(16),
            color: theme.colorScheme.surface,
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: _Results(state: state, onPick: _pick),
            ),
          ),
        ],
      ],
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state, required this.onPick});

  final PlaceSearchState state;
  final void Function(PlaceResult) onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    switch (state.status) {
      case PlaceSearchStatus.loading:
        return const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        );
      case PlaceSearchStatus.error:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            state.error ?? 'Pencarian gagal.',
            style: TextStyle(color: theme.colorScheme.error),
          ),
        );
      case PlaceSearchStatus.ready when state.results.isEmpty:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Tidak ada hasil untuk "${state.query}".'),
        );
      case PlaceSearchStatus.ready:
        return ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: state.results.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final place = state.results[i];
            return ListTile(
              dense: true,
              leading: const Icon(Icons.place_outlined),
              title: Text(
                place.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: place.address.isEmpty
                  ? null
                  : Text(
                      place.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
              onTap: () => onPick(place),
            );
          },
        );
      case PlaceSearchStatus.idle:
        return const SizedBox.shrink();
    }
  }
}
