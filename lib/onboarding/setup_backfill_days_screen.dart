import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/onboarding/setup_step_page.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/components/helio_text_field.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';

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
    final orchestrator = ref.read(syncOrchestratorProvider.notifier);
    Get.offAllNamed(SetupWizard.after(Routes.setupBackfillDays));
    final outcome = await orchestrator.startSetupSync(days);
    Get.snackbar('First sync', outcome.message);
  }

  @override
  Widget build(BuildContext context) {
    return SetupStepPage(
      route: Routes.setupBackfillDays,
      title: 'First sync range',
      children: [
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
      ],
      action: HelioPrimaryButton(
        label: 'Start syncing',
        onPressed: _chosen != null && _chosen! > 0 ? _finish : null,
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
