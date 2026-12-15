import 'package:flutter/material.dart';

import '../../../app/widgets/placeholder_view.dart';

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderView(
      title: 'Community',
      icon: Icons.groups_outlined,
      message: 'Fitur komunitas akan hadir setelah MVP.',
    );
  }
}
