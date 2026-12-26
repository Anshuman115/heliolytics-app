// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';

/// The question being typed, and Send, which is Stop while an answer runs.
class AskComposer extends StatefulWidget {
  const AskComposer({super.key, required this.controller, this.focus});

  final AskController controller;
  final FocusNode? focus;

  @override
  State<AskComposer> createState() => _AskComposerState();
}

class _AskComposerState extends State<AskComposer> {
  static const int _mostLines = 5;
  static const double _button = 36;

  /// The length from which the input counts.
  static const int _countFrom = AskService.maxQuestion - 200;

  late final TextEditingController _text = TextEditingController(
    text: controller.draft.value,
  );
  late final Worker _draft;

  AskController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _draft = ever<String>(controller.draft, (value) {
      if (_text.text == value) return;
      _text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  @override
  void dispose() {
    _draft.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBodyLg,
      fontWeight: TdWeight.fwRegular,
      height: 20 / TdSize.fsBodyLg,
      color: colors.ink,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp16,
        TdSize.sp6,
        TdSize.sp6,
        TdSize.sp6,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.r24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp10,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _text,
                    focusNode: widget.focus,
                    onChanged: (value) => controller.draft.value = value,
                    minLines: 1,
                    maxLines: _mostLines,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    cursorColor: colors.acx,
                    cursorWidth: 2,
                    style: style,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: AskCopy.hint,
                      hintStyle: style.copyWith(color: colors.mut),
                    ),
                  ),
                  Obx(() => _count(colors)),
                ],
              ),
            ),
          ),
          Obx(() => _action(colors)),
        ],
      ),
    );
  }

  Widget _count(TdColors colors) {
    final used = controller.draftLength;
    if (used < _countFrom) return const SizedBox.shrink();
    final over = used > AskService.maxQuestion;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp4),
      child: Text(
        AskCopy.count(used, AskService.maxQuestion),
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: over ? TdWeight.fwBold : TdWeight.fwRegular,
          color: over ? colors.acx : colors.mut,
        ),
      ),
    );
  }

  Widget _action(TdColors colors) {
    if (controller.live.value != null) {
      final stopping = controller.stopping.value;
      return _RoundButton(
        icon: TdIcons.square,
        label: stopping ? AskCopy.stopping : AskCopy.stop,
        size: _button,
        onTap: stopping ? null : controller.stop,
      );
    }
    return _RoundButton(
      icon: TdIcons.arrowUp,
      label: AskCopy.send,
      size: _button,
      onTap: controller.canSend ? controller.send : null,
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.size,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      child: TdTap(
        label: label,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? colors.ink : colors.well,
            borderRadius: BorderRadius.circular(TdSize.rPill),
          ),
          child: Icon(icon, size: 18, color: on ? colors.acOnInk : colors.dim),
        ),
      ),
    );
  }
}
