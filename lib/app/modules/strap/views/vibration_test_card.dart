import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/ui/components/settings_action_button.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/modules/strap/controllers/vibration_test_provider.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class _TestCopy {
  const _TestCopy({
    required this.title,
    required this.icon,
    required this.color,
    required this.connectedHint,
    required this.buzzing,
    required this.done,
    required this.error,
    required this.idle,
    required this.buzzingLabel,
    required this.idleLabel,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String connectedHint;
  final String buzzing;
  final String done;
  final String error;
  final String idle;
  final String buzzingLabel;
  final String idleLabel;
}

final _appAlertMs = VibrationSlot.appAlerts.defaultPattern.onOffMs;

final _copy = {
  VibrationTest.findDevice: _TestCopy(
    title: 'Test vibration',
    icon: Icons.vibration,
    color: Color(0xFFFFB300),
    connectedHint: 'Strap connected — test should buzz right away.',
    buzzing: 'Strap should be buzzing now.',
    done: 'Strap stays connected after sync.',
    error: 'Buzzes the strap via find-device.',
    idle: 'Uses the shared strap connection. Sync first for instant buzz.',
    buzzingLabel: 'BUZZING…',
    idleLabel: 'TEST',
  ),
  VibrationTest.pattern: _TestCopy(
    title: 'Test pattern (0x0018)',
    icon: Icons.waves,
    color: Color(0xFF7E57C2),
    connectedHint:
        'App-alert pattern: ${_appAlertMs[0]}ms on, ${_appAlertMs[1]}ms off.',
    buzzing: 'Sending pattern test buzz…',
    done: 'If no buzz, Helio may not support 0x0018.',
    error: 'Encrypted pattern test on endpoint 0x0018.',
    idle: 'Try-vibration flag — separate from find-device 0x001a.',
    buzzingLabel: 'TESTING…',
    idleLabel: 'TEST PATTERN',
  ),
};

class VibrationTestCard extends ConsumerWidget {
  const VibrationTestCard({super.key, required this.test});

  final VibrationTest test;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = _copy[test]!;
    final run = ref.watch(vibrationTestProvider(test));
    final bandConnected = ref.watch(bandSessionProvider).isConnected;
    final err = run.errorMessage;

    return HelioSurfaceCard(
      padding: const EdgeInsets.all(HelioSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.title,
            style: HelioTypography.body.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: HelioSpacing.xs),
          Text(
            _subtitle(copy, run.phase, bandConnected),
            style: HelioTypography.bodyMuted.copyWith(fontSize: 12),
          ),
          if (err != null) ...[
            const SizedBox(height: HelioSpacing.sm),
            Text(
              err,
              style: HelioTypography.bodyMuted.copyWith(
                color: HelioColors.error,
              ),
            ),
          ],
          const SizedBox(height: HelioSpacing.md),
          SettingsActionButton(
            icon: copy.icon,
            label: _buttonLabel(copy, run.phase),
            color: copy.color,
            loading: run.isBusy,
            onTap: run.isBusy
                ? null
                : () => ref.read(vibrationTestProvider(test).notifier).run(),
          ),
        ],
      ),
    );
  }

  String _subtitle(_TestCopy copy, VibrationTestPhase phase, bool connected) {
    if (connected && phase != VibrationTestPhase.connecting) {
      return copy.connectedHint;
    }
    return switch (phase) {
      VibrationTestPhase.connecting => 'Connecting to strap…',
      VibrationTestPhase.buzzing => copy.buzzing,
      VibrationTestPhase.done => copy.done,
      VibrationTestPhase.error => copy.error,
      VibrationTestPhase.idle => copy.idle,
    };
  }

  String _buttonLabel(_TestCopy copy, VibrationTestPhase phase) =>
      switch (phase) {
        VibrationTestPhase.connecting => 'CONNECTING…',
        VibrationTestPhase.buzzing => copy.buzzingLabel,
        VibrationTestPhase.done => 'TEST AGAIN',
        _ => copy.idleLabel,
      };
}
