// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/updates/views/updates_copy.dart';

/// The daily-check card: a switch row, and the releases row when the release
/// page can be opened.
class UpdatesSwitchCard extends StatelessWidget {
  const UpdatesSwitchCard({
    super.key,
    required this.daily,
    required this.onDailyChanged,
    this.onReleasePage,
  });

  final bool daily;
  final ValueChanged<bool> onDailyChanged;

  /// Opens the release page; null hides the row (no launcher is available).
  final VoidCallback? onReleasePage;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final openReleasePage = onReleasePage;
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 60,
            child: Row(
              spacing: TdSize.sp12,
              children: [
                Icon(TdIcons.bellRing, size: 20, color: colors.acx),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp2,
                    children: [
                      Text(
                        UpdatesCopy.checkDailyTitle,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBodyLg,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          height: 19 / TdSize.fsBodyLg,
                        ),
                      ),
                      Text(
                        UpdatesCopy.checkDailySub,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.mut,
                          height: 15 / TdSize.fsSm,
                        ),
                      ),
                    ],
                  ),
                ),
                TdToggle(value: daily, onChanged: onDailyChanged),
              ],
            ),
          ),
          if (openReleasePage != null) ...[
            Container(height: 1, color: colors.line),
            InkWell(
              onTap: openReleasePage,
              child: SizedBox(
                height: 60,
                child: Row(
                  spacing: TdSize.sp12,
                  children: [
                    Icon(TdIcons.externalLink, size: 20, color: colors.acx),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: TdSize.sp2,
                        children: [
                          Text(
                            UpdatesCopy.allReleasesTitle,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsBodyLg,
                              fontWeight: TdWeight.fwBold,
                              color: colors.ink,
                              height: 19 / TdSize.fsBodyLg,
                            ),
                          ),
                          Text(
                            UpdatesCopy.allReleasesSub,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsSm,
                              fontWeight: TdWeight.fwRegular,
                              color: colors.mut,
                              height: 15 / TdSize.fsSm,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(TdIcons.chevronRight, size: 16, color: colors.dim),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
