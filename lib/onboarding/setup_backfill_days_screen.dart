// lib/screens/setup_backfill_days_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/components/helio_text_field.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/components/helio_wizard_step_header.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/sync/sync_orchestrator.dart';

const _presetDays = [7, 14, 20, 30, 60];

class SetupBackfillDaysScreen extends ConsumerStatefulWidget {
  const SetupBackfillDaysScreen({super.key});

  @override
  ConsumerState<SetupBackfillDaysScreen> createState() =>
      _SetupBackfillDaysScreenState();
}

class _SetupBackfillDaysScreenState
    extends ConsumerState<SetupBackfillDaysScreen> {
  int? _selected;
  bool _custom = false;
  final _customCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _customCtrl.addListener(_onCustomDaysChanged);
  }

  void _onCustomDaysChanged() {
    if (mounted && _custom) setState(() {});
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  int? get _chosen =>
      _custom ? int.tryParse(_customCtrl.text.trim()) : _selected;

  Future<void> _finish() async {
    final days = _chosen;
    if (days == null || days <= 0) return;
    context.go(SetupWizard.after(Routes.setupBackfillDays));
    await ref.read(syncOrchestratorProvider.notifier).startSetupSync(days);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HelioTopBar(showBack: true, onBack: () => context.pop()),
      body: Padding(
        padding: const EdgeInsets.all(HelioSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HelioWizardStepHeader(
              step: SetupWizard.stepNumber(Routes.setupBackfillDays),
              totalSteps: SetupWizard.stepCount,
              title: 'First sync range',
            ),
            const SizedBox(height: HelioSpacing.lg),
            Text(
              'How many days of past data should we pull from your strap?',
              style: HelioTypography.bodyMuted,
            ),
            const SizedBox(height: HelioSpacing.lg),
            Wrap(
              spacing: HelioSpacing.sm,
              runSpacing: HelioSpacing.sm,
              children: [
                for (final d in _presetDays)
                  _chip(
                    '$d days',
                    selected: !_custom && _selected == d,
                    onTap: () {
                      setState(() {
                        _custom = false;
                        _selected = d;
                      });
                    },
                  ),
                _chip(
                  'Custom',
                  selected: _custom,
                  onTap: () => setState(() => _custom = true),
                ),
              ],
            ),
            if (_custom) ...[
              const SizedBox(height: HelioSpacing.md),
              HelioTextField(
                controller: _customCtrl,
                hint: 'Number of days',
                keyboardType: TextInputType.number,
              ),
            ],
            const Spacer(),
            HelioPrimaryButton(
              label: 'Start syncing',
              onPressed: _chosen != null && _chosen! > 0 ? _finish : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: HelioSpacing.md,
          vertical: HelioSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? HelioColors.sleepBlue.withValues(alpha: 0.2)
              : HelioColors.surfaceElevated,
          borderRadius: BorderRadius.circular(HelioRadii.pill),
          border: Border.all(
            color: selected ? HelioColors.sleepBlue : HelioColors.border,
          ),
        ),
        child: Text(label, style: HelioTypography.body),
      ),
    );
  }
}
