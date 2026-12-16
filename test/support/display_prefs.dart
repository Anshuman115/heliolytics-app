import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/profile/display_prefs_service.dart';
import 'memory_settings.dart';

/// Registers the shared units, clock and week start choices, as main.dart
/// does, so a screen under test draws them; a second call changes the
/// choices. Call [Get.reset] in tearDown.
Future<DisplayPrefsService> chooseDisplayPrefs({
  String units = 'metric',
  String timeFormat = '24h',
  String weekStart = 'monday',
}) async {
  final service =
      DisplayPrefsService.maybe ??
      Get.put<DisplayPrefsService>(
        DisplayPrefsService(testSettings),
        permanent: true,
      );
  await service.apply(
    units: units,
    timeFormat: timeFormat,
    weekStart: weekStart,
  );
  return service;
}
