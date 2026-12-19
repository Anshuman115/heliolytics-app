// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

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
          footer: error ? const _ErrorFooter() : null,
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
  const _ErrorFooter();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: double.infinity,
      child: Text(
        'Fix the errors to continue.',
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
          _SetupField(
            label: 'Name',
            value: controller.name.value,
            hint: 'Jane Doe',
            onChanged: controller.setName,
            invalid: nameError,
          ),
          if (nameError)
            _FieldError(
              controller.nameProblem == ProfileFieldIssue.nameControlCharacters
                  ? 'Remove control characters.'
                  : 'Keep under 100 characters.',
            ),
          _SetupField(
            label: 'Birth date',
            value: controller.birthDate.value,
            hint: 'YYYY-MM-DD',
            onChanged: controller.setBirthDate,
            onTap: () => unawaited(_pickBirthDate(context, controller)),
            invalid: dateError,
          ),
          if (dateError) const _FieldError('Enter a valid date.'),
          _SexField(value: controller.sex.value, onChanged: controller.setSex),
          Row(
            spacing: TdSize.sp9,
            children: [
              Expanded(
                child: _SetupField(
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
                child: _SetupField(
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
          if (heightError) const _FieldError('Height must be 50–250 cm.'),
          if (weightError) const _FieldError('Weight must be 20–300 kg.'),
        ],
      ),
    );
  }
}

class _SetupField extends StatefulWidget {
  const _SetupField({
    required this.label,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.keyboardType,
    this.onTap,
    this.invalid = false,
  });

  final String label;
  final String value;
  final String hint;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;

  /// When set, the field is read-only and a tap anywhere on it calls this.
  final VoidCallback? onTap;
  final bool invalid;

  @override
  State<_SetupField> createState() => _SetupFieldState();
}

class _SetupFieldState extends State<_SetupField> {
  late final TextEditingController _text;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.value);
    _focus = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _SetupField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _text.text) {
      _text.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final filled = widget.value.isNotEmpty;
    final field = Container(
      height: 57,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TdSize.sp12,
              vertical: TdSize.sp10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp3,
              children: [
                Text(
                  widget.label,
                  style: _fieldLabelStyle(colors, invalid: widget.invalid),
                ),
                SizedBox(
                  height: 20,
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    readOnly: widget.onTap != null,
                    keyboardType: widget.keyboardType,
                    onChanged: widget.onChanged,
                    maxLines: 1,
                    cursorColor: colors.ink,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: filled ? TdWeight.fwBold : TdWeight.fwMedium,
                      height: 20 / TdSize.fsTitleSm,
                      color: filled ? colors.ink : colors.dim,
                    ),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: widget.hint,
                      hintStyle: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsTitleSm,
                        fontWeight: TdWeight.fwMedium,
                        height: 20 / TdSize.fsTitleSm,
                        color: colors.dim,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (widget.invalid)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                    border: Border.all(color: colors.ac),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    final onTap = widget.onTap;
    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: IgnorePointer(child: field),
      );
    }
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focus.requestFocus,
        child: field,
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
        Text('Sex for load', style: _fieldLabelStyle(colors)),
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(TdIcons.alertCircle, size: 14, color: colors.acx),
        Text(
          message,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwMedium,
            height: 15 / TdSize.fsSm,
            color: colors.acx,
          ),
        ),
      ],
    );
  }
}

TextStyle _fieldLabelStyle(TdColors colors, {bool invalid = false}) {
  return TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: TdWeight.fwMedium,
    letterSpacing: 1,
    height: 14 / TdSize.fsCaption,
    color: invalid ? colors.acx : colors.mut,
  );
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
