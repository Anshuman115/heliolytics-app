// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The two rows under the choices: the Appearance entry and the static
/// Profile extras entry.
class PreferencesRowsCard extends StatelessWidget {
  const PreferencesRowsCard({
    super.key,
    required this.controller,
    required this.loading,
  });

  final PreferencesController controller;
  final bool loading;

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
          TdAreaRow(
            icon: TdIcons.palette,
            label: PreferencesCopy.appearance,
            value: loading ? null : _appearanceValue,
            loading: loading,
            skeletonWidth: 120,
            first: true,
            onTap: loading ? null : () => Get.toNamed<void>(Routes.appearance),
          ),
          TdAreaRow(
            icon: TdIcons.userRound,
            label: PreferencesCopy.profileExtras,
            value: PreferencesCopy.profileExtrasValue,
            loading: loading,
            skeletonWidth: 150,
            onTap: loading
                ? null
                : () => Get.toNamed<void>(Routes.profileExtras),
          ),
        ],
      ),
    );
  }

  String get _appearanceValue => PreferencesCopy.appearanceValue(
    dots: controller.numberStyle == NumberStyle.dots,
    theme: controller.themeMode,
  );
}
