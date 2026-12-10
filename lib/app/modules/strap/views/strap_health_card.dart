import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_health_config_provider.dart';

class StrapHealthCard extends ConsumerStatefulWidget {
  const StrapHealthCard({super.key});

  @override
  ConsumerState<StrapHealthCard> createState() => _StrapHealthCardState();
}

class _StrapHealthCardState extends ConsumerState<StrapHealthCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(strapHealthConfigProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(strapHealthConfigProvider);
    final config = state.config;
    final enabled = !state.isBusy && config != null;
    final lowAlert = config?.spo2LowAlert;

    return HelioSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Strap health', style: HelioTypography.sectionTitle),
          Text(
            'The app sends your choice when the strap connects and shows what the strap reports.',
            style: HelioTypography.bodyMuted,
          ),
          const SizedBox(height: HelioSpacing.md),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('All-day blood oxygen'),
            subtitle: Text(
              _subtitle(
                state,
                state.desired.allDay,
                config?.spo2AllDay,
                _onOffLabel,
              ),
            ),
            value: config?.spo2AllDay ?? false,
            onChanged: enabled
                ? (value) => ref
                      .read(strapHealthConfigProvider.notifier)
                      .setAllDay(value)
                : null,
          ),
          DropdownButtonFormField<int>(
            value:
                lowAlert != null &&
                    strapHealthLowAlertChoices.contains(lowAlert)
                ? lowAlert
                : null,
            decoration: InputDecoration(
              labelText: 'Low blood-oxygen alert',
              helperText: _subtitle(
                state,
                state.desired.lowAlert,
                lowAlert,
                _thresholdLabel,
              ),
              helperMaxLines: 2,
            ),
            items: strapHealthLowAlertChoices
                .map(
                  (value) => DropdownMenuItem<int>(
                    value: value,
                    child: Text(_thresholdLabel(value)),
                  ),
                )
                .toList(),
            onChanged: enabled
                ? (value) {
                    if (value != null) {
                      ref
                          .read(strapHealthConfigProvider.notifier)
                          .setLowAlert(value);
                    }
                  }
                : null,
          ),
          const SizedBox(height: HelioSpacing.md),
          Text(
            'Blood-oxygen checks can use battery. Battery life and measurement cadence vary by strap firmware; this is not a medical measurement or diagnosis.',
            style: HelioTypography.bodyMuted,
          ),
          if (state.error != null) ...[
            const SizedBox(height: HelioSpacing.sm),
            Text(
              state.error!,
              style: const TextStyle(color: HelioColors.error),
            ),
          ],
          const SizedBox(height: HelioSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: state.isBusy
                  ? null
                  : () => ref.read(strapHealthConfigProvider.notifier).load(),
              icon: const Icon(Icons.refresh),
              label: const Text('Read again'),
            ),
          ),
        ],
      ),
    );
  }

  String _subtitle<T>(
    StrapHealthConfigState state,
    T? desired,
    T? actual,
    String Function(T?) label,
  ) {
    final choice = 'Your choice: ${label(desired)}';
    if (state.phase == StrapHealthConfigPhase.applying) {
      return '$choice · applying';
    }
    if (actual == null) return '$choice · unknown';
    final reports = 'strap reports ${label(actual)}';
    if (desired != null && desired != actual) {
      return '$choice · mismatch · $reports';
    }
    return '$choice · $reports';
  }

  String _onOffLabel(bool? value) =>
      value == null ? 'not set' : (value ? 'on' : 'off');

  String _thresholdLabel(int? value) =>
      value == null ? 'not set' : (value == 0 ? 'Off' : '$value%');
}
