// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Goes back from the setup step [route] to the step before it.
///
/// Pops when that step is the route below; otherwise (a cold start resumed
/// here, or the gate replaced the stack) it replaces [route] with it. The
/// setup gate keeps the step open instead of sending the user forward again.
///
/// A deliberate re-pair opened from a strap page leaves the wizard there
/// instead of walking its steps backwards: Back keeps the one Home below and
/// never sends a paired phone into key entry.
void setupBack(String route) {
  final previous = SetupWizard.before(route);
  final below = Get.previousRoute;
  final canPop = Get.key.currentState?.canPop() ?? false;
  if (canPop &&
      route == SetupWizard.first &&
      below.isNotEmpty &&
      !SetupWizard.contains(below)) {
    Get.back<void>();
    return;
  }
  Get.find<SetupStateService>().backTo = previous;
  if (below == previous && canPop) {
    Get.back<void>();
  } else {
    unawaited(Get.offNamed<void>(previous));
  }
}

/// The wizard header text for the setup step at [route]: `STEP 3 OF 6`.
String setupStepLabel(String route) =>
    'STEP ${SetupWizard.stepNumber(route)} OF ${SetupWizard.stepCount}';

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
    this.onBack,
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
       activeSegment = 0,
       onBack = null;

  /// `SETUP` on Welcome, `STEP 1 OF 6` on About you. Null with [backBar].
  final String? stepLabel;

  /// Back to the previous step, from the wizard header and the system back
  /// button. Null on Welcome, which has nothing before it.
  final VoidCallback? onBack;

  /// The back bar of a page opened outside setup; null in the wizard.
  final Widget? backBar;

  /// How many progress segments are filled; zero on Welcome.
  final int activeSegment;
  final List<String> titleLines;
  final Widget body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final onBack = this.onBack;
    final screen = TdScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          if (backBar case final bar?)
            bar
          else ...[
            _WizardHeader(stepLabel: stepLabel!, onBack: onBack),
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
    if (onBack == null) return screen;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: screen,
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
        children: [action, if (footer != null) footer!],
      ),
    );
  }
}

class _WizardHeader extends StatelessWidget {
  const _WizardHeader({required this.stepLabel, required this.onBack});

  final String stepLabel;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final helio = Text(
      'HELIO',
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwBold,
        letterSpacing: 2,
        height: 15 / TdSize.fsSm,
        color: colors.ink,
      ),
    );
    return Padding(
      padding: onBack == null
          ? const EdgeInsets.fromLTRB(TdSize.sp6, TdSize.sp4, TdSize.sp6, 0)
          : const EdgeInsets.fromLTRB(0, 0, TdSize.sp6, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (onBack case final back?)
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // The 30 px button sits in a 48 px tap area, Android's minimum.
                MergeSemantics(
                  child: TdTap(
                    onTap: back,
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 9, 12, 9),
                        child: SizedBox(
                          width: 30,
                          height: 30,
                          child: FittedBox(
                            child: TdIconButton(
                              icon: TdIcons.chevronLeft,
                              label: 'Back',
                              onPressed: back,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                helio,
              ],
            )
          else
            helio,
          const SizedBox(width: TdSize.sp8),
          Expanded(
            child: Text(
              stepLabel,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                letterSpacing: 1.2,
                height: 14 / TdSize.fsCaption,
                color: colors.mut,
              ),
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
          for (var i = 0; i < SetupWizard.stepCount; i++)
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

  /// The most the title grows, so its longest word stays on one line.
  static const double _maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: _maxTextScale);
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsDisplayXs,
      fontWeight: TdWeight.fwBold,
      letterSpacing: -1.6,
      height: 0.98,
      color: colors.ink,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp6,
        TdSize.sp16,
        TdSize.sp6,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Text(line, style: style, textScaler: scaler),
        ],
      ),
    );
  }
}
