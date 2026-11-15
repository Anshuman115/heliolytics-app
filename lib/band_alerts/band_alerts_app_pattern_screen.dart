import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_provider.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_form.dart';

class BandAlertsAppPatternArgs {
  final String packageId;
  final String label;
  const BandAlertsAppPatternArgs({required this.packageId, required this.label});
}

class BandAlertsAppPatternScreen extends ConsumerWidget {
  final BandAlertsAppPatternArgs args;
  const BandAlertsAppPatternScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial =
        ref.watch(bandAlertsAppPatternsProvider)[args.packageId] ??
        VibrationPattern.appAlertsDefault;

    return Scaffold(
      backgroundColor: HelioColors.canvas,
      appBar: AppBar(
        title: Text('${args.label} pattern'),
        backgroundColor: HelioColors.canvas,
      ),
      body: VibrationPatternForm(
        key: ValueKey('${args.packageId}-${initial.onOffMs.join(',')}'),
        initial: initial,
        defaultPattern: VibrationPattern.appAlertsDefault,
        type: vibrationTypeAppAlerts,
        hint: 'Enter ON/OFF durations in milliseconds.\n${args.packageId}',
        onSave: (pattern) async {
          await ref
              .read(bandAlertsAppPatternsProvider.notifier)
              .setPattern(args.packageId, pattern);
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }
}
