import 'package:flutter/services.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';

/// Tells Android whether a workout is running, so swiping the app away keeps
/// the Flutter engine until the workout is finished.
Future<void> setWorkoutActive(bool active) async {
  const channel = MethodChannel(backgroundLinkChannel);
  try {
    await channel.invokeMethod<void>('setWorkoutActive', active);
  } on MissingPluginException {
    // Not an Android build; there is no engine to keep.
  } on PlatformException catch (error) {
    AppLogger.instance.log(
      'Workout state not passed on',
      tag: 'workouts',
      error: error,
    );
  }
}
