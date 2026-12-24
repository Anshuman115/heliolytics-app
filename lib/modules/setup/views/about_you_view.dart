// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// About you: the optional profile that sharpens the load formula.
class AboutYouView extends GetView<SetupController> {
  const AboutYouView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = this.controller;
      final error = controller.aboutYouState == AboutYouState.error;
      final dateError = error && controller.birthDateProblem != null;
      final heightError = error && controller.heightProblem != null;
      final nameError = error && controller.nameProblem != null;
      final weightError = error && controller.weightProblem != null;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupAboutYou),
        activeSegment: SetupWizard.stepNumber(Routes.setupAboutYou),
        onBack: () => setupBack(Routes.setupAboutYou),
        titleLines: const ['Tell us', 'about you'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            const _OptionalNote(),
            _AboutYouForm(
              controller: controller,
              nameError: nameError,
              dateError: dateError,
              heightError: heightError,
              weightError: weightError,
            ),
            const Spacer(),
            const _SkipNote(),
          ],
        ),
        action: SetupCta(
          action: TdButton.setup(
            label: 'Continue',
            icon: TdIcons.arrowRight,
            disabled: error,
            onPressed: error
                ? null
                : () => unawaited(controller.continueAboutYou()),
          ),
          footer: error
              ? const _ErrorFooter()
              : controller.aboutYouSaveFailed.value
              ? const _ErrorFooter(
                  'This phone could not save it. Tap Continue again.',
                )
              : null,
        ),
      );
    });
  }
}

class _OptionalNote extends StatelessWidget {
  const _OptionalNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      'Optional · sharpens your load',
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        height: 15 / TdSize.fsSm,
        color: colors.mut,
      ),
    );
  }
}

class _SkipNote extends StatelessWidget {
  const _SkipNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      'you can skip this',
      style: TextStyle(
        fontFamily: TdFont.fontHand,
        fontSize: TdSize.fsH3,
        fontWeight: TdWeight.fwSemibold,
        height: 28 / TdSize.fsH3,
        color: colors.acx,
      ),
    );
  }
}

class _ErrorFooter extends StatelessWidget {
  const _ErrorFooter([this.text = 'Fix the errors to continue.']);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: double.infinity,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwRegular,
          height: 14 / TdSize.fsCaption,
          color: colors.mut,
        ),
      ),
    );
  }
}

class _AboutYouForm extends StatelessWidget {
  const _AboutYouForm({
    required this.controller,
    required this.nameError,
    required this.dateError,
    required this.heightError,
    required this.weightError,
  });

  final SetupController controller;
  final bool nameError;
  final bool dateError;
  final bool heightError;
  final bool weightError;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TdSize.sp14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp9,
        children: [
          SetupField(
            label: 'Name',
            value: controller.name.value,
            hint: 'Jane Doe',
            onChanged: controller.setName,
            invalid: nameError,
          ),
          if (nameError)
            SetupFieldError(
              controller.nameProblem == ProfileFieldIssue.nameControlCharacters
                  ? 'Remove control characters.'
                  : 'Keep under 100 characters.',
            ),
          SetupField(
            label: 'Birth date',
            value: controller.birthDate.value,
            hint: 'YYYY-MM-DD',
            onChanged: controller.setBirthDate,
            onTap: () => unawaited(_pickBirthDate(context, controller)),
            invalid: dateError,
          ),
          if (dateError) const SetupFieldError('Enter a valid date.'),
          _SexField(value: controller.sex.value, onChanged: controller.setSex),
          Row(
            spacing: TdSize.sp9,
            children: [
              Expanded(
                child: SetupField(
                  label: 'Height cm',
                  value: controller.height.value,
                  hint: '170',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: controller.setHeight,
                  invalid: heightError,
                ),
              ),
              Expanded(
                child: SetupField(
                  label: 'Weight kg',
                  value: controller.weight.value,
                  hint: '65',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: controller.setWeight,
                  invalid: weightError,
                ),
              ),
            ],
          ),
          if (heightError) const SetupFieldError('Height must be 50–250 cm.'),
          if (weightError) const SetupFieldError('Weight must be 20–300 kg.'),
        ],
      ),
    );
  }
}

class _SexField extends StatelessWidget {
  const _SexField({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp6,
      children: [
        Text('Sex for load', style: setupFieldLabelStyle(colors)),
        Container(
          height: 56,
          padding: const EdgeInsets.all(TdSize.sp4),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rTile),
          ),
          child: Row(
            spacing: TdSize.sp4,
            children: [
              for (final option in UserProfile.sexOptions)
                Expanded(
                  child: _Segment(
                    label: option.label,
                    selected: value == option.value,
                    onTap: () => onChanged(option.value),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      selected: selected,
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.ink : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            height: 17 / TdSize.fsLabel,
            color: selected ? colors.card : colors.mut,
          ),
        ),
      ),
    );
  }
}

/// Opens the date picker for the birth date and writes the pick back as
/// `YYYY-MM-DD`.
Future<void> _pickBirthDate(
  BuildContext context,
  SetupController controller,
) async {
  final colors = context.td;
  final today = dayKeyToDate(todayDayKey());
  final current = controller.birthDate.value.trim();
  var initial = DateTime(1990);
  if (current.isNotEmpty && birthDateIssue(current) == null) {
    final date = dayKeyToDate(current);
    initial = DateTime(date.year, date.month, date.day);
  }
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(1900),
    lastDate: DateTime(today.year, today.month, today.day),
    builder: (context, child) {
      final theme = Theme.of(context);
      return Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            primary: colors.ac,
            onPrimary: colors.onac,
            surface: colors.card,
            onSurface: colors.ink,
          ),
          datePickerTheme: DatePickerThemeData(backgroundColor: colors.card),
        ),
        child: child!,
      );
    },
  );
  if (picked != null) controller.setBirthDate(dayKeyFor(picked));
}
