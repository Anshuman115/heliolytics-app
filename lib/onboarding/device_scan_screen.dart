import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/ui/components/helio_secondary_button.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/onboarding/setup_step_page.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class DeviceScanScreen extends ConsumerStatefulWidget {
  const DeviceScanScreen({super.key});

  @override
  ConsumerState<DeviceScanScreen> createState() => _DeviceScanScreenState();
}

class _DeviceScanScreenState extends ConsumerState<DeviceScanScreen> {
  final Map<String, _Device> _devices = {};
  bool _scanning = false;
  String? _error;
  StreamSubscription<List<ScanResult>>? _sub;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _sub?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  bool _isHelioDevice(String name) {
    final lower = name.toLowerCase();
    return lower.contains('helio') ||
        lower.contains('amazfit') ||
        lower.contains('mi band');
  }

  Future<void> _startScan() async {
    await _sub?.cancel();
    await FlutterBluePlus.stopScan();
    if (!mounted) return;
    setState(() {
      _devices.clear();
      _scanning = true;
      _error = null;
    });

    try {
      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        await FlutterBluePlus.turnOn();
        // Adapter activation is asynchronous; bound the wait for the ready event.
        await FlutterBluePlus.adapterState
            .where((s) => s == BluetoothAdapterState.on)
            .first
            .timeout(const Duration(seconds: 5));
      }

      // Keep the discovery window long enough to receive intermittent strap advertisements.
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));

      _sub = FlutterBluePlus.scanResults.listen((results) {
        setState(() {
          for (final r in results) {
            _devices[r.device.remoteId.str] = _Device(
              mac: r.device.remoteId.str,
              name: r.device.platformName.isNotEmpty
                  ? r.device.platformName
                  : '(no name)',
              rssi: r.rssi,
            );
          }
        });
      });

      // Allow the scan window to finish, but do not wait forever for its stop event.
      await FlutterBluePlus.isScanning
          .where((s) => !s)
          .first
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      AppLogger.instance.log('Device scan failed', tag: 'scan', error: e);
      setState(
        () => _error =
            'Could not scan for devices. Turn Bluetooth on and scan again.',
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _pick(_Device device) async {
    await FlutterBluePlus.stopScan();
    await _sub?.cancel();
    if (!mounted) return;
    await ref.read(strapPairingProvider).beginPairing(device.mac);
    if (mounted) Get.toNamed(SetupWizard.after(Routes.setupScan));
  }

  @override
  Widget build(BuildContext context) {
    final sorted = _devices.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));

    return SetupStepPage(
      route: Routes.setupScan,
      barTitle: 'Select Strap',
      title: 'Find your strap',
      children: [
        if (_scanning)
          const LinearProgressIndicator(color: HelioColors.sleepBlue),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: HelioSpacing.lg),
            child: Text(
              _error!,
              style: const TextStyle(color: HelioColors.error),
            ),
          ),
        if (sorted.isEmpty && !_scanning)
          Expanded(
            child: Center(
              child: Text(
                'No devices found. Tap Scan again to retry.',
                style: HelioTypography.bodyMuted,
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: HelioSpacing.lg),
              itemCount: sorted.length,
              itemBuilder: (_, i) => _tile(sorted[i]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: HelioSpacing.lg),
          child: HelioSecondaryButton(
            label: 'Scan again',
            icon: Icons.refresh,
            loading: _scanning,
            onPressed: _startScan,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: HelioSpacing.lg),
          child: Text(
            'Only Amazfit Helio strap devices are supported here.',
            textAlign: TextAlign.center,
            style: HelioTypography.bodyMuted,
          ),
        ),
      ],
    );
  }

  Widget _tile(_Device d) {
    final isHelio = _isHelioDevice(d.name);
    return Padding(
      padding: const EdgeInsets.only(bottom: HelioSpacing.sm),
      child: HelioSurfaceCard(
        onTap: () => _pick(d),
        padding: const EdgeInsets.all(HelioSpacing.md),
        child: Row(
          children: [
            Icon(Icons.watch, color: isHelio ? HelioColors.sleepBlue : HelioColors.textMuted),
            const SizedBox(width: HelioSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.name,
                    style: HelioTypography.body.copyWith(
                      fontWeight: isHelio ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  Text('${d.mac} · ${d.rssi} dBm', style: HelioTypography.bodyMuted),
                ],
              ),
            ),
            if (isHelio)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: HelioSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: HelioColors.sleepBlue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(HelioRadii.pill),
                ),
                child: Text('STRAP', style: HelioTypography.capsLabel.copyWith(fontSize: 9)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Device {
  final String mac, name;
  final int rssi;
  const _Device({required this.mac, required this.name, required this.rssi});
}
