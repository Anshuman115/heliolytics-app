// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/sync_kinds/controllers/sync_kinds_controller.dart';
import 'package:heliolytics/modules/sync_kinds/views/sync_kinds_copy.dart';

/// Strap › Sync details: the last sync of every kind.
class SyncKindsView extends GetView<SyncKindsController> {
  const SyncKindsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final kinds = controller.kinds;
      final failed = state == SyncKindsPageState.failed;
      return DayTone(
        state: failed ? TdDayState.off : TdDayState.on,
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              const StrapHeader(title: SyncKindsCopy.title),
              if (failed)
                TdBanner(
                  icon: TdIcons.refreshCw,
                  title: SyncKindsCopy.failedTitle(kinds.failedCount),
                  subtitle: SyncKindsCopy.failedLine(kinds),
                  actionLabel: SyncKindsCopy.retry,
                  onAction: controller.retry,
                ),
              _HeroRow(controller: controller),
              if (controller.uploading)
                Text(
                  SyncKindsCopy.uploadingNote,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    color: context.td.mut,
                    height: 1.4,
                  ),
                ),
              if (!controller.resending) _KindsCard(controller: controller),
            ],
          ),
        ),
      );
    });
  }
}

/// The big count and the chip beside it.
class _HeroRow extends StatelessWidget {
  const _HeroRow({required this.controller});

  final SyncKindsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final kinds = controller.kinds;
    final uploading = controller.uploading;
    final size = uploading
        ? TdSize.fsNum36
        : state == SyncKindsPageState.failed
        ? TdSize.fsNum52
        : TdSize.fsNum60;
    final chip = switch (state) {
      SyncKindsPageState.progress when uploading => null,
      SyncKindsPageState.progress => TdPill(
        label: SyncKindsCopy.pullingChip(kinds.current),
        icon: TdIcons.refreshCw,
      ),
      SyncKindsPageState.failed => TdPill(
        label: SyncKindsCopy.failedChip(kinds.failedCount),
        icon: TdIcons.triangleAlert,
      ),
      _ => null,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp10,
      children: [
        Text(
          uploading ? SyncKindsCopy.uploading : SyncKindsCopy.heroCount(kinds),
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: size,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 1,
          ),
        ),
        if (chip != null)
          Padding(
            padding: const EdgeInsets.only(bottom: TdSize.sp4),
            child: chip,
          ),
      ],
    );
  }
}

class _KindsCard extends StatelessWidget {
  const _KindsCard({required this.controller});

  final SyncKindsController controller;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        children: [
          for (final entry in controller.kinds.entries)
            _KindRow(entry: entry, controller: controller),
        ],
      ),
    );
  }
}

class _KindRow extends StatelessWidget {
  const _KindRow({required this.entry, required this.controller});

  final SyncKindEntry entry;
  final SyncKindsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final status = entry.status;
    final waiting = status == SyncKindStatus.waiting;
    final emphasised =
        status == SyncKindStatus.pulling || status == SyncKindStatus.failed;
    final label = Text(
      entry.kind.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsLabel,
        fontWeight: emphasised ? TdWeight.fwBold : TdWeight.fwMedium,
        color: waiting ? colors.dim : colors.ink,
        height: 17 / TdSize.fsLabel,
      ),
    );
    return SizedBox(
      height: 28,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          _leading(colors),
          Expanded(child: label),
          ..._trailing(colors),
        ],
      ),
    );
  }

  Widget _leading(TdColors colors) => switch (entry.status) {
    SyncKindStatus.done => const TdDot(kind: DotKind.good, size: 14),
    SyncKindStatus.pulling => const TdDot(kind: DotKind.pending, size: 14),
    SyncKindStatus.waiting => const TdDot(kind: DotKind.empty, size: 14),
    SyncKindStatus.failed => Icon(
      TdIcons.triangleAlert,
      size: 14,
      color: colors.acx,
    ),
  };

  List<Widget> _trailing(TdColors colors) {
    TextStyle small(Color color, FontWeight weight) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsSm,
      fontWeight: weight,
      color: color,
      height: 15 / TdSize.fsSm,
    );
    switch (entry.status) {
      case SyncKindStatus.done:
        return [
          Text(
            SyncKindsCopy.count(entry),
            style: small(colors.mut, TdWeight.fwRegular),
          ),
        ];
      case SyncKindStatus.waiting:
        return [
          Text(
            SyncKindsCopy.dash,
            style: small(colors.dim, TdWeight.fwRegular),
          ),
        ];
      case SyncKindStatus.pulling:
        // A total is not known while the kind is read, so the row names the
        // confirmed pages and bytes instead of a made-up percentage.
        return [
          Text(
            SyncKindsCopy.active(controller.run),
            style: small(colors.ink, TdWeight.fwBold),
          ),
        ];
      case SyncKindStatus.failed:
        return [
          Text(SyncKindsCopy.failed, style: small(colors.acx, TdWeight.fwBold)),
          Obx(
            () => TdPill(
              label: SyncKindsCopy.retry,
              tone: PillTone.ink,
              onTap: controller.retrying.value ? null : controller.retry,
            ),
          ),
        ];
    }
  }
}
