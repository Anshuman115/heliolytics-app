// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Auth key: paste the 32-character strap key kept on this phone.
class AuthKeyView extends GetView<SetupController> {
  const AuthKeyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = this.controller;
      final state = controller.authKeyState;
      final hasText = controller.authKeyLength > 0;
      final invalid =
          state == AuthKeyState.wrongLength || state == AuthKeyState.notHex;
      final saving = state == AuthKeyState.saving;
      final saveFailed = state == AuthKeyState.saveFailed;
      final message = switch (state) {
        AuthKeyState.wrongLength =>
          'Needs 32 · you have ${controller.authKeyLength}.',
        AuthKeyState.notHex => 'Only hex 0-9 and a-f.',
        _ => null,
      };
      final enabled = hasText && !invalid && !saving;
      final footer = !hasText
          ? 'Paste your 32-character key.'
          : invalid
          ? 'Fix the key to save.'
          : null;
      final filled = controller.authKeyLength > 32
          ? 32
          : controller.authKeyLength;
      return SetupWizardLayout(
        stepLabel: 'STEP 1 OF 5',
        activeSegment: 1,
        onBack: () => setupBack(Routes.auth),
        titleLines: const ['Enter your', 'strap key'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            const _FoundNote(),
            _KeyCard(
              keyText: controller.authKeyText.value,
              filled: filled,
              errorMessage: invalid ? message : null,
              saving: saving,
              onChanged: controller.setAuthKey,
            ),
            if (saveFailed) const _SaveFailedBanner(),
            const _ZeppEntry(),
            const Spacer(),
            const _StoredNote(),
          ],
        ),
        action: SetupCta(
          action: TdButton.setup(
            label: saving
                ? 'Saving…'
                : saveFailed
                ? 'Try again'
                : 'Save key',
            icon: saving
                ? TdIcons.loader
                : saveFailed
                ? TdIcons.refreshCw
                : TdIcons.check,
            disabled: !enabled,
            onPressed: enabled
                ? () => unawaited(controller.saveAuthKey())
                : null,
          ),
          footer: footer == null ? null : _KeyFooter(footer),
        ),
      );
    });
  }
}

class _FoundNote extends StatelessWidget {
  const _FoundNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      'Found in the Zepp app.',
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

class _StoredNote extends StatelessWidget {
  const _StoredNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      'stored on this device',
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

class _KeyFooter extends StatelessWidget {
  const _KeyFooter(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: double.infinity,
      child: Text(
        message,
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

class _KeyCard extends StatefulWidget {
  const _KeyCard({
    required this.keyText,
    required this.filled,
    required this.errorMessage,
    required this.saving,
    required this.onChanged,
  });

  final String keyText;
  final int filled;
  final String? errorMessage;
  final bool saving;
  final ValueChanged<String> onChanged;

  @override
  State<_KeyCard> createState() => _KeyCardState();
}

class _KeyCardState extends State<_KeyCard> {
  late final TextEditingController _text = TextEditingController(
    text: _formatKey(widget.keyText),
  );
  final FocusNode _focus = FocusNode();
  bool _obscure = false;

  @override
  void didUpdateWidget(covariant _KeyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_compactKey(widget.keyText) != _compactKey(_text.text)) {
      final formatted = _formatKey(widget.keyText, grouped: !_obscure);
      final offset = _focus.hasFocus
          ? _mapOffset(_text.text, _text.selection.extentOffset, formatted)
          : formatted.length;
      _text.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: offset),
      );
    }
  }

  /// Hidden, the key is one run of bullets: grouping adds seven more, which
  /// would not fit one line on a narrow phone. The grouping returns on show.
  void _toggleObscure() {
    final obscure = !_obscure;
    final value = _text.value;
    final text = _formatKey(value.text, grouped: !obscure);
    _text.value = TextEditingValue(
      text: text,
      selection: value.selection.isValid
          ? TextSelection(
              baseOffset: _mapOffset(
                value.text,
                value.selection.baseOffset,
                text,
              ),
              extentOffset: _mapOffset(
                value.text,
                value.selection.extentOffset,
                text,
              ),
            )
          : const TextSelection.collapsed(offset: -1),
    );
    setState(() => _obscure = obscure);
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = _compactKey(_text.text);
    final empty = compact.isEmpty;
    final eyeIcon = empty || _obscure ? TdIcons.eye : TdIcons.eyeOff;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TdSize.sp16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'AUTH KEY',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                  color: colors.mut,
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleObscure,
                child: Icon(eyeIcon, size: 18, color: colors.dim),
              ),
            ],
          ),
          TextField(
            controller: _text,
            focusNode: _focus,
            minLines: 1,
            maxLines: _obscure ? 1 : null,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: [_KeyFormatter(grouped: !_obscure)],
            onChanged: widget.onChanged,
            cursorColor: colors.ink,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwBold,
              letterSpacing: TdSize.lsCaps,
              height: empty ? 19 / TdSize.fsBodyLg : 1.5,
              color: colors.ink,
            ),
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: '32 hex characters',
              hintStyle: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                letterSpacing: 2,
                height: 19 / TdSize.fsBodyLg,
                color: colors.dim,
              ),
            ),
          ),
          Column(
            spacing: TdSize.sp5,
            children: [
              for (var row = 0; row < 2; row++)
                Row(
                  spacing: TdSize.sp4,
                  children: [
                    for (var column = 0; column < 16; column++)
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: row * 16 + column < widget.filled
                              ? colors.ac
                              : colors.dl,
                          borderRadius: BorderRadius.circular(TdSize.rXs),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (widget.errorMessage != null) _KeyError(widget.errorMessage!),
          if (widget.saving) const _KeySavingRow(),
        ],
      ),
    );
  }
}

class _KeyError extends StatelessWidget {
  const _KeyError(this.message);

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

class _KeySavingRow extends StatelessWidget {
  const _KeySavingRow();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Icon(TdIcons.loader, size: 16, color: colors.acx),
        Text(
          'Saving on this device…',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwRegular,
            height: 17 / TdSize.fsLabel,
            color: colors.mut,
          ),
        ),
      ],
    );
  }
}

class _SaveFailedBanner extends StatelessWidget {
  const _SaveFailedBanner();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.r22),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.onac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(TdIcons.lock, size: 22, color: colors.ac),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  'Key not saved',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwBold,
                    height: 20 / TdSize.fsTitleSm,
                    color: colors.onac,
                  ),
                ),
                Text(
                  'Storage refused it. Try again.',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    height: 15 / TdSize.fsSm,
                    color: colors.onac.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ZeppEntry extends StatelessWidget {
  const _ZeppEntry();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      height: 34,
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
          Icon(TdIcons.keyRound, size: 16, color: colors.acx),
          Text(
            'Sign in with Zepp',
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
    );
  }
}

/// Regroups the key as it is edited and keeps the caret after the same
/// number of key characters it followed before.
class _KeyFormatter extends TextInputFormatter {
  const _KeyFormatter({required this.grouped});

  final bool grouped;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _formatKey(newValue.text, grouped: grouped);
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

/// True for the spaces and line breaks the key is grouped with.
bool _isSeparator(int unit) => unit <= 0x20;

String _compactKey(String value) {
  final buffer = StringBuffer();
  for (final unit in value.codeUnits) {
    if (!_isSeparator(unit)) buffer.writeCharCode(unit);
  }
  return buffer.toString();
}

/// The offset in [to] that follows as many key characters as the offset
/// [offset] in [from] follows. A negative [offset] stays unset.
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

/// The key in groups of four, with a line break after every sixteen, or as
/// one unbroken run when [grouped] is false.
String _formatKey(String value, {bool grouped = true}) {
  final compact = _compactKey(value);
  if (!grouped) return compact;
  final buffer = StringBuffer();
  for (var i = 0; i < compact.length; i++) {
    if (i > 0 && i % 4 == 0) {
      buffer.write(i % 16 == 0 ? '\n' : ' ');
    }
    buffer.write(compact[i]);
  }
  return buffer.toString();
}
