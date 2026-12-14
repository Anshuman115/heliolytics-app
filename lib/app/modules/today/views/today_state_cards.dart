// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The strip above the loaded page: a leading tile, two lines and an action.
///
/// The Cloud API setup banner and the stale day's sync banner share it.
class TodayNoticeStrip extends StatelessWidget {
  const TodayNoticeStrip({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      radius: TdSize.r22,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp12,
      ),
      children: [
        Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: TdSize.sp24 + TdSize.sp10,
              height: TdSize.sp24 + TdSize.sp10,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rLg),
              ),
              child: Icon(icon, size: TdSize.sp18, color: td.onac),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(
                      size: TdSize.fsLabel,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
                ],
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAction,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp7,
                  horizontal: TdSize.sp11,
                ),
                decoration: BoxDecoration(
                  color: td.ink,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  action,
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.bg,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The Cloud API strip above the loaded page when no API is configured.
class TodayCloudStrip extends StatelessWidget {
  const TodayCloudStrip({super.key, this.onSetUp});

  final VoidCallback? onSetUp;

  @override
  Widget build(BuildContext context) => TodayNoticeStrip(
    icon: TdIcons.cloudOff,
    title: TodayCopy.cloudApiNotSet,
    subtitle: TodayCopy.addUrlAndKey,
    action: TodayCopy.setUp,
    onAction: onSetUp,
  );
}

/// The failed day's card: what happened and the two ways forward.
class TodayErrorCard extends StatelessWidget {
  const TodayErrorCard({
    super.key,
    this.keyRefused = false,
    this.onRetry,
    this.onCloudSettings,
  });

  /// The server refused the phone key: the fix is the key, not the network.
  final bool keyRefused;
  final VoidCallback? onRetry;
  final VoidCallback? onCloudSettings;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.all(TdSize.sp18),
      gap: TdSize.sp12,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: TdSize.sp40 + TdSize.sp4,
            height: TdSize.sp40 + TdSize.sp4,
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.r15),
            ),
            child: Icon(TdIcons.cloudOff, size: TdSize.sp22, color: td.onac),
          ),
        ),
        Text(
          TodayCopy.couldNotLoad,
          style: todaySans(
            size: TdSize.fsH3,
            weight: TdWeight.fwBold,
            color: td.ink,
            letterSpacing: -0.6,
            height: 1.05,
          ),
        ),
        Text(
          keyRefused ? TodayCopy.keyRefusedBody : TodayCopy.checkConnection,
          style: todaySans(size: TdSize.fsSm, color: td.mut),
        ),
        TdButton(
          label: TodayCopy.retry,
          icon: TdIcons.refreshCw,
          onPressed: onRetry,
        ),
        TdButton(
          label: TodayCopy.cloudApiSettings,
          icon: TdIcons.cloud,
          kind: ButtonKind.secondary,
          height: TdSize.sp24 + TdSize.sp20,
          radius: TdSize.rXl,
          onPressed: onCloudSettings,
        ),
      ],
    );
  }
}

/// The failed day's last good day and the empty day grid since.
class TodayWaitingCard extends StatelessWidget {
  const TodayWaitingCard({
    super.key,
    required this.waitingDays,
    required this.lastGoodDay,
  });

  /// Whole days since the last sync, or null when it never synced.
  final int? waitingDays;

  /// `Sat 28`, the newest saved day's short date.
  final String? lastGoodDay;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp8,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const TodayCaption(TodayCopy.waitingForSync),
            Text(
              waitingDays == null
                  ? TodayCopy.dash
                  : TodayCopy.days(waitingDays!),
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
          ],
        ),
        const SizedBox(
          height: TdSize.sp64 + TdSize.sp12,
          child: TodayEmptyDots(),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              TodayCopy.lastGoodDay,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
            Text(
              lastGoodDay ?? TodayCopy.dash,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.mut,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The empty day's card: what a sync would fill and the button to start one.
class TodaySyncCard extends StatelessWidget {
  const TodaySyncCard({super.key, this.onSync});

  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp18,
      ),
      gap: TdSize.sp10,
      children: [
        Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: TdSize.sp32 + TdSize.sp4,
              height: TdSize.sp32 + TdSize.sp4,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(TdIcons.refreshCw, size: TdSize.sp18, color: td.onac),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    TodayCopy.noDataYet,
                    style: todaySans(
                      size: TdSize.fsTitle,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  Text(
                    TodayCopy.syncToFill,
                    style: todaySans(size: TdSize.fsCaption, color: td.mut),
                  ),
                ],
              ),
            ),
          ],
        ),
        TdButton(
          label: TodayCopy.syncNow,
          icon: TdIcons.refreshCw,
          onPressed: onSync,
        ),
      ],
    );
  }
}

/// The empty day's preview of the cards a sync would fill.
class TodayAfterSyncCard extends StatelessWidget {
  const TodayAfterSyncCard({super.key});

  static const int _rows = 3;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp7,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const TodayCaption(TodayCopy.afterSync),
            Text(
              TodayCopy.cards(_rows),
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
          ],
        ),
        _row(context, TdIcons.moon, TodayCopy.previewSleep),
        _row(context, TdIcons.zap, TodayCopy.previewRecovery),
        _row(context, TdIcons.activity, TodayCopy.previewBody),
      ],
    );
  }

  Widget _row(BuildContext context, IconData icon, String label) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp18,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(icon, size: TdSize.sp13, color: td.dim),
          Text(
            label,
            style: todaySans(size: TdSize.fsCaption, color: td.mut),
          ),
          const Spacer(),
          Row(
            spacing: TdSize.sp4,
            children: [
              for (var index = 0; index < 5; index++)
                const TodaySkeletonBar(
                  width: TdSize.sp12,
                  height: TdSize.sp5,
                  radius: TdSize.rPill,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
