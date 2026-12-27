// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';

/// What the test found: its four lines, and one sentence for the one that
/// failed.
class AiChecksCard extends StatelessWidget {
  const AiChecksCard({
    super.key,
    required this.checks,
    required this.onPlan,
    this.nothingSaved = false,
  });

  final AiChecks checks;

  /// The test ran on the owner's ChatGPT plan.
  final bool onPlan;

  /// The test came from a save that did not happen.
  final bool nothingSaved;

  @override
  Widget build(BuildContext context) {
    final lines = [
      (AiSettingsCopy.connected, checks.connected),
      (AiSettingsCopy.modelFound, checks.model),
      (AiSettingsCopy.streams, checks.streams),
      (AiSettingsCopy.tools, checks.tools),
    ];
    // The server stops at the first check that fails.
    final failed = lines.indexWhere((line) => !line.$2);
    return Semantics(
      liveRegion: true,
      child: AiCard(
        spacing: TdSize.sp8,
        children: [
          AiText.title(
            checks.passed
                ? AiSettingsCopy.testPassed
                : AiSettingsCopy.testFailed,
          ),
          for (final (index, line) in lines.indexed)
            _CheckLine(
              label: line.$1,
              result: line.$2
                  ? _Result.passed
                  : (index == failed ? _Result.failed : _Result.notTried),
            ),
          if (!checks.passed) ...[
            SetupFieldError(
              AiSettingsCopy.checkProblem(checks, onPlan: onPlan),
            ),
            if (nothingSaved) const AiText.body(AiSettingsCopy.nothingSaved),
          ],
        ],
      ),
    );
  }
}

enum _Result { passed, failed, notTried }

class _CheckLine extends StatelessWidget {
  const _CheckLine({required this.label, required this.result});

  final String label;
  final _Result result;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (icon, color, word) = switch (result) {
      _Result.passed => (TdIcons.check, colors.ink, AiSettingsCopy.passed),
      _Result.failed => (TdIcons.x, colors.acx, AiSettingsCopy.failed),
      _Result.notTried => (TdIcons.minus, colors.mut, AiSettingsCopy.notTried),
    };
    TextStyle style(FontWeight weight) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBody,
      fontWeight: weight,
      color: color,
    );
    return MergeSemantics(
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(icon, size: 16, color: color),
          // The result moves under the check when both do not fit.
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: TdSize.sp8,
              children: [
                Text(label, style: style(TdWeight.fwMedium)),
                Text(word, style: style(TdWeight.fwRegular)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
