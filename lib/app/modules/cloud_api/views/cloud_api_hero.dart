// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_copy.dart';

/// The cloud tile with the caption and the hero title.
class CloudApiHero extends StatelessWidget {
  const CloudApiHero({super.key, required this.state});

  final CloudApiPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == CloudApiPageState.loading;
    final failed = state == CloudApiPageState.loadFailed;
    final titleSize = failed ? TdSize.fsH1 : TdSize.fsH2;
    return SizedBox(
      height: 52,
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: loading ? colors.well : colors.ac,
              borderRadius: BorderRadius.circular(TdSize.rXl),
            ),
            child: Icon(
              failed ? TdIcons.cloudOff : TdIcons.cloud,
              size: 24,
              color: loading ? colors.mut : colors.onac,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  CloudApiCopy.caption,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    letterSpacing: TdSize.lsCaps,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                Text(
                  failed
                      ? CloudApiCopy.noSettings
                      : (loading
                            ? CloudApiCopy.loadingTitle
                            : CloudApiCopy.hero),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: titleSize,
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: failed ? -1.2 : -0.8,
                    color: loading ? colors.mut : colors.ink,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
