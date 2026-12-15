import 'package:flutter/material.dart';

import '../../../app/widgets/placeholder_view.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderView(
      title: 'Profile',
      icon: Icons.person_outline,
      message: 'Login dan profil akan tersedia di Fase C.',
    );
  }
}
