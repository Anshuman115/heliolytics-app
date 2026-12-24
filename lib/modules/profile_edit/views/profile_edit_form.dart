// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/modules/profile_edit/controllers/profile_edit_controller.dart';
import 'package:heliolytics/modules/profile_edit/views/profile_edit_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The five profile fields: name, birth date, sex and the height/weight pair.
class ProfileEditForm extends StatelessWidget {
  const ProfileEditForm({super.key, required this.controller});

  final ProfileEditController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _ProfileField(
          label: ProfileEditCopy.nameLabel,
          value: controller.name.value,
          hint: ProfileEditCopy.nameHint,
          issue: controller.nameProblem,
          maxLines: 2,
          keyboardType: TextInputType.name,
          fontSize: TdSize.fsNum28,
          lineHeight: _line28,
          onChanged: controller.setName,
        ),
        _ProfileField(
          label: ProfileEditCopy.birthDateLabel,
          value: controller.birthDate.value,
          hint: ProfileEditCopy.birthDateHint,
          issue: controller.birthDateProblem,
          keyboardType: TextInputType.datetime,
          lineHeight: _line30,
          onChanged: controller.setBirthDate,
        ),
        _SexField(controller: controller),
        Row(
          spacing: TdSize.sp16,
          children: [
            Expanded(
              child: _ProfileField(
                label: ProfileEditCopy.heightLabel,
                unit: ProfileEditCopy.centimetres,
                value: controller.height.value,
                hint: ProfileEditCopy.emptyValue,
                issue: controller.heightProblem,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                lineHeight: _line30,
                onChanged: controller.setHeight,
              ),
            ),
            Expanded(
              child: _ProfileField(
                label: ProfileEditCopy.weightLabel,
                unit: ProfileEditCopy.kilograms,
                value: controller.weight.value,
                hint: ProfileEditCopy.emptyValue,
                issue: controller.weightProblem,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                lineHeight: _line30,
                onChanged: controller.setWeight,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The entry to the profile's extra answers.
class ProfileExtrasRow extends StatelessWidget {
  const ProfileExtrasRow({super.key});

  static const double _height = 34;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: () => Get.toNamed<void>(Routes.profileExtras),
      child: Container(
        height: _height,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.userRound, size: 16, color: colors.acx),
            Text(
              ProfileEditCopy.extras,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                height: 18 / TdSize.fsBody,
                color: colors.ink,
              ),
            ),
            const Spacer(),
            Icon(TdIcons.chevronRight, size: 14, color: colors.mut),
          ],
        ),
      ),
    );
  }
}

const double _line28 = 30;
const double _line30 = 32;

class _ProfileField extends StatefulWidget {
  const _ProfileField({
    required this.label,
    required this.value,
    required this.hint,
    required this.onChanged,
    required this.lineHeight,
    this.unit,
    this.issue,
    this.keyboardType,
    this.maxLines = 1,
    this.fontSize = TdSize.fsNum30,
  });

  final String label;
  final String? unit;
  final String value;
  final String hint;
  final ProfileFieldIssue? issue;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final int maxLines;
  final double fontSize;
  final double lineHeight;

  @override
  State<_ProfileField> createState() => _ProfileFieldState();
}

class _ProfileFieldState extends State<_ProfileField> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _ProfileField oldWidget) {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final error = ProfileEditCopy.errorFor(widget.issue);
    final tint = error == null ? colors.mut : colors.acx;
    final valueColor = error == null ? colors.ink : colors.acx;
    final valueStyle = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: widget.fontSize,
      fontWeight: TdWeight.fwBold,
      letterSpacing: -0.6,
      height: widget.lineHeight / widget.fontSize,
      color: valueColor,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            Text(
              widget.label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                letterSpacing: 1.4,
                height: 14 / TdSize.fsCaption,
                color: tint,
              ),
            ),
            const Spacer(),
            if (widget.unit != null)
              Text(
                widget.unit!,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  height: 15 / TdSize.fsSm,
                  color: colors.mut,
                ),
              ),
          ],
        ),
        TextField(
          controller: _text,
          onChanged: widget.onChanged,
          keyboardType: widget.keyboardType,
          textInputAction: TextInputAction.done,
          minLines: 1,
          maxLines: widget.maxLines,
          cursorColor: colors.ink,
          style: valueStyle,
          decoration: InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            hintText: widget.hint,
            hintStyle: valueStyle.copyWith(color: colors.dim),
          ),
        ),
        Container(height: 1, color: error == null ? colors.line : colors.acx),
        if (error != null)
          Row(
            spacing: TdSize.sp5,
            children: [
              Icon(TdIcons.circleAlert, size: 13, color: colors.acx),
              Expanded(
                child: Text(
                  error,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwMedium,
                    height: 15 / TdSize.fsSm,
                    color: colors.acx,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _SexField extends StatelessWidget {
  const _SexField({required this.controller});

  final ProfileEditController controller;

  static const double _height = 42;
  static const double _segmentHeight = 34;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        Text(
          ProfileEditCopy.sexLabel,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            letterSpacing: TdSize.lsCaps,
            height: 14 / TdSize.fsCaption,
            color: colors.mut,
          ),
        ),
        Container(
          height: _height,
          padding: const EdgeInsets.all(TdSize.sp4),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rXl),
          ),
          child: Row(
            spacing: TdSize.sp4,
            children: [
              for (final option in UserProfile.sexOptions)
                Expanded(
                  child: _Segment(
                    label: option.label,
                    selected: controller.sex.value == option.value,
                    onTap: () => controller.setSex(option.value),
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
        height: _SexField._segmentHeight,
        alignment: Alignment.center,
        decoration: selected
            ? BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(TdSize.rLg),
              )
            : null,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsBody,
            fontWeight: TdWeight.fwBold,
            color: selected ? colors.card : colors.mut,
          ),
        ),
      ),
    );
  }
}
