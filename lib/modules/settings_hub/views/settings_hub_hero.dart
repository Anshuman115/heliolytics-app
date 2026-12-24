// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

/// The Settings hub hero: the state's word, its chip and a one-line sub.
///
/// The loading state swaps the 62 px word for OpenPencil's 200x50 skeleton and keeps
/// the sub, so the card below starts in the same place.
class SettingsHubHero extends StatelessWidget {
  const SettingsHubHero({
    super.key,
    required this.state,
    required this.fixCount,
    required this.preferencesFailed,
    required this.hasFolder,
  });

  final SettingsHubPageState state;
  final int fixCount;

  /// Whether the Preferences read is the failing row.
  final bool preferencesFailed;

  /// Whether a backup folder is chosen, so a Data warning names the right fix.
  final bool hasFolder;

  static const double _line = 62;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == SettingsHubPageState.loading;
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp4,
        right: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          SizedBox(
            height: loading ? 50 : _line,
            child: loading
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 200,
                      height: 50,
                      decoration: BoxDecoration(
                        color: colors.well,
                        borderRadius: BorderRadius.circular(TdSize.rTile),
                      ),
                    ),
                  )
                : Row(
                    spacing: TdSize.sp10,
                    children: [
                      Flexible(
                        child: Text(
                          _word,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsNum62,
                            fontWeight: TdWeight.fwBold,
                            color: colors.ink,
                            letterSpacing: -1.5,
                            height: 1,
                          ),
                        ),
                      ),
                      if (_tag != null)
                        TdPill(
                          label: _tag!,
                          icon: state == SettingsHubPageState.list
                              ? TdIcons.check
                              : null,
                          tone: PillTone.accent,
                          size: PillSize.compact,
                        ),
                    ],
                  ),
          ),
          Text(
            _sub,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }

  String get _word => switch (state) {
    SettingsHubPageState.loading => '',
    SettingsHubPageState.offline => SettingsHubCopy.saved,
    SettingsHubPageState.warning => SettingsHubCopy.fixes(fixCount),
    SettingsHubPageState.list => SettingsHubCopy.allSet,
  };

  /// The chip's word; null draws no chip, as OpenPencil's loading frame does.
  String? get _tag => switch (state) {
    SettingsHubPageState.loading => null,
    SettingsHubPageState.offline => SettingsHubCopy.tagCached,
    SettingsHubPageState.warning =>
      preferencesFailed
          ? SettingsHubCopy.preferences
          : SettingsHubCopy.data,
    SettingsHubPageState.list => SettingsHubCopy.tagLive,
  };

  String get _sub => switch (state) {
    SettingsHubPageState.loading => SettingsHubCopy.subReading,
    SettingsHubPageState.offline => SettingsHubCopy.subStale,
    SettingsHubPageState.warning =>
      preferencesFailed
          ? SettingsHubCopy.subPreferences
          : hasFolder
          ? SettingsHubCopy.subBackupFailed
          : SettingsHubCopy.subBackup,
    SettingsHubPageState.list =>
      releaseHidden(Routes.backup)
          ? SettingsHubCopy.subAllSetNoData
          : SettingsHubCopy.subAllSet,
  };
}
