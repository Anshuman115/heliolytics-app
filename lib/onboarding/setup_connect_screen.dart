import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/components/helio_wizard_step_header.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/sync/session_state.dart';
import 'package:heliolytics/sync/sync_orchestrator.dart';

class SetupConnectScreen extends ConsumerStatefulWidget {
  const SetupConnectScreen({super.key});

  @override
  ConsumerState<SetupConnectScreen> createState() => _SetupConnectScreenState();
}

class _SetupConnectScreenState extends ConsumerState<SetupConnectScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _connect());
  }

  Future<void> _connect() =>
      ref.read(syncOrchestratorProvider.notifier).connectForSetup();

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(syncOrchestratorProvider);
    ref.listen(syncOrchestratorProvider, (prev, next) {
      if (next.state == SessionState.connected) {
        context.push(SetupWizard.after(Routes.setupConnect));
      }
    });

    return Scaffold(
      appBar: HelioTopBar(showBack: true, onBack: () => context.pop()),
      body: Padding(
        padding: const EdgeInsets.all(HelioSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HelioWizardStepHeader(
              step: SetupWizard.stepNumber(Routes.setupConnect),
              totalSteps: SetupWizard.stepCount,
              title: 'Connecting',
            ),
            const SizedBox(height: HelioSpacing.xl),
            _step(
              'Connecting',
              snap.state != SessionState.idle &&
                  snap.state != SessionState.noAuthKey,
            ),
            _step('Authenticating', _pastAuthentication(snap.state)),
            _step('Connected', snap.state == SessionState.connected),
            if (snap.state == SessionState.error) ...[
              const SizedBox(height: HelioSpacing.lg),
              Text(
                snap.errorMessage ?? 'Connection failed',
                style: HelioTypography.bodyMuted,
              ),
              const SizedBox(height: HelioSpacing.md),
              HelioPrimaryButton(label: 'Retry', onPressed: _connect),
            ],
          ],
        ),
      ),
    );
  }

  /// Authentication happens inside the connection attempt, so it is shown as
  /// done once the attempt has finished, successfully or not.
  static bool _pastAuthentication(SessionState state) => switch (state) {
    SessionState.connected ||
    SessionState.fetching ||
    SessionState.error => true,
    SessionState.noAuthKey ||
    SessionState.idle ||
    SessionState.connecting => false,
  };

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
