// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The bar of at least 42 px at the top of a detail page: the back button, the page
/// title, and the entries the page keeps on the right.
class TdBackBar extends StatelessWidget {
  const TdBackBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.onBack,
    this.padding = gutter,
  });

  /// The padding the bar wears on a page with no gutter of its own.
  static const EdgeInsets gutter = EdgeInsets.fromLTRB(
    TdSize.sp2,
    TdSize.sp4,
    TdSize.sp2,
    TdSize.sp2,
  );

  static const double height = 42;

  final String title;

  /// The right-hand entries, drawn in order after the title.
  final List<Widget> actions;

  /// Null goes back with [Get.back].
  final VoidCallback? onBack;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Padding(
        padding: padding,
        child: Row(
          spacing: TdSize.sp10,
          children: [
            TdIconButton(
              icon: TdIcons.chevronLeft,
              label: 'Back',
              onPressed: onBack ?? Get.back<void>,
            ),
            Expanded(
              child: Text(
                title,
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitle,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 22 / TdSize.fsTitle,
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}
