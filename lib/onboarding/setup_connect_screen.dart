import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/onboarding/setup_step_page.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';

enum _Attempt { connecting, connected, failed }

class SetupConnectScreen extends ConsumerStatefulWidget {
  const SetupConnectScreen({super.key});

  @override
  ConsumerState<SetupConnectScreen> createState() => _SetupConnectScreenState();
}

class _SetupConnectScreenState extends ConsumerState<SetupConnectScreen> {
  _Attempt _attempt = _Attempt.connecting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _connect());
  }

  Future<void> _connect() async {
    setState(() => _attempt = _Attempt.connecting);
    final ok = await ref
        .read(syncOrchestratorProvider.notifier)
        .connectForSetup();
    if (!mounted) return;
    setState(() => _attempt = ok ? _Attempt.connected : _Attempt.failed);
    if (ok) Get.toNamed(SetupWizard.after(Routes.setupConnect));
  }

  @override
  Widget build(BuildContext context) {
    final error = ref.watch(syncOrchestratorProvider);

    return SetupStepPage(
      route: Routes.setupConnect,
      title: 'Connecting',
      children: [
        _step('Connecting', true),
        // Authentication happens inside the connection attempt, so it is
        // shown as done once the attempt has finished, either way.
        _step('Authenticating', _attempt != _Attempt.connecting),
        _step('Connected', _attempt == _Attempt.connected),
        if (_attempt == _Attempt.failed) ...[
          const SizedBox(height: HelioSpacing.lg),
          Text(error ?? 'Connection failed', style: HelioTypography.bodyMuted),
          const SizedBox(height: HelioSpacing.md),
          HelioPrimaryButton(label: 'Retry', onPressed: _connect),
        ],
      ],
    );
  }

  Widget _step(String label, bool done) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: HelioSpacing.sm),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_circle : Icons.radio_button_unchecked,
            color: done ? HelioColors.optimalGreen : HelioColors.textMuted,
            size: 20,
          ),
          const SizedBox(width: HelioSpacing.md),
          Text(label, style: HelioTypography.body),
        ],
      ),
    );
  }
}
