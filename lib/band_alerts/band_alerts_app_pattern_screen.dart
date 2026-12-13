// ignore_for_file: deprecated_member_use

// The old app pattern screen. Ticket 073 replaces this screen and the
// call pattern screen with the Pen Y5 and Y6 pages; it stays wired until
// then so the pattern routes keep working.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_provider.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/modules/strap/views/vibration_pattern_form.dart';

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
    ref.watch(bandAlertsAppPatternsProvider);
    final initial = ref
        .read(bandAlertsAppPatternsProvider.notifier)
        .patternFor(args.packageId);

    return Scaffold(
      backgroundColor: HelioColors.canvas,
      appBar: AppBar(
        title: Text('${args.label} pattern'),
        backgroundColor: HelioColors.canvas,
      ),
      body: VibrationPatternForm(
        key: ValueKey('${args.packageId}-${initial.onOffMs.join(',')}'),
        initial: initial,
        slot: VibrationSlot.appAlerts,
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
