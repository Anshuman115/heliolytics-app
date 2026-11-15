import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/strap/dump/raw_dump_card.dart';
import 'package:heliolytics/strap/vibration/vibration_test_card.dart';
import 'package:heliolytics/strap/vibration/vibration_test_provider.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HelioTopBar(showBack: true, onBack: () => context.pop(), title: 'Diagnostics'),
      body: ListView(
        padding: const EdgeInsets.all(HelioSpacing.lg),
        children: const [
          VibrationTestCard(test: VibrationTest.findDevice),
          SizedBox(height: HelioSpacing.md),
          VibrationTestCard(test: VibrationTest.pattern),
          SizedBox(height: HelioSpacing.md),
          RawDumpCard(),
        ],
      ),
    );
  }
}
