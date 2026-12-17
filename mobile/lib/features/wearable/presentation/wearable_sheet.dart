import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/wearable/heart_rate_monitor.dart';
import '../application/wearable_controller.dart';

/// Bottom sheet to find a watch and connect to its heart-rate broadcast.
Future<void> showWearableSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const WearableSheet(),
  );
}

class WearableSheet extends ConsumerWidget {
  const WearableSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(wearableControllerProvider);
    final controller = ref.read(wearableControllerProvider.notifier);

    final heartRateDevices = state.devices
        .where((d) => d.advertisesHeartRate)
        .toList();
    final otherDevices = state.devices
        .where((d) => !d.advertisesHeartRate)
        .toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(
              'Hubungkan smartwatch',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            const _HowTo(),
            const SizedBox(height: 16),
            _StatusBlock(state: state, onDisconnect: controller.disconnect),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: state.status == WearableStatus.scanning
                    ? controller.stopScan
                    : (state.status == WearableStatus.connecting ||
                              state.isConnected
                          ? null
                          : controller.startScan),
                icon: state.status == WearableStatus.scanning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bluetooth_searching),
                label: Text(
                  state.status == WearableStatus.scanning
                      ? 'Mencari… (ketuk untuk berhenti)'
                      : 'Cari perangkat',
                ),
              ),
            ),
            if (state.blockedBySettings)
              TextButton(
                onPressed: controller.openSettings,
                child: const Text('Buka pengaturan aplikasi'),
              ),
            if (heartRateDevices.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Siaran detak jantung', style: theme.textTheme.titleSmall),
              for (final d in heartRateDevices)
                _DeviceTile(device: d, onTap: () => controller.connect(d)),
            ],
            if (otherDevices.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Perangkat lain di sekitar',
                style: theme.textTheme.titleSmall,
              ),
              Text(
                'Perangkat ini tidak mengiklankan layanan detak jantung. '
                'Jam Huawei yang sedang tersambung ke Huawei Health biasanya muncul di sini.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              for (final d in otherDevices)
                _DeviceTile(device: d, onTap: () => controller.connect(d)),
            ],
            if (state.status == WearableStatus.idle &&
                state.devices.isNotEmpty &&
                heartRateDevices.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Belum ada perangkat yang menyiarkan detak jantung. '
                  'Pastikan HR Data Broadcasts aktif di jam dan layar jam tetap menyala '
                  'di halaman itu selama mencari, lalu cari lagi.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '1. Di jam: buka Pengaturan → HR Data Broadcasts, lalu aktifkan.',
          ),
          const SizedBox(height: 4),
          const Text('2. Di sini: tekan Cari perangkat, lalu pilih jam Anda.'),
          const SizedBox(height: 8),
          Text(
            'Jika menu HR Data Broadcasts tidak ada, jam Anda belum mendukung '
            'fitur ini. Selama siaran aktif, jam bisa terputus dari Huawei Health.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBlock extends StatelessWidget {
  const _StatusBlock({required this.state, required this.onDisconnect});

  final WearableState state;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    switch (state.status) {
      case WearableStatus.connecting:
        return Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Menghubungkan ke ${state.deviceName} dan menunggu detak jantung pertama…',
              ),
            ),
          ],
        );
      case WearableStatus.connected:
        return Row(
          children: [
            Icon(Icons.favorite, color: theme.colorScheme.error),
            const SizedBox(width: 10),
            Text(
              '${state.heartRateBpm ?? '—'} bpm',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(state.deviceName ?? '')),
            TextButton(onPressed: onDisconnect, child: const Text('Putuskan')),
          ],
        );
      case WearableStatus.error:
        return Text(
          state.message ?? 'Terjadi kesalahan.',
          style: TextStyle(color: theme.colorScheme.error),
        );
      case WearableStatus.idle when state.message != null:
        return Text(state.message!);
      case WearableStatus.idle:
      case WearableStatus.scanning:
        return const SizedBox.shrink();
    }
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device, required this.onTap});

  final BleDevice device;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        device.advertisesHeartRate
            ? Icons.favorite_border
            : Icons.watch_outlined,
      ),
      title: Text(device.name),
      subtitle: Text('Sinyal ${device.rssi} dBm'),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
