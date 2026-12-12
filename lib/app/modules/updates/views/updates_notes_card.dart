// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/updates/views/updates_copy.dart';

/// The release notes card: the version and what it brings, on a filled card.
class UpdatesNotesCard extends StatelessWidget {
  const UpdatesNotesCard({
    super.key,
    required this.version,
    required this.notes,
  });

  /// The release's version, without its `v`.
  final String version;
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  UpdatesCopy.whatsNew,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ),
              Text(
                'v$version',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          for (final note in notes)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: colors.acx,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    note,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
