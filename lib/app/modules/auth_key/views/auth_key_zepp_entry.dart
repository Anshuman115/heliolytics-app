// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';

/// Pen's 34 px entry row: the key icon, the label and the chevron.
///
/// Signing in to Zepp is a phone capability the app does not have yet, so the
/// row carries no action. Its capability fixture reports false in the fixtures
/// report until the flow exists.
class AuthKeyZeppEntry extends StatelessWidget {
  const AuthKeyZeppEntry({super.key});

  static const double _height = 34;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.keyRound, size: 16, color: colors.acx),
          Text(
            AuthKeyCopy.signInWithZepp,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwBold,
              height: 18 / TdSize.fsBody,
              color: colors.ink,
            ),
          ),
          const Spacer(),
          Icon(TdIcons.chevronRight, size: 14, color: colors.mut),
        ],
      ),
    );
  }
}
