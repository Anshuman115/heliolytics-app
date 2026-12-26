// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';

/// A card of this page.
class AiCard extends StatelessWidget {
  const AiCard({super.key, required this.children, this.spacing = TdSize.sp10});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => TdCard(
    padding: const EdgeInsets.all(TdSize.sp14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: children,
    ),
  );
}

/// The three texts of this page. None has a fixed box, so large text grows
/// the card.
class AiText extends StatelessWidget {
  const AiText.hero(this.text, {super.key})
    : _size = TdSize.fsH2,
      _weight = TdWeight.fwBold,
      _quiet = false;

  const AiText.title(this.text, {super.key})
    : _size = TdSize.fsBodyLg,
      _weight = TdWeight.fwBold,
      _quiet = false;

  const AiText.body(this.text, {super.key})
    : _size = TdSize.fsLabel,
      _weight = TdWeight.fwRegular,
      _quiet = true;

  final String text;
  final double _size;
  final FontWeight _weight;
  final bool _quiet;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: _size,
      fontWeight: _weight,
      letterSpacing: _size == TdSize.fsH2 ? -0.8 : null,
      height: _size == TdSize.fsH2 ? 1.1 : 1.3,
      color: _quiet ? context.td.mut : context.td.ink,
    ),
  );
}

/// The small caps line over a group.
class AiLabel extends StatelessWidget {
  const AiLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: setupFieldLabelStyle(context.td));
}

/// An icon before a sentence, aligned with its first line.
class AiNote extends StatelessWidget {
  const AiNote({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: TdSize.sp1),
          child: Icon(icon, size: 16, color: colors.acx),
        ),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwMedium,
              height: 1.3,
              color: colors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// A switch with its title and a line that may wrap.
class AiSwitchRow extends StatelessWidget {
  const AiSwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: TdSize.sp12,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [AiText.title(title), AiText.body(subtitle)],
        ),
      ),
      Opacity(
        opacity: onChanged == null ? 0.45 : 1,
        child: TdToggle(label: title, value: value, onChanged: onChanged),
      ),
    ],
  );
}

/// A labelled text field that grows with the text size.
///
/// A field with [onToggleObscured] holds a secret: the keyboard learns
/// nothing from it.
class AiField extends StatefulWidget {
  const AiField({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.keyboardType,
    this.invalid = false,
    this.obscured = false,
    this.onToggleObscured,
    this.toggleLabel,
  });

  final String label;
  final String value;
  final String hint;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final bool invalid;
  final bool obscured;
  final VoidCallback? onToggleObscured;

  /// The word on the button that shows or hides the text.
  final String? toggleLabel;

  @override
  State<AiField> createState() => _AiFieldState();
}

class _AiFieldState extends State<AiField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(covariant AiField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _text.text) return;
    _text.value = TextEditingValue(
      text: widget.value,
      selection: TextSelection.collapsed(offset: widget.value.length),
    );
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
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBodyLg,
      fontWeight: TdWeight.fwBold,
      height: 1.3,
      color: colors.ink,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _focus.requestFocus,
      child: Container(
        constraints: const BoxConstraints(minHeight: 57),
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp12,
          vertical: TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
          border: Border.all(color: widget.invalid ? colors.ac : colors.well),
        ),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp3,
                children: [
                  ExcludeSemantics(
                    child: Text(
                      widget.label,
                      style: setupFieldLabelStyle(
                        colors,
                        invalid: widget.invalid,
                      ),
                    ),
                  ),
                  Semantics(
                    label: widget.label,
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      keyboardType: widget.keyboardType,
                      onChanged: widget.onChanged,
                      obscureText: widget.obscured,
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning:
                          widget.onToggleObscured == null,
                      maxLines: 1,
                      cursorColor: colors.ink,
                      style: style,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        hintText: widget.hint,
                        hintStyle: style.copyWith(
                          fontWeight: TdWeight.fwMedium,
                          color: colors.mut,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onToggleObscured case final toggle?)
              TdTap(
                onTap: toggle,
                child: Text(
                  widget.toggleLabel!,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: colors.acx,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A dialog in the look of the discard dialog, with its buttons stacked so
/// long labels and large text fit.
class AiDialog extends StatelessWidget {
  const AiDialog({
    super.key,
    this.leading,
    required this.title,
    required this.body,
    required this.actions,
  });

  final Widget? leading;
  final String title;
  final String body;
  final List<Widget> actions;

  static Future<T?> open<T>(BuildContext context, AiDialog dialog) =>
      showDialog<T>(
        context: context,
        barrierColor: context.td.ink.withValues(alpha: 0.45),
        builder: (_) => dialog,
      );

  @override
  Widget build(BuildContext context) => Center(
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        width: 300,
        margin: const EdgeInsets.symmetric(vertical: TdSize.sp20),
        decoration: BoxDecoration(
          color: context.td.card,
          borderRadius: BorderRadius.circular(TdSize.r24),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(TdSize.sp20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              if (leading case final leading?)
                Align(alignment: Alignment.centerLeft, child: leading),
              AiText.title(title),
              AiText.body(body),
              ...actions,
            ],
          ),
        ),
      ),
    ),
  );
}
