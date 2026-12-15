import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'theme.dart';

class KineTraxApp extends StatelessWidget {
  const KineTraxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KineTrax',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      home: const AppShell(),
    );
  }
}
