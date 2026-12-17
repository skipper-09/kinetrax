import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/server_settings.dart';

/// Debug-only control to point the app at the dev server without a rebuild.
class ServerSettingsTile extends ConsumerWidget {
  const ServerSettingsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(apiBaseUrlProvider);
    final theme = Theme.of(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: const Icon(Icons.dns_outlined),
      title: const Text('Alamat server'),
      subtitle: Text(url, style: theme.textTheme.bodySmall),
      trailing: const Icon(Icons.edit_outlined, size: 18),
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => const _ServerDialog(),
      ),
    );
  }
}

class _ServerDialog extends ConsumerStatefulWidget {
  const _ServerDialog();

  @override
  ConsumerState<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends ConsumerState<_ServerDialog> {
  late final TextEditingController _controller;
  bool _testing = false;
  ConnectionCheck? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(apiBaseUrlProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _clean => _controller.text.trim().replaceAll(RegExp(r'/+$'), '');

  Future<void> _test() async {
    if (!ApiBaseUrlNotifier.isValid(_clean)) {
      setState(() => _error = 'Contoh: http://192.168.1.53:8001/api/v1');
      return;
    }
    setState(() {
      _testing = true;
      _error = null;
      _result = null;
    });
    final result = await checkConnection(_clean);
    if (mounted) {
      setState(() {
        _testing = false;
        _result = result;
      });
    }
  }

  Future<void> _save() async {
    try {
      await ref.read(apiBaseUrlProvider.notifier).update(_controller.text);
      if (mounted) Navigator.pop(context);
    } on ArgumentError {
      setState(() => _error = 'Contoh: http://192.168.1.53:8001/api/v1');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Alamat server'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: 'http://192.168.1.53:8001/api/v1',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'HP asli memakai IP komputer (cek dengan ipconfig). '
            '10.0.2.2 hanya untuk emulator.',
            style: theme.textTheme.bodySmall,
          ),
          if (_testing)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _result!.message,
                style: TextStyle(
                  color: _result!.reachable
                      ? Colors.green.shade700
                      : theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await ref.read(apiBaseUrlProvider.notifier).reset();
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Bawaan'),
        ),
        TextButton(
          onPressed: _testing ? null : _test,
          child: const Text('Uji koneksi'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}
