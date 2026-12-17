import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/config/server_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Debug builds remember a server address chosen on the login screen.
  String? savedUrl;
  if (kDebugMode) {
    try {
      savedUrl = await const ServerUrlStore().read();
    } catch (_) {
      // Fall back to the build-time default.
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        if (savedUrl != null)
          apiBaseUrlProvider.overrideWith(
            () => ApiBaseUrlNotifier(initial: savedUrl),
          ),
      ],
      child: const KineTraxApp(),
    ),
  );
}
