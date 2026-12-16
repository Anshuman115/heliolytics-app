// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Night page's title bar: back, the screen name, and the adjust sleep
/// and delete sleep entries.
///
/// The pencil opens Sleep times with the main session's id and the trash
/// opens Delete sleep with the same id; a night whose id did not arrive keeps
/// the pencil inert and hides the trash.
class NightHeader extends StatelessWidget {
  const NightHeader({super.key, required this.controller});

  final NightController controller;

  /// Opens Sleep times on the night's main session.
  void _openAdjust(BuildContext context) {
    final id = controller.sessionId;
    if (id == null) return;
    Get.toNamed<void>(Routes.adjustSleep(id, controller.dayKey));
  }

  /// Opens Delete sleep on the night's main session.
  void _openDelete(BuildContext context) {
    final id = controller.sessionId;
    if (id == null) return;
    Get.toNamed<void>(Routes.deleteSleep(id, controller.dayKey));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final unworn =
        state == NightPageState.loading || state == NightPageState.notWorn;
    final hasSession = controller.sessionId != null;
    return TdBackBar(
      title: NightCopy.title,
      actions: [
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
        if (hasSession)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openDelete(context),
            child: Container(
              width: TdSize.sp32,
              height: TdSize.sp32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(
                TdIcons.trash2,
                size: TdSize.sp16,
                color: colors.ink,
              ),
            ),
          ),
      ],
    );
  }
}
