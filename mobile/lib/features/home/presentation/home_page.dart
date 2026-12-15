import 'package:flutter/material.dart';

import '../../../app/widgets/placeholder_view.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderView(
      title: 'Home',
      icon: Icons.home_outlined,
      message:
          'Ringkasan dan aktivitas terbaru akan muncul di sini setelah fitur tracking tersedia.',
    );
  }
}
