// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The 42 px bar above a health metric page: back, title and one action.
///
/// OpenPencil draws it on the rows that stand alone, such as Compare and Time to
/// recover, instead of the Trends switcher and top bar.
class MetricBackBar extends StatelessWidget {
  const MetricBackBar({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;

  /// The action's icon; null draws the title alone, as Time to recover does
  /// for the rows without an info action.
  final IconData? action;

  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: () => Get.back<void>(),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
          if (action != null) TdIconButton(icon: action!, onPressed: onAction),
        ],
      ),
    );
  }
}
