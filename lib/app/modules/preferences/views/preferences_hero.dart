// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_copy.dart';

/// The Preferences hero: the draft's word, its summary chip and the preview.
///
/// The TIME section draws the phone clock at OpenPencil's 56 px size with no chip;
/// the other sections draw a 62 px word and a chip. The loading state swaps
/// the line for OpenPencil's 200x50 skeleton.
class PreferencesHero extends StatelessWidget {
  const PreferencesHero({
    super.key,
    required this.controller,
    required this.state,
  });

  final PreferencesController controller;
  final PreferencesPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == PreferencesPageState.loading;
    final time =
        state != PreferencesPageState.loading &&
        controller.section.value == PreferencesSection.timeFormat;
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
            height: loading ? 50 : (time ? 56 : 62),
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
                            fontSize: time ? TdSize.fsNum56 : TdSize.fsNum62,
                            fontWeight: TdWeight.fwBold,
                            color: colors.ink,
                            letterSpacing: -1.5,
                            height: 1,
                          ),
                        ),
                      ),
                      if (_chip != null)
                        TdPill(
                          label: _chip!,
                          tone: PillTone.well,
                          size: PillSize.compact,
                        ),
                    ],
                  ),
          ),
          Text(
            _sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

  String get _word => switch (_section) {
    PreferencesSection.units => PreferencesCopy.unitsWord(controller.imperial),
    PreferencesSection.timeFormat => controller.clockPreview,
    PreferencesSection.weekStart => PreferencesCopy.weekShort(
      controller.weekStart.value,
    ),
  };

  String? get _chip => switch (_section) {
    PreferencesSection.units => controller.unitsSummaryLine,
    PreferencesSection.timeFormat => null,
    PreferencesSection.weekStart => PreferencesCopy.weekStartChip,
  };

  String get _sub {
    if (state == PreferencesPageState.loading) {
      return PreferencesCopy.reading;
    }
    if (state == PreferencesPageState.saveFailed) {
      return PreferencesCopy.notSaved;
    }
    return switch (_section) {
      PreferencesSection.units => controller.unitsPreview,
      PreferencesSection.timeFormat => PreferencesCopy.timeSub(
        hour24: controller.hour24,
        wake: controller.wakePreview,
      ),
      PreferencesSection.weekStart => PreferencesCopy.weekRange(
        PreferencesCopy.weekShort(controller.weekStart.value),
        PreferencesCopy.weekEnd(controller.weekStart.value),
      ),
    };
  }

  PreferencesSection get _section => state == PreferencesPageState.loading
      ? PreferencesSection.units
      : controller.section.value;
}
