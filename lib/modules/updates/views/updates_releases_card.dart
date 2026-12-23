// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/updates/views/updates_copy.dart';

/// The card with the row that opens the release page.
class UpdatesReleasesCard extends StatelessWidget {
  const UpdatesReleasesCard({super.key, required this.onReleasePage});

  /// Opens the release page.
  final VoidCallback onReleasePage;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp18,
      ),
      child: InkWell(
        onTap: onReleasePage,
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
    );
  }
}
