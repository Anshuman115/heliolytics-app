import 'package:flutter/widgets.dart';

import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The Heart zones source wording: the chip on the Heart zones screen and the
/// one-word summary on the Settings hub row.
abstract final class MaxHrSourceCopy {
  static const String setByYou = 'Set by you';

  /// The source chip's label and icon for the profile's maximum.
  static (String, IconData) chip(MaxHrSource source) => switch (source) {
    MaxHrSource.manual => (setByYou, TdIcons.user),
    MaxHrSource.learned => ('Learned from workouts', TdIcons.sparkles),
    MaxHrSource.age => ('Your age, for now', TdIcons.calendar),
    MaxHrSource.strap => ('From your strap', TdIcons.watch),
    MaxHrSource.fallback => ('Default, for now', TdIcons.info),
  };

  /// The Settings hub row's word, e.g. `Max 185 · manual`.
  static String word(MaxHrSource source) => switch (source) {
    MaxHrSource.manual => 'manual',
    MaxHrSource.learned => 'learned',
    MaxHrSource.age => 'age',
    MaxHrSource.strap => 'strap',
    MaxHrSource.fallback => 'default',
  };
}
