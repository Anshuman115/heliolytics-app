// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_sheets.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_undo_toast.dart';

/// Sleep › Delete sleep: the scrim and the sheet drawn over the Night page,
/// with its loading and failed reads, and the toast that offers the undo.
///
/// The route is not opaque, so this page paints no background of its own and
/// keeps no safe area; the Night page beneath supplies both. The route blocks
/// that page, so a landed delete closes it and leaves the toast over the page.
class DeleteSleepView extends GetView<DeleteSleepController> {
  const DeleteSleepView({super.key});

  Future<void> _delete(BuildContext context) async {
    if (!await controller.delete() || !context.mounted) return;
    final navigator = Navigator.of(context);
    if (!navigator.canPop()) return;
    // The controller is read now: the route's disposal drops its binding.
    final deleted = controller;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(TdSize.sp16),
            child: Material(
              type: MaterialType.transparency,
              child: SleepUndoToast(controller: deleted, onDone: entry.remove),
            ),
          ),
        ),
      ),
    );
    final overlay = navigator.overlay!;
    navigator.pop();
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final deleted = controller.pageState == DeleteSleepState.deletedUndo;
      // Back waits while the delete runs.
      return TdSheetScope(
        open: controller.deleting.value,
        onClose: null,
        // A see-through route has no Scaffold: the Material gives its text the
        // theme's style instead of the debug underline.
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!deleted)
                TdRouteModal(
                  label: SleepEditCopy.deleteTitle,
                  onDismiss: null,
                  scrim: colors.ink.withValues(alpha: SleepSheet.scrimAlpha),
                  child: DeleteSleepSheet(
                    controller: controller,
                    onDelete: () => _delete(context),
                  ),
                )
              else
                Positioned(
                  left: TdSize.sp16,
                  right: TdSize.sp16,
                  bottom: TdSize.sp16,
                  child: SleepUndoToast(
                    controller: controller,
                    onDone: () {
                      final navigator = Navigator.of(context);
                      if (navigator.canPop()) navigator.pop();
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
