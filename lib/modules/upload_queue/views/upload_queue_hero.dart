// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';
import 'package:heliolytics/modules/upload_queue/views/upload_queue_copy.dart';

/// The dark hero: uploads still to send, the dots, the status chip and the
/// line under it. Its quiet text is `dim`: `mut` is too close to `ink`.
class UploadQueueHero extends StatelessWidget {
  const UploadQueueHero({
    super.key,
    required this.controller,
    required this.state,
  });

  final UploadQueueController controller;
  final UploadQueueState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == UploadQueueState.loading;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp18,
      ),
      color: colors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp2,
            children: [
              _caption(colors, UploadQueueCopy.captionLeft),
              _caption(colors, UploadQueueCopy.captionRight),
            ],
          ),
          if (loading) const _LoadingBody() else _body(context, colors),
        ],
      ),
    );
  }

  Widget _caption(TdColors colors, String text) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsTiny,
      fontWeight: TdWeight.fwBold,
      letterSpacing: 1.4,
      color: colors.dim,
      height: 11 / TdSize.fsTiny,
    ),
  );

  Widget _body(BuildContext context, TdColors colors) {
    final chip = _chip();
    final foot = _foot();
    final blocked = state == UploadQueueState.blocked;
    final count = blocked ? controller.blockedParts : controller.nightsLeft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        // The dots move under the count when the text leaves them no room.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: TdSize.sp10,
          runSpacing: TdSize.sp10,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp10,
              children: [
                Text(
                  '$count',
                  // The number is large already; its unit needs the width.
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsHero,
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: -5,
                    color: colors.bg,
                    height: 0.9,
                  ),
                ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _unit(colors, UploadQueueCopy.uploadsUnit(count)),
                      _unit(colors, switch (state) {
                        UploadQueueState.uploading => UploadQueueCopy.leftWord,
                        UploadQueueState.blocked => UploadQueueCopy.blockedWord,
                        _ => UploadQueueCopy.waitingWord,
                      }),
                    ],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp8,
              children: [
                for (final dot in controller.heroDots) _HeroDot(dot: dot),
              ],
            ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TdSize.sp8,
                  runSpacing: TdSize.sp4,
                  children: [
                    chip,
                    if (foot != null)
                      Text(
                        foot,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.dim,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _unit(TdColors colors, String text) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsTitle,
      fontWeight: TdWeight.fwBold,
      color: colors.dim,
      height: 1.15,
    ),
  );

  Widget _chip() => switch (state) {
    UploadQueueState.blocked || UploadQueueState.signedOut => const TdPill(
      label: UploadQueueCopy.chipNotSent,
      icon: TdIcons.circleAlert,
    ),
    UploadQueueState.uploading => const TdPill(
      label: UploadQueueCopy.chipUploading,
      icon: TdIcons.loader,
    ),
    UploadQueueState.failed => TdPill(
      label: UploadQueueCopy.failedChip(controller.failedCount),
      icon: TdIcons.circleAlert,
    ),
    UploadQueueState.offline => const TdPill(
      label: UploadQueueCopy.chipNoNetwork,
      icon: TdIcons.wifiOff,
    ),
    UploadQueueState.wifiOnly => const TdPill(
      label: UploadQueueCopy.chipWifiOnly,
      icon: TdIcons.wifi,
    ),
    UploadQueueState.threeWaiting => TdPill(
      label: UploadQueueCopy.onPhone(controller.waitingBytes),
      icon: TdIcons.database,
    ),
    _ => const TdPill(
      label: UploadQueueCopy.chipAllUploaded,
      icon: TdIcons.check,
    ),
  };

  String? _foot() => switch (state) {
    UploadQueueState.blocked => UploadQueueCopy.kept(controller.blockedBytes),
    UploadQueueState.uploading => UploadQueueCopy.sizeOf(
      controller.sentBytes,
      controller.totalBytes,
    ),
    UploadQueueState.failed ||
    UploadQueueState.signedOut ||
    UploadQueueState.offline => UploadQueueCopy.kept(controller.waitingBytes),
    UploadQueueState.wifiOnly => UploadQueueCopy.size(controller.waitingBytes),
    UploadQueueState.threeWaiting => switch (controller.oldestNightDate) {
      final date? => UploadQueueCopy.oldest(date),
      null => null,
    },
    UploadQueueState.sent => UploadQueueCopy.justNow,
    UploadQueueState.empty => switch (controller.lastSentAt) {
      final at? => UploadQueueCopy.lastSent(at),
      null => null,
    },
    UploadQueueState.loading => null,
  };
}

/// One 20 px hero dot.
class _HeroDot extends StatelessWidget {
  const _HeroDot({required this.dot});

  final UploadHeroDot dot;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (fill, ring) = switch (dot) {
      UploadHeroDot.sent => (colors.bg, null),
      UploadHeroDot.active => (colors.ac, null),
      UploadHeroDot.waiting => (null, colors.ac),
      UploadHeroDot.empty => (null, colors.dim),
    };
    return Container(
      width: TdSize.sp20,
      height: TdSize.sp20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: ring == null ? null : Border.all(color: ring, width: 2),
      ),
    );
  }
}

/// The hero's loading shapes OpenPencil draws.
class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget bar(double width, double height, double radius) => Opacity(
      opacity: 0.3,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colors.mut,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            bar(80, 78, TdSize.rXl),
            const Spacer(),
            bar(80, 20, TdSize.rMd),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [bar(150, 32, TdSize.rXl), bar(70, 10, TdSize.rPill)],
        ),
      ],
    );
  }
}
