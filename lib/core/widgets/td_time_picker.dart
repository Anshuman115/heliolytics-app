import 'package:flutter/material.dart';

import 'package:heliolytics/core/utils/display_format.dart';

/// Asks for a time of day on the clock the user chose in Preferences, or null
/// when they cancel.
Future<TimeOfDay?> showTdTimePicker(BuildContext context, TimeOfDay initial) =>
    showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(alwaysUse24HourFormat: displayHour24()),
        child: child!,
      ),
    );
