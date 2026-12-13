// ignore_for_file: deprecated_member_use

// The old call pattern screen. Ticket 073 replaces this screen and the
// app pattern screen with the Pen Y5 and Y6 pages; it stays wired until
// then so the pattern routes keep working.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_provider.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/modules/strap/views/vibration_pattern_form.dart';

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
        slot: VibrationSlot.incomingCall,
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
