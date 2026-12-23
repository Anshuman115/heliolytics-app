// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';

/// The toast of a landed delete and its Undo. It goes on its own after a few
/// seconds; a restore in flight holds it, and a failed one offers Retry.
class SleepUndoToast extends StatefulWidget {
  const SleepUndoToast({
    super.key,
    required this.controller,
    required this.onDone,
  });

  /// How long the toast stays when nothing is running.
  static const Duration stay = Duration(seconds: 6);

  final DeleteSleepController controller;

  /// Takes the toast away: its time is up or the night is back.
  final VoidCallback onDone;

  @override
  State<SleepUndoToast> createState() => _SleepUndoToastState();
}

class _SleepUndoToastState extends State<SleepUndoToast> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    _timer = Timer(SleepUndoToast.stay, widget.onDone);
  }

  Future<void> _undo() async {
    _timer?.cancel();
    final restored = await widget.controller.undo();
    if (!mounted) return;
    if (restored) {
      widget.onDone();
    } else {
      _arm();
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final colors = context.td;
    final restoring = widget.controller.restoring.value;
    final failed = widget.controller.restoreFailed.value;
    return TdToast(
      icon: TdIcons.trash2,
      iconColor: colors.acx,
      label: restoring
          ? SleepEditCopy.restoring
          : failed
          ? SleepEditCopy.couldNotRestore
          : SleepEditCopy.lastNightDeleted,
      action: restoring
          ? null
          : TdPill(
              label: failed ? SleepEditCopy.retry : SleepEditCopy.undo,
              fillColor: colors.bg,
              labelColor: colors.ink,
              onTap: _undo,
            ),
    );
  });
}
