import 'package:flutter/material.dart';

import '../../../app/widgets/placeholder_view.dart';

class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderView(
      title: 'Explore',
      icon: Icons.map_outlined,
      message: 'Peta dan pencarian rute sedang disiapkan (Fase C).',
    );
  }
}
