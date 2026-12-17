import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/login_page.dart';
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
      home: const _AuthGate(),
    );
  }
}

/// Shows the app only for signed-in users.
class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);

    return switch (auth.status) {
      AuthStatus.loading => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      AuthStatus.signedOut => const LoginPage(),
      AuthStatus.signedIn => const AppShell(),
    };
  }
}
