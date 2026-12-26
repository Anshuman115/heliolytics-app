// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/modules/goals/controllers/goals_controller.dart';
import 'package:heliolytics/modules/goals/views/goals_copy.dart';

/// The Goals bottom sheet: one row per goal, the open row's editor and the
/// Cancel and Save actions.
class GoalsSheet extends StatelessWidget {
  const GoalsSheet({
    super.key,
    required this.controller,
    required this.onCancel,
  });

  final GoalsController controller;

  /// Null while a save runs, so Cancel cannot pretend to stop it.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final failed = state == GoalsPageState.failed;
    final shown = state != GoalsPageState.loading && !failed;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp10,
        TdSize.sp20,
        TdSize.sp22,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp12,
          children: [
            const SizedBox(
              height: TdSize.sp8,
              child: Center(child: TdGrabHandle()),
            ),
            if (state == GoalsPageState.offline)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: GoalsCopy.offlineTitle,
                subtitle: GoalsCopy.offlineSub,
                actionLabel: GoalsCopy.retry,
                onAction: controller.load,
                size: TdBannerSize.offline,
              ),
            _head(context, state),
            if (failed)
              TdLoadFailed(
                caption: GoalsCopy.caption,
                title: GoalsCopy.notLoaded,
                message: GoalsCopy.loadFailed,
                tryAgainLabel: GoalsCopy.tryAgain,
                onTryAgain: controller.load,
                spacing: TdSize.sp12,
              )
            else ...[
              if (shown) _list(context),
              if (state == GoalsPageState.saveFailed)
                _Problem(controller: controller),
              _buttons(context, state),
            ],
          ],
        ),
      ),
    );
  }

  Widget _head(BuildContext context, GoalsPageState state) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp3,
      children: [
        Text(
          GoalsCopy.title,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsH3,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 28 / TdSize.fsH3,
          ),
        ),
        if (state == GoalsPageState.noneSet)
          Text(
            GoalsCopy.suggestedFromMonth,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
      ],
    );
  }

  Widget _list(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final kind in GoalKind.values)
        if (controller.editing.value == kind)
          _GoalEditor(controller: controller, kind: kind)
        else
          _GoalRow(
            controller: controller,
            kind: kind,
            first: kind == GoalKind.values.first,
          ),
    ],
  );

  Widget _buttons(BuildContext context, GoalsPageState state) {
    final unset = controller.editable ? controller.unset : const <GoalKind>[];
    final row = Row(
      spacing: TdSize.sp10,
      children: [
        Expanded(
          child: TdButton(
            label: GoalsCopy.cancel,
            kind: ButtonKind.secondary,
            onPressed: onCancel,
          ),
        ),
        Expanded(child: _primary(state)),
      ],
    );
    if (unset.isEmpty) return row;
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Text(
          GoalsCopy.setToSave([
            for (final kind in unset) GoalsCopy.label(kind),
          ]),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
          ),
        ),
        row,
      ],
    );
  }

  Widget _primary(GoalsPageState state) {
    if (state == GoalsPageState.noneSet) {
      return TdButton(
        label: GoalsCopy.useThese,
        icon: TdIcons.check,
        disabled: !controller.canSave,
        onPressed: controller.useThese,
      );
    }
    if (state == GoalsPageState.saving) {
      return const Opacity(
        opacity: 0.7,
        child: TdButton(
          label: GoalsCopy.saving,
          icon: TdIcons.loader,
          kind: ButtonKind.secondary,
        ),
      );
    }
    final offline = state == GoalsPageState.offline;
    return TdButton(
      label: GoalsCopy.save,
      icon: TdIcons.check,
      disabled: !controller.canSave && !offline,
      dimmed: offline,
      onPressed: controller.save,
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.controller,
    required this.kind,
    required this.first,
  });

  final GoalsController controller;
  final GoalKind kind;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final suggested = controller.suggestion(kind);
    final value = controller.value(kind);
    final showsSuggestion = value == null && suggested != null;
    final offersSuggestion =
        value != null && suggested != null && controller.canUseSuggestion(kind);
    final shown = value ?? suggested;
    return Container(
      constraints: const BoxConstraints(minHeight: 53),
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp9),
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: colors.line, width: 1)),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(_icon(kind), size: 20, color: colors.acx),
          Expanded(
            child: TdTap(
              onTap: () => controller.openEditor(kind),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    GoalsCopy.label(kind),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwSemibold,
                      color: colors.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 15),
                    child: Row(
                      spacing: TdSize.sp6,
                      children: [
                        Flexible(
                          child: Text(
                            showsSuggestion
                                ? GoalsCopy.suggested
                                : (offersSuggestion
                                      ? GoalsCopy.suggestedValue(
                                          kind,
                                          suggested,
                                        )
                                      : GoalsCopy.period(kind)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsSm,
                              fontWeight: TdWeight.fwRegular,
                              color: showsSuggestion ? colors.acx : colors.mut,
                              height: 15 / TdSize.fsSm,
                            ),
                          ),
                        ),
                        if (offersSuggestion)
                          _UseChip(onTap: () => controller.useSuggestion(kind)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Stepper(
            label: GoalsCopy.label(kind),
            value: shown == null
                ? GoalsCopy.noValue
                : GoalsCopy.value(kind, shown),
            muted: showsSuggestion,
            enabled: controller.editable,
            onStep: (direction) {
              controller.openEditor(kind);
              controller.step(kind, direction);
            },
          ),
        ],
      ),
    );
  }
}

/// The 30 px minus and plus of a row, with its 66 px value box.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.muted,
    required this.enabled,
    required this.onStep,
  });

  /// The goal the value is spoken with.
  final String label;
  final String value;
  final bool muted;

  /// False while the goals are the saved copy: the buttons draw at 40 %
  /// opacity and take no tap.
  final bool enabled;
  final void Function(int direction) onStep;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        TdStepper(
          icon: TdIcons.minus,
          onTap: enabled ? () => onStep(-1) : null,
          size: 30,
          iconSize: 14,
          fadeWhenDisabled: true,
        ),
        SizedBox(
          width: 66,
          child: Text(
            value,
            semanticsLabel: GoalsCopy.valueSpoken(label, value),
            textAlign: TextAlign.center,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitleSm,
              fontWeight: TdWeight.fwBold,
              color: muted ? colors.mut : colors.ink,
              height: 20 / TdSize.fsTitleSm,
            ),
          ),
        ),
        TdStepper(
          icon: TdIcons.plus,
          onTap: enabled ? () => onStep(1) : null,
          size: 30,
          iconSize: 14,
          fadeWhenDisabled: true,
        ),
      ],
    );
  }
}

/// The 19 px Use chip next to a suggestion a stored goal differs from.
class _UseChip extends StatelessWidget {
  const _UseChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp2,
          horizontal: TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: colors.ac,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          GoalsCopy.use,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: colors.onac,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ),
    );
  }
}

/// The open goal's card: its head, the large stepper with the range scale, or
/// the typed field with its range note when the value sits outside the range.
class _GoalEditor extends StatefulWidget {
  const _GoalEditor({required this.controller, required this.kind});

  final GoalsController controller;
  final GoalKind kind;

  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  final TextEditingController _field = TextEditingController();
  bool _typing = false;

  /// Swaps the large value for the typed field, on the current value.
  void _type(int? value) {
    if (value != null) _setField(value);
    setState(() => _typing = true);
  }

  @override
  void initState() {
    super.initState();
    _field.text = GoalsCopy.typedDigits(
      widget.controller.value(widget.kind) ?? 0,
    );
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _setField(int value) {
    final text = GoalsCopy.typedDigits(value);
    if (_field.text == text) return;
    _field.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final kind = widget.kind;
    final controller = widget.controller;
    final outOfRange = controller.outOfRange.value == kind;
    final limit = controller.limit(kind);
    final value = controller.value(kind);
    final field = outOfRange || _typing;
    return Container(
      padding: const EdgeInsets.all(TdSize.sp14),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rChip),
        border: outOfRange
            ? Border.all(color: colors.ac, width: TdSize.rHair)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Icon(_icon(kind), size: 18, color: colors.acx),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TdSize.sp8,
                  children: [
                    Text(
                      GoalsCopy.editorLabel(kind),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwSemibold,
                        color: colors.ink,
                        height: 19 / TdSize.fsBodyLg,
                      ),
                    ),
                    Text(
                      GoalsCopy.step(controller.stepOf(kind)),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (field)
            _TypedField(
              kind: kind,
              field: _field,
              autofocus: _typing,
              onChanged: (text) {
                final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
                if (digits.isEmpty) return;
                final value = int.parse(digits);
                controller.setValue(kind, value);
                _setField(value);
              },
              onTap: () {
                if (!_typing) setState(() => _typing = true);
              },
            )
          else ...[
            _BigStepper(
              label: GoalsCopy.editorLabel(kind),
              value: value == null ? '' : GoalsCopy.value(kind, value),
              onStep: (direction) => controller.step(kind, direction),
              onType: () => _type(value),
            ),
            if (limit != null && value != null)
              _RangeScale(kind: kind, value: value, limit: limit),
          ],
          if (outOfRange)
            Row(
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.circleAlert, size: 16, color: colors.acx),
                Expanded(
                  child: Text(
                    _note(controller, kind, limit, value),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      fontWeight: TdWeight.fwBold,
                      color: colors.acx,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _note(
    GoalsController controller,
    GoalKind kind,
    GoalLimit? limit,
    int? value,
  ) {
    final error = controller.saveError.value;
    if (error != null && (error.message ?? error.code) != null) {
      return (error.message ?? error.code)!;
    }
    if (limit == null) return '';
    return controller.outOfRangeOverMax
        ? GoalsCopy.maxNote(kind, limit)
        : GoalsCopy.minNote(kind, limit);
  }
}

/// The 56 px typed field of the open row: the digits and their unit word.
class _TypedField extends StatelessWidget {
  const _TypedField({
    required this.kind,
    required this.field,
    required this.onChanged,
    required this.onTap,
    required this.autofocus,
  });

  final bool autofocus;

  final GoalKind kind;
  final TextEditingController field;
  final ValueChanged<String> onChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp16),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: field,
                  autofocus: autofocus,
                  onChanged: onChanged,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  cursorColor: colors.acx,
                  cursorWidth: 2,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsNum30,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
            Text(
              GoalsCopy.typedUnit(kind),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BigStepper extends StatelessWidget {
  const _BigStepper({
    required this.label,
    required this.value,
    required this.onStep,
    required this.onType,
  });

  /// The goal the value is spoken with.
  final String label;
  final String value;
  final void Function(int direction) onStep;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 51,
      child: Row(
        children: [
          _BigStep(icon: TdIcons.minus, onTap: () => onStep(-1)),
          Expanded(
            child: TdTap(
              onTap: onType,
              child: Text(
                value,
                semanticsLabel: GoalsCopy.valueSpoken(label, value),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsDisplayXs,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 51 / TdSize.fsDisplayXs,
                ),
              ),
            ),
          ),
          _BigStep(icon: TdIcons.plus, onTap: () => onStep(1)),
        ],
      ),
    );
  }
}

class _BigStep extends StatelessWidget {
  const _BigStep({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      label: icon == TdIcons.minus ? GoalsCopy.less : GoalsCopy.more,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colors.card, shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: colors.ink),
      ),
    );
  }
}

/// The twelve range dots and the two bound labels under the large stepper.
class _RangeScale extends StatelessWidget {
  const _RangeScale({
    required this.kind,
    required this.value,
    required this.limit,
  });

  final GoalKind kind;
  final int value;
  final GoalLimit limit;

  static const int _dots = 12;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final span = limit.max - limit.min;
    final position = span <= 0
        ? 0
        : (((value - limit.min) / span) * (_dots - 1)).round().clamp(
            0,
            _dots - 1,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp5,
      children: [
        Row(
          spacing: TdSize.sp10,
          children: [
            for (var index = 0; index < _dots; index++)
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index < position
                      ? colors.dg
                      : (index == position ? colors.ac : null),
                  border: index > position
                      ? Border.all(color: colors.dl, width: 1.5)
                      : null,
                ),
              ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              GoalsCopy.value(kind, limit.min),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
            Text(
              GoalsCopy.value(kind, limit.max),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The 60 px failure strip with its Retry action.
class _Problem extends StatelessWidget {
  const _Problem({required this.controller});

  final GoalsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rChip),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
            child: Icon(TdIcons.cloudOff, size: 20, color: colors.onac),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  GoalsCopy.notSaved,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  GoalsCopy.notSavedReason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          TdTap(
            onTap: controller.retrySave,
            child: Container(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp8,
                horizontal: TdSize.sp11,
              ),
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Text(
                GoalsCopy.retry,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.bg,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData _icon(GoalKind kind) => switch (kind) {
  GoalKind.steps => TdIcons.footprints,
  GoalKind.sleepMin => TdIcons.moon,
  GoalKind.activeHours => TdIcons.sun,
  GoalKind.activeKcal => TdIcons.flame,
};
