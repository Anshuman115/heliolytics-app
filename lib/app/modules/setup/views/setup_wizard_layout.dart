// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';

/// The frame every setup step shares: wizard header, progress, title, body
/// and the CTA slot.
class SetupWizardLayout extends StatelessWidget {
  const SetupWizardLayout({
    super.key,
    required String this.stepLabel,
    required this.activeSegment,
    required this.titleLines,
    required this.body,
    required this.action,
  }) : backBar = null;

  /// The same frame for a page opened outside setup: [backBar] takes the place
  /// of the wizard header and the progress segments.
  const SetupWizardLayout.backBar({
    super.key,
    required Widget this.backBar,
    required this.titleLines,
    required this.body,
    required this.action,
  }) : stepLabel = null,
       activeSegment = 0;

  /// `SETUP` on Welcome, `STEP 1 OF 5` on About you. Null with [backBar].
  final String? stepLabel;

  /// The back bar of a page opened outside setup; null in the wizard.
  final Widget? backBar;

  /// How many progress segments are filled; zero on Welcome.
  final int activeSegment;
  final List<String> titleLines;
  final Widget body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          if (backBar case final bar?)
            bar
          else ...[
            _WizardHeader(stepLabel: stepLabel!),
            _Progress(activeSegment: activeSegment),
          ],
          _Title(lines: titleLines),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TdSize.sp6,
                TdSize.sp10,
                TdSize.sp6,
                0,
              ),
              child: body,
            ),
          ),
          action,
        ],
      ),
    );
  }
}

/// The CTA block: the 52 px setup button, plus an optional caption under it.
class SetupCta extends StatelessWidget {
  const SetupCta({super.key, required this.action, this.footer});

  final Widget action;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      child: Column(
        spacing: TdSize.sp6,
        mainAxisSize: MainAxisSize.min,
        children: [
          action,
          if (footer != null) footer!,
        ],
      ),
    );
  }
}

class _WizardHeader extends StatelessWidget {
  const _WizardHeader({required this.stepLabel});

  final String stepLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp6, TdSize.sp4, TdSize.sp6, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'HELIO',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwBold,
              letterSpacing: 2,
              height: 15 / TdSize.fsSm,
              color: colors.ink,
            ),
          ),
          Text(
            stepLabel,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: 1.2,
              height: 14 / TdSize.fsCaption,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.activeSegment});

  final int activeSegment;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      child: Row(
        spacing: TdSize.sp6,
        children: [
          for (var i = 0; i < 5; i++)
            Expanded(
              child: Container(
                height: TdSize.sp5,
                decoration: BoxDecoration(
                  color: i < activeSegment ? colors.ink : colors.dl,
                  borderRadius: BorderRadius.circular(TdSize.rBarLg),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsDisplayXs,
      fontWeight: TdWeight.fwBold,
      letterSpacing: -1.6,
      height: 0.98,
      color: colors.ink,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp6, TdSize.sp16, TdSize.sp6, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final line in lines) Text(line, style: style)],
      ),
    );
  }
}
