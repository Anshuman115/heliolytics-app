// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';

/// The accent button under the hero: sync, connect, or the busy state.
class StrapPrimaryControl extends StatelessWidget {
  const StrapPrimaryControl({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final busy =
        state == StrapPageState.connecting || state == StrapPageState.syncing;
    if (busy) {
      return TdButton(
        label: StrapCopy.primary(state),
        icon: TdIcons.refreshCw,
        kind: ButtonKind.secondary,
        disabled: true,
        height: 46,
      );
    }
    return TdButton(
      label: StrapCopy.primary(state),
      icon: state == StrapPageState.disconnected
          ? TdIcons.bluetooth
          : TdIcons.refreshCw,
      height: 56,
      onPressed: controller.syncNow,
    );
  }
}

/// Upload and Scan, dimmed while the link is busy.
class StrapActionRow extends StatelessWidget {
  const StrapActionRow({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final busy =
        controller.state == StrapPageState.connecting ||
        controller.state == StrapPageState.syncing;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdButton(
            label: StrapCopy.upload,
            icon: TdIcons.upload,
            kind: ButtonKind.secondary,
            disabled: busy,
            height: 50,
          ),
        ),
        Expanded(
          child: TdButton(
            label: StrapCopy.scan,
            icon: TdIcons.search,
            kind: ButtonKind.secondary,
            disabled: busy,
            height: 50,
          ),
        ),
      ],
    );
  }
}

/// Read again and Find device.
class StrapSecondaryRow extends StatelessWidget {
  const StrapSecondaryRow({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdButton(
            label: StrapCopy.readAgain,
            icon: TdIcons.rotateCw,
            kind: ButtonKind.secondary,
            height: 46,
            onPressed: controller.readAgain,
          ),
        ),
        Expanded(
          child: TdButton(
            label: StrapCopy.findDevice,
            icon: TdIcons.zap,
            kind: ButtonKind.secondary,
            height: 46,
            onPressed: controller.findDevice,
          ),
        ),
      ],
    );
  }
}

/// The strap control entries: three rows of quiet pills.
class StrapEntryChips extends StatelessWidget {
  const StrapEntryChips({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp5,
      children: [
        _row([
          StrapCopy.batteryEntry,
          StrapCopy.wearEntry,
          StrapCopy.queueEntry,
          StrapCopy.manageEntry,
        ]),
        _row([
          StrapCopy.alarmsEntry,
          StrapCopy.hrAlertsEntry,
          StrapCopy.offBodyEntry,
          StrapCopy.actionsEntry,
        ]),
        _row([StrapCopy.syncEntry(controller.state), StrapCopy.wakeBuzzEntry]),
      ],
    );
  }

  static Widget _row(List<String> labels) => Wrap(
    spacing: TdSize.sp6,
    runSpacing: TdSize.sp5,
    children: [
      for (final label in labels) TdPill(label: label, tone: PillTone.well),
    ],
  );
}

/// The handwritten line at the bottom of the page.
class StrapFooterNote extends StatelessWidget {
  const StrapFooterNote({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TdHandNote(
        StrapCopy.note(controller.state, progress: controller.syncProgressPct),
        size: TdHandNoteSize.heading,
      ),
    );
  }
}

/// The one-line explanation under the note.
class StrapFinePrint extends StatelessWidget {
  const StrapFinePrint({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      StrapCopy.reReads,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: colors.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}
