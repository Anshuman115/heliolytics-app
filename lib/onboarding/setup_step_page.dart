import 'package:flutter/material.dart';
import 'package:heliolytics/viaduct/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/components/helio_wizard_step_header.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';

/// Shell shared by the setup wizard screens: back bar, step indicator for
/// [route], the screen's [children], and an optional [action] pinned to the
/// bottom. With an [action], the children scroll above it so a keyboard never
/// pushes the content off screen; without one they fill the body and may use
/// [Expanded].
class SetupStepPage extends StatelessWidget {
  const SetupStepPage({
    super.key,
    required this.route,
    required this.title,
    required this.children,
    this.action,
    this.barTitle,
  });

  final String route;
  final String title;
  final List<Widget> children;
  final Widget? action;
  final String? barTitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HelioTopBar(showBack: true, title: barTitle),
      body: Padding(
        padding: const EdgeInsets.all(HelioSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HelioWizardStepHeader(
              step: SetupWizard.stepNumber(route),
              totalSteps: SetupWizard.stepCount,
              title: title,
            ),
            const SizedBox(height: HelioSpacing.lg),
            if (action case final action?) ...[
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
              const SizedBox(height: HelioSpacing.lg),
              action,
            ] else
              ...children,
          ],
        ),
      ),
    );
  }
}
