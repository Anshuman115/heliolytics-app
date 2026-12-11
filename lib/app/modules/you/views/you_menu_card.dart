// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/app/modules/you/views/you_copy.dart';

/// The settings list: band alerts, the cloud, the auth key and the three
/// read-only screens.
class YouMenuCard extends StatelessWidget {
  const YouMenuCard({super.key, required this.controller});

  final YouController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (bandText, bandDot) = _bandStatus(colors);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp2,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          TdListRow(
            icon: TdIcons.bell,
            label: YouCopy.bandAlerts,
            value: bandText,
            valueDotColor: bandDot,
            first: true,
          ),
          TdListRow(
            icon: TdIcons.cloud,
            label: YouCopy.cloudApi,
            value: _cloudText,
          ),
          TdListRow(
            icon: TdIcons.keyRound,
            label: YouCopy.authKey,
            value: _keyText,
          ),
          const TdListRow(
            icon: TdIcons.stethoscope,
            label: YouCopy.diagnostics,
          ),
          const TdListRow(icon: TdIcons.scrollText, label: YouCopy.logs),
          const TdListRow(icon: TdIcons.info, label: YouCopy.about),
        ],
      ),
    );
  }

  String get _cloudText => switch (controller.cloudConfigured.value) {
    true => YouCopy.connected,
    false => YouCopy.required,
    null => YouCopy.empty,
  };

  String get _keyText => switch (controller.authKeySaved.value) {
    true => YouCopy.saved,
    false => YouCopy.required,
    null => YouCopy.empty,
  };

  (String, Color?) _bandStatus(TdColors colors) {
    return switch (controller.bandAlertsStatus) {
      YouBandAlertsStatus.forwarding => (YouCopy.forwarding, colors.dg),
      YouBandAlertsStatus.connecting => (YouCopy.connecting, colors.ac),
      YouBandAlertsStatus.setupRequired => (YouCopy.setupRequired, colors.acx),
      YouBandAlertsStatus.off => (YouCopy.off, colors.dl),
      YouBandAlertsStatus.disconnected => (YouCopy.disconnected, colors.df),
      YouBandAlertsStatus.unknown => (YouCopy.empty, null),
    };
  }
}
