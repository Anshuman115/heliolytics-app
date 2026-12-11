// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_copy.dart';

/// The beta blocker and pregnancy switches.
class ProfileExtrasSwitchesCard extends StatelessWidget {
  const ProfileExtrasSwitchesCard({
    super.key,
    required this.betaBlockers,
    required this.pregnant,
    required this.loading,
    required this.onBetaBlockers,
    required this.onPregnant,
  });

  final bool betaBlockers;
  final bool pregnant;
  final bool loading;
  final ValueChanged<bool> onBetaBlockers;
  final ValueChanged<bool> onPregnant;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          _SwitchRow(
            icon: TdIcons.heartPulse,
            title: ProfileExtrasCopy.betaBlockers,
            subtitle: ProfileExtrasCopy.zonesAdjust,
            value: betaBlockers,
            onChanged: onBetaBlockers,
            first: true,
            loading: loading,
          ),
          _SwitchRow(
            icon: TdIcons.baby,
            title: ProfileExtrasCopy.pregnant,
            subtitle: ProfileExtrasCopy.pausesVo2Max,
            value: pregnant,
            onChanged: onPregnant,
            first: false,
            loading: loading,
            subtitleAccent: pregnant,
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.first,
    required this.loading,
    this.subtitleAccent = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool first;
  final bool loading;
  final bool subtitleAccent;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 60,
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: colors.line)),
            ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: TdSize.sp20, color: colors.acx),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp2,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
                if (loading)
                  Container(
                    width: 80,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                  )
                else
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: subtitleAccent
                          ? TdWeight.fwBold
                          : TdWeight.fwRegular,
                      color: subtitleAccent ? colors.acx : colors.mut,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
              ],
            ),
          ),
          if (loading)
            Container(
              width: 42,
              height: 26,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
            )
          else
            TdToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
