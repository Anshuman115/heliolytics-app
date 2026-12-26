// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// One labelled text field of a setup card.
class SetupField extends StatefulWidget {
  const SetupField({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.keyboardType,
    this.onTap,
    this.invalid = false,
    this.obscured,
    this.onToggleObscured,
    this.autofillHints,
    this.onSubmitted,
  });

  final String label;
  final String value;
  final String hint;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;

  /// When set, the field is read-only and a tap anywhere on it calls this.
  final VoidCallback? onTap;
  final bool invalid;

  /// Set for a password: whether its text is hidden. The field then draws the
  /// eye button that calls [onToggleObscured].
  final bool? obscured;
  final VoidCallback? onToggleObscured;
  final Iterable<String>? autofillHints;
  final VoidCallback? onSubmitted;

  @override
  State<SetupField> createState() => SetupFieldState();
}

class SetupFieldState extends State<SetupField> {
  late final TextEditingController _text;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.value);
    _focus = FocusNode();
  }

  @override
  void didUpdateWidget(covariant SetupField oldWidget) {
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
    // The input grows with the phone's text size; the collapsed field cannot
    // size itself around its line height.
    final inputHeight = MediaQuery.textScalerOf(
      context,
    ).scale(TdSize.fsTitleSm) * (20 / TdSize.fsTitleSm);
    final field = Container(
      constraints: const BoxConstraints(minHeight: 57),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              TdSize.sp12,
              TdSize.sp10,
              widget.obscured == null ? TdSize.sp12 : 52,
              TdSize.sp10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp3,
              children: [
                Text(
                  widget.label,
                  style: setupFieldLabelStyle(colors, invalid: widget.invalid),
                ),
                SizedBox(
                  height: inputHeight,
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    readOnly: widget.onTap != null,
                    keyboardType: widget.keyboardType,
                    onChanged: widget.onChanged,
                    obscureText: widget.obscured ?? false,
                    autocorrect: widget.autofillHints == null,
                    enableSuggestions: widget.autofillHints == null,
                    autofillHints: widget.autofillHints,
                    onSubmitted: (_) => widget.onSubmitted?.call(),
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
          if (widget.obscured case final obscured?)
            Positioned(
              right: TdSize.sp10,
              top: 0,
              bottom: 0,
              child: Center(
                child: TdIconButton(
                  icon: obscured ? TdIcons.eye : TdIcons.eyeOff,
                  kind: IconButtonKind.well,
                  label: '${obscured ? 'Show' : 'Hide'} ${widget.label}',
                  onPressed: widget.onToggleObscured,
                ),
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
      return TdTap(
        onTap: onTap,
        child: IgnorePointer(child: field),
      );
    }
    return MergeSemantics(
      child: TdTap(
        onTap: _focus.requestFocus,
        child: field,
      ),
    );
  }
}

/// The line under a [SetupField] that says what is wrong with it.
class SetupFieldError extends StatelessWidget {
  const SetupFieldError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(TdIcons.alertCircle, size: 14, color: colors.acx),
        Expanded(
          child: Text(
            message,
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
    );
  }
}

TextStyle setupFieldLabelStyle(TdColors colors, {bool invalid = false}) {
  return TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: TdWeight.fwMedium,
    letterSpacing: 1,
    height: 14 / TdSize.fsCaption,
    color: invalid ? colors.acx : colors.mut,
  );
}
