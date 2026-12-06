import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:heliolytics/viaduct/routes/app_routes.dart';
import 'package:heliolytics/onboarding/setup_step_page.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/components/helio_secondary_button.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:permission_handler/permission_handler.dart';

class SetupPermissionScreen extends StatefulWidget {
  const SetupPermissionScreen({super.key});

  @override
  State<SetupPermissionScreen> createState() => _SetupPermissionScreenState();
}

class _SetupPermissionScreenState extends State<SetupPermissionScreen> {
  bool _requesting = false;
  bool _denied = false;

  Future<void> _request() async {
    setState(() {
      _requesting = true;
      _denied = false;
    });
    final results = await [Permission.bluetoothScan, Permission.bluetoothConnect].request();
    final granted = results.values.every((s) => s.isGranted);
    if (!mounted) return;
    if (granted) {
      setState(() => _requesting = false);
      Get.toNamed(SetupWizard.after(Routes.setupPermission));
    } else {
      setState(() {
        _requesting = false;
        _denied = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SetupStepPage(
      route: Routes.setupPermission,
      title: 'Allow nearby devices',
      children: [
        Text(
          'Heliolytics needs the "Nearby devices" permission to scan for your strap.',
          style: HelioTypography.bodyMuted,
        ),
        if (_denied) const _DeniedSection(),
      ],
      action: HelioPrimaryButton(
        label: 'Allow',
        loading: _requesting,
        onPressed: _request,
      ),
    );
  }
}

class _DeniedSection extends StatelessWidget {
  const _DeniedSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: HelioSpacing.lg),
        Text(
          'Permission denied. Enable it in system settings to continue.',
          style: HelioTypography.bodyMuted,
        ),
        const SizedBox(height: HelioSpacing.md),
        const HelioSecondaryButton(label: 'Open Settings', onPressed: openAppSettings),
      ],
    );
  }
}
