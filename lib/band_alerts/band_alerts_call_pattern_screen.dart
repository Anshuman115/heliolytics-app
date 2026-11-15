import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_provider.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_form.dart';

class BandAlertsCallPatternScreen extends ConsumerWidget {
  const BandAlertsCallPatternScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pattern = ref.watch(bandAlertsCallPatternProvider);

    return Scaffold(
      backgroundColor: HelioColors.canvas,
      appBar: AppBar(
        title: const Text('Call pattern'),
        backgroundColor: HelioColors.canvas,
      ),
      body: VibrationPatternForm(
        key: ValueKey(pattern.onOffMs.join(',')),
        initial: pattern,
        defaultPattern: VibrationPattern.callDefault,
        type: vibrationTypeIncomingCall,
        hint: 'Repeats while the phone is ringing.',
        onSave: (parsed) async {
          await ref
              .read(bandAlertsCallPatternProvider.notifier)
              .setPattern(parsed);
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }
}
