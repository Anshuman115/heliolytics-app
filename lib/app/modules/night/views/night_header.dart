// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_style.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Night page's title bar: back, the screen name, the calendar and info
/// buttons, and the adjust sleep entry.
///
/// OpenPencil names Adjust sleep as the night's one entry, so the pencil opens Sleep
/// times with the main session's id; a night whose id did not arrive keeps
/// the pencil inert.
class NightHeader extends StatelessWidget {
  const NightHeader({super.key, required this.controller});

  final NightController controller;

  /// Opens Sleep times on the night's main session.
  void _openAdjust(BuildContext context) {
    final id = controller.sessionId;
    if (id == null) return;
    Get.toNamed<void>(Routes.adjustSleep(id, controller.dayKey));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final unworn =
        state == NightPageState.loading || state == NightPageState.notWorn;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: Get.back<void>,
          ),
          Expanded(
            child: Text(
              NightCopy.title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: nightSans(
                size: TdSize.fsTitle,
                weight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          TdIconButton(icon: TdIcons.calendar, onPressed: () {}),
          TdIconButton(icon: TdIcons.info, onPressed: () {}),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openAdjust(context),
            child: Container(
              width: TdSize.sp32,
              height: TdSize.sp32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(
                unworn ? TdIcons.moonStar : TdIcons.pencil,
                size: TdSize.sp16,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
