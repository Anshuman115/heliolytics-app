import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/app/modules/diagnostics/views/raw_dump_card.dart';
import 'package:heliolytics/app/modules/strap/views/vibration_test_card.dart';
import 'package:heliolytics/app/modules/strap/controllers/vibration_test_provider.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const HelioTopBar(showBack: true, title: 'Diagnostics'),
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
