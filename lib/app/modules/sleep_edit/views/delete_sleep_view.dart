// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/sleep_edit_copy.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/sleep_sheets.dart';

/// Sleep › Delete sleep: the scrim and the confirm sheet drawn over the Night
/// page, the sheet's failure, and the toast that offers the undo.
///
/// The route is not opaque, so this page paints no background of its own and
/// keeps no safe area; the Night page beneath supplies both.
class DeleteSleepView extends GetView<DeleteSleepController> {
  const DeleteSleepView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.pageState;
      final sheet =
          state == DeleteSleepState.confirm ||
          state == DeleteSleepState.deleteFailed;
      // A see-through route has no Scaffold: the Material gives its text the
      // theme's style instead of the debug underline.
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (sheet)
              ColoredBox(
                color: colors.ink.withValues(alpha: SleepSheet.scrimAlpha),
              ),
            if (sheet)
              Align(
                alignment: Alignment.bottomCenter,
                child: DeleteSleepSheet(controller: controller),
              ),
            if (state == DeleteSleepState.deletedUndo)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp16,
                child: TdToast(
                  icon: TdIcons.trash2,
                  iconColor: colors.acx,
                  label: SleepEditCopy.lastNightDeleted,
                  action: TdPill(
                    label: SleepEditCopy.undo,
                    fillColor: colors.bg,
                    labelColor: colors.ink,
                    // The night is back: close the route so the confirm
                    // sheet does not open again over it.
                    onTap: () async {
                      final navigator = Navigator.of(context);
                      if (await controller.undo()) await navigator.maybePop();
                    },
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}
