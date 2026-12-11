// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';

/// The key block: the caption and the eye toggle, then the empty field, or the
/// key lines with the rule and the error under them.
class AuthKeyKeyBlock extends StatefulWidget {
  const AuthKeyKeyBlock({
    super.key,
    required this.controller,
    required this.state,
  });

  /// The key of the invisible field that takes the typed key.
  static const Key inputKey = ValueKey('auth-key-input');

  final AuthKeyController controller;
  final AuthKeyPageState state;

  @override
  State<AuthKeyKeyBlock> createState() => _AuthKeyKeyBlockState();
}

class _AuthKeyKeyBlockState extends State<AuthKeyKeyBlock> {
  static const double _headHeight = 34;
  static const double _emptyHeight = 86;
  static const double _lineHeight = 32;

  late final TextEditingController _text;
  late final Worker _draftWatch;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.controller.draft.value);
    _draftWatch = ever<String>(widget.controller.draft, (value) {
      if (value == _text.text) return;
      _text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  @override
  void dispose() {
    _draftWatch.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = widget.controller;
      // Read unconditionally so the Obx tracks the mask even in the empty frame.
      final masked = controller.masked.value;
      final empty = widget.state == AuthKeyPageState.empty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          SizedBox(
            height: empty ? TdSize.sp14 : _headHeight,
            child: Row(
              children: [
                Text(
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
                const Spacer(),
                if (!empty)
                  TdIconButton(
                    icon: masked ? TdIcons.eye : TdIcons.eyeOff,
                    kind: IconButtonKind.well,
                    size: _headHeight,
                    onPressed: controller.toggleMasked,
                  ),
              ],
            ),
          ),
          if (empty) _emptyField(context) else _keyLines(context),
        ],
      );
    });
  }

  /// Pen's bordered box with the placeholder, shown while no key is on screen.
  Widget _emptyField(BuildContext context) => _field(
    SizedBox(
      height: _emptyHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: context.td.dl),
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Center(
          child: Text(
            AuthKeyCopy.hint,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
        ),
      ),
    ),
  );

  /// The key in lines of eight, the rule under them and the error line.
  Widget _keyLines(BuildContext context) {
    final colors = context.td;
    final controller = widget.controller;
    final issue = controller.issue;
    final message = AuthKeyCopy.message(issue, controller.keyChars);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        _field(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp2,
            children: [
              for (final line in controller.keyLines)
                Text(
                  line,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH2,
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: 1.6,
                    height: _lineHeight / TdSize.fsH2,
                    color: controller.showsPlainKey ? colors.ink : colors.mut,
                  ),
                ),
            ],
          ),
        ),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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

  /// [child] with the invisible field on top, so a tap anywhere on the key
  /// area opens the keyboard.
  Widget _field(Widget child) => Stack(
    children: [
      child,
      Positioned.fill(
        child: Opacity(
          opacity: 0,
          child: TextField(
            key: AuthKeyKeyBlock.inputKey,
            controller: _text,
            onChanged: widget.controller.setDraft,
            keyboardType: TextInputType.text,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(color: Colors.transparent, fontSize: 1),
            cursorColor: Colors.transparent,
            decoration: const InputDecoration(
              border: InputBorder.none,
              isCollapsed: true,
            ),
            // Bad characters are kept so the screen can name them; Pen draws
            // that frame. The validator decides what a key is.
            inputFormatters: [
              LengthLimitingTextInputFormatter(AuthKeyController.keyLength),
            ],
          ),
        ),
      ),
    ],
  );
}
