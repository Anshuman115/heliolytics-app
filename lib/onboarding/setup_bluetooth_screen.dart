import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:get/get.dart';
import 'package:heliolytics/viaduct/routes/app_routes.dart';
import 'package:heliolytics/onboarding/setup_step_page.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class SetupBluetoothScreen extends StatefulWidget {
  const SetupBluetoothScreen({super.key});

  @override
  State<SetupBluetoothScreen> createState() => _SetupBluetoothScreenState();
}

class _SetupBluetoothScreenState extends State<SetupBluetoothScreen> {
  StreamSubscription<BluetoothAdapterState>? _sub;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    _sub = FlutterBluePlus.adapterState.listen((s) {
      if (s == BluetoothAdapterState.on && mounted) {
        Get.toNamed(SetupWizard.after(Routes.setupBluetooth));
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _enable() async {
    setState(() => _requesting = true);
    await FlutterBluePlus.turnOn();
    if (mounted) setState(() => _requesting = false);
  }

  @override
  Widget build(BuildContext context) {
    return SetupStepPage(
      route: Routes.setupBluetooth,
      title: 'Turn on Bluetooth',
      children: [
        Text(
          'Heliolytics needs Bluetooth on to find and pair your strap.',
          style: HelioTypography.bodyMuted,
        ),
      ],
      action: HelioPrimaryButton(
        label: 'Enable Bluetooth',
        loading: _requesting,
        onPressed: _enable,
      ),
    );
  }
}
