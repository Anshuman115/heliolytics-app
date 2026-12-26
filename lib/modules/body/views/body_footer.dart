// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';

/// The page's foot: the strap's name on the left and what it has done on the
/// right.
class BodyFooter extends StatelessWidget {
  const BodyFooter({super.key, required this.controller, required this.state});

  final BodyController controller;
  final BodyPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwRegular,
      color: colors.mut,
      height: 14 / TdSize.fsCaption,
    );
    final live = state == BodyPageState.live;
    final left = live
        ? BodyCopy.liveSession
        : _deviceLabel(controller.strapCode);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.radio, size: 13, color: colors.mut),
                Flexible(child: Text(left, style: style)),
              ],
            ),
          ),
          const SizedBox(width: TdSize.sp6),
          Flexible(
            // The blocks above already say that the page is loading.
            child: ExcludeSemantics(
              excluding: state == BodyPageState.loading,
              child: Text(
                _right(controller, state),
                textAlign: TextAlign.end,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _deviceLabel(String? code) =>
      code == null ? BodyCopy.deviceName : '${BodyCopy.deviceName} ..$code';

  static String _right(BodyController controller, BodyPageState state) {
    return switch (state) {
      BodyPageState.loading => BodyCopy.loading,
      BodyPageState.connecting => BodyCopy.linking,
      BodyPageState.live => BodyCopy.streamingNow,
      BodyPageState.emptyDay || BodyPageState.noData => BodyCopy.notSynced,
      BodyPageState.spo2Missing => BodyCopy.noSpo2,
      _ => _syncedCaption(controller.syncAge),
    };
  }

  static String _syncedCaption(Duration? age) {
    if (age == null) return BodyCopy.notSynced;
    final minutes = age.inMinutes;
    if (minutes < 1) return BodyCopy.syncedNow;
    if (minutes < 60) return '${BodyCopy.synced}${minutes}m${BodyCopy.ago}';
    final hours = age.inHours;
    if (hours < 24) return '${BodyCopy.synced}${hours}h${BodyCopy.ago}';
    return '${BodyCopy.synced}${age.inDays}d${BodyCopy.ago}';
  }
}
