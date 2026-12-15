import 'package:flutter/material.dart';

import '../../../app/widgets/placeholder_view.dart';

class RecordPage extends StatelessWidget {
  const RecordPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderView(
      title: 'Record',
      icon: Icons.fiber_manual_record_outlined,
      message: 'Perekaman GPS belum aktif. Fitur ini dikerjakan di Fase F.',
    );
  }
}
