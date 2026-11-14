import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/strap/dump/raw_dump_card.dart';
import 'package:heliolytics/strap/vibration/test_vibration_card.dart';
import 'package:heliolytics/strap/vibration/test_vibration_pattern_card.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HelioTopBar(showBack: true, onBack: () => context.pop(), title: 'Diagnostics'),
      body: ListView(
        padding: const EdgeInsets.all(HelioSpacing.lg),
        children: const [
          TestVibrationCard(),
          SizedBox(height: HelioSpacing.md),
          TestVibrationPatternCard(),
          SizedBox(height: HelioSpacing.md),
          RawDumpCard(),
        ],
      ),
    );
  }
}
