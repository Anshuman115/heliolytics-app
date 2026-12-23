// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_copy.dart';

/// The search row: the icon, the query and the clear button.
class SportSearchField extends StatefulWidget {
  const SportSearchField({super.key, required this.controller});

  final SportChooserController controller;

  @override
  State<SportSearchField> createState() => _SportSearchFieldState();
}

class _SportSearchFieldState extends State<SportSearchField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.query.value,
  );
  late final Worker _queryWorker;

  @override
  void initState() {
    super.initState();
    _queryWorker = ever<String>(widget.controller.query, (value) {
      if (_text.text == value) return;
      _text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  @override
  void dispose() {
    _queryWorker.dispose();
    _text.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    widget.controller.clearQuery();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final active = widget.controller.query.value.trim().isNotEmpty;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rXl),
        border: active
            ? Border.all(
                color: colors.acx,
                width: TdSize.rHair,
                strokeAlign: BorderSide.strokeAlignInside,
              )
            : null,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(
            TdIcons.search,
            size: 18,
            color: active ? colors.ink : colors.mut,
          ),
          Expanded(
            child: TextField(
              controller: _text,
              onChanged: widget.controller.setQuery,
              cursorColor: colors.acx,
              cursorWidth: 2,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwSemibold,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: SportChooserCopy.searchHint,
                hintStyle: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
          ),
          if (active)
            TdTap(
              label: SportChooserCopy.clearSearch,
              onTap: _clear,
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rToggle),
                ),
                child: Icon(TdIcons.x, size: 14, color: colors.ink),
              ),
            ),
        ],
      ),
    );
  }
}
