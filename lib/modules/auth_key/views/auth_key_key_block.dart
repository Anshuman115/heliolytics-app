// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';

/// The key block: the caption and eye/clear buttons, then either the empty
/// input box, the masked lines, or the editable lines with the rule and error.
class AuthKeyKeyBlock extends StatefulWidget {
  const AuthKeyKeyBlock({
    super.key,
    required this.controller,
    required this.state,
  });

  /// The key of the visible text field used to enter or edit the key.
  static const Key inputKey = ValueKey('auth-key-input');

  /// The key of the masked key lines that open in-place editing when tapped.
  static const Key maskedTapKey = ValueKey('auth-key-masked');

  /// The key of the clear button shown while editing a non-empty key.
  static const Key clearKey = ValueKey('auth-key-clear');

  final AuthKeyController controller;
  final AuthKeyPageState state;

  @override
  State<AuthKeyKeyBlock> createState() => _AuthKeyKeyBlockState();
}

class _AuthKeyKeyBlockState extends State<AuthKeyKeyBlock> {
  static const double _headHeight = 34;
  static const double _emptyHeight = 86;
  static const double _lineHeight = 32;

  final GlobalKey _fieldSlotKey = GlobalKey();
  final FocusNode _focus = FocusNode();
  late final TextEditingController _text;
  late final Worker _textWatch;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(
      text: _formatKeyLines(widget.controller.keyText),
    );
    _focus.addListener(_onFocusChange);
    _textWatch = everAll([
      widget.controller.draft,
      widget.controller.savedKey,
      widget.controller.hasDraft,
    ], (_) => _syncText());
  }

  @override
  void dispose() {
    _textWatch.dispose();
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focus.hasFocus) {
      if (!widget.controller.editing.value) {
        widget.controller.startEditing();
      }
      _syncText();
    } else if (widget.controller.editing.value) {
      widget.controller.stopEditing();
    }
  }

  void _syncText() {
    final desired = widget.controller.keyText;
    if (_compactKey(_text.text).toLowerCase() ==
        _compactKey(desired).toLowerCase()) {
      return;
    }
    final formatted = _formatKeyLines(desired);
    final offset = _focus.hasFocus
        ? _mapOffset(_text.text, _text.selection.extentOffset, formatted)
        : formatted.length;
    _text.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  void _beginEdit() {
    widget.controller.startEditing();
    final formatted = _formatKeyLines(widget.controller.keyText);
    _text.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
    _requestFocus();
  }

  void _clear() {
    widget.controller.clearDraft();
    _text.value = const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
    );
    _requestFocus();
  }

  void _toggleMasked() {
    if (!widget.controller.masked.value && widget.controller.issue == null) {
      _focus.unfocus();
    }
    widget.controller.toggleMasked();
  }

  void _requestFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_focus.hasFocus) {
        _focus.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = widget.controller;
      // Read unconditionally so Obx tracks mask and editing across states.
      final masked = controller.masked.value;
      final editing = controller.editing.value;
      final empty = widget.state == AuthKeyPageState.empty;
      final zepp = widget.state == AuthKeyPageState.filledFromZepp;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: empty || zepp ? TdSize.sp14 : _headHeight,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AuthKeyCopy.caption,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwMedium,
                      letterSpacing: TdSize.lsCaps,
                      color: context.td.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ),
                if (!empty && !zepp && editing) ...[
                  TdIconButton(
                    key: AuthKeyKeyBlock.clearKey,
                    icon: TdIcons.x,
                    kind: IconButtonKind.well,
                    size: _headHeight,
                    label: AuthKeyCopy.clearKey,
                    onPressed: _clear,
                  ),
                  const SizedBox(width: TdSize.sp6),
                ],
                if (!empty && !zepp)
                  TdIconButton(
                    icon: masked ? TdIcons.eye : TdIcons.eyeOff,
                    kind: IconButtonKind.well,
                    size: _headHeight,
                    label: masked ? AuthKeyCopy.showKey : AuthKeyCopy.hideKey,
                    onPressed: _toggleMasked,
                  ),
              ],
            ),
          ),
          if (empty)
            _emptyField(context)
          else if (zepp)
            _zeppCard(context, masked: masked)
          else
            _keyLines(context, editing: editing),
        ],
      );
    });
  }

  /// The card a key from Zepp sits in: the `from Zepp` chip, the eye and the
  /// key in lines of eight. Tapping the lines opens editing.
  Widget _zeppCard(BuildContext context, {required bool masked}) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            children: [
              const TdPill(
                label: ZeppSignInCopy.fromZeppChip,
                icon: TdIcons.check,
              ),
              const Spacer(),
              TdTap(
                label: masked ? AuthKeyCopy.showKey : AuthKeyCopy.hideKey,
                onTap: _toggleMasked,
                child: Icon(
                  masked ? TdIcons.eye : TdIcons.eyeOff,
                  size: 18,
                  color: colors.mut,
                ),
              ),
            ],
          ),
          TdTap(
            key: AuthKeyKeyBlock.maskedTapKey,
            onTap: _beginEdit,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp6,
              children: [
                for (final line in widget.controller.keyLines)
                  Text(
                    line,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: masked ? colors.mut : colors.ink,
                      height: 20 / TdSize.fsTitleSm,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// OpenPencil's bordered box with a visible centered input field.
  Widget _emptyField(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBodyLg,
      fontWeight: TdWeight.fwRegular,
      color: colors.ink,
      height: 19 / TdSize.fsBodyLg,
    );
    return SizedBox(
      height: _emptyHeight,
      child: TdTap(
        onTap: () => _focus.requestFocus(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: colors.dl),
            borderRadius: BorderRadius.circular(TdSize.rButton),
          ),
          child: Center(
            child: _textField(
              context,
              textAlign: TextAlign.center,
              autofocus: widget.controller.editing.value,
              style: style,
              decoration: InputDecoration(
                border: InputBorder.none,
                isCollapsed: true,
                hintText: AuthKeyCopy.hint,
                hintStyle: style.copyWith(color: colors.mut),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The key in lines of eight, the rule under them and the error line.
  Widget _keyLines(BuildContext context, {required bool editing}) {
    final colors = context.td;
    final controller = widget.controller;
    final issue = controller.issue;
    final message = AuthKeyCopy.message(issue, controller.keyChars);
    final Widget body;
    if (editing) {
      body = _textField(
        context,
        textAlign: TextAlign.start,
        autofocus: true,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsH2,
          fontWeight: TdWeight.fwBold,
          letterSpacing: 1.6,
          height: (_lineHeight + TdSize.sp2) / TdSize.fsH2,
          color: colors.ink,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isCollapsed: true,
        ),
      );
    } else {
      final plain = controller.showsPlainKey;
      body = TdTap(
        key: plain ? null : AuthKeyKeyBlock.maskedTapKey,
        onTap: _beginEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
            for (final line in controller.keyLines)
              // A group of eight stays on one line at any text size.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  line,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH2,
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: 1.6,
                    height: _lineHeight / TdSize.fsH2,
                    color: plain ? colors.ink : colors.mut,
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        body,
        SizedBox(
          height: 1,
          child: ColoredBox(color: issue == null ? colors.line : colors.acx),
        ),
        if (message != null)
          Row(
            spacing: TdSize.sp5,
            children: [
              Icon(TdIcons.circleAlert, size: 13, color: colors.acx),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.acx,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _textField(
    BuildContext context, {
    required TextAlign textAlign,
    required bool autofocus,
    required TextStyle style,
    required InputDecoration decoration,
  }) => KeyedSubtree(
    key: _fieldSlotKey,
    child: TextField(
      key: AuthKeyKeyBlock.inputKey,
      controller: _text,
      focusNode: _focus,
      autofocus: autofocus,
      textAlign: textAlign,
      maxLines: null,
      keyboardType: TextInputType.text,
      autocorrect: false,
      enableSuggestions: false,
      cursorColor: context.td.ink,
      style: style,
      decoration: decoration,
      inputFormatters: const [_KeyLinesFormatter()],
      onChanged: widget.controller.setDraft,
    ),
  );
}

/// Regroups typed key characters into lines of eight and preserves the cursor
/// after the same count of key characters.
class _KeyLinesFormatter extends TextInputFormatter {
  const _KeyLinesFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _formatKeyLines(newValue.text);
    final selection = newValue.selection;
    return TextEditingValue(
      text: text,
      selection: selection.isValid
          ? TextSelection(
              baseOffset: _mapOffset(newValue.text, selection.baseOffset, text),
              extentOffset: _mapOffset(
                newValue.text,
                selection.extentOffset,
                text,
              ),
            )
          : selection,
    );
  }
}

bool _isSeparator(int unit) => unit <= 0x20;

String _compactKey(String value) {
  final buffer = StringBuffer();
  for (final unit in value.codeUnits) {
    if (!_isSeparator(unit)) buffer.writeCharCode(unit);
  }
  return buffer.toString();
}

int _mapOffset(String from, int offset, String to) {
  if (offset < 0) return offset;
  final end = offset < from.length ? offset : from.length;
  var count = 0;
  for (var i = 0; i < end; i++) {
    if (!_isSeparator(from.codeUnitAt(i))) count++;
  }
  if (count == 0) return 0;
  for (var i = 0; i < to.length; i++) {
    if (!_isSeparator(to.codeUnitAt(i)) && --count == 0) return i + 1;
  }
  return to.length;
}

String _formatKeyLines(String value) {
  final compact = _compactKey(value).toLowerCase();
  final buffer = StringBuffer();
  for (var i = 0; i < compact.length; i++) {
    if (i > 0 && i % AuthKeyController.groupSize == 0) {
      buffer.write('\n');
    }
    buffer.write(compact[i]);
  }
  return buffer.toString();
}
