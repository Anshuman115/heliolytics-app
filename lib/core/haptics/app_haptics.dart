import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/logging/app_logger.dart';

/// The app's phone vibrations. Each call returns at once and never fails its
/// caller. The phone's own touch feedback setting decides whether it is felt,
/// and nothing plays unless the app is on screen.
abstract final class AppHaptics {
  /// A choice changed.
  static void selection() => _play(HapticFeedback.selectionClick);

  /// A paused workout goes on, or the live heart rate settled in a new zone.
  static void light() => _play(HapticFeedback.lightImpact);

  /// A workout started or paused.
  static void action() => _play(HapticFeedback.mediumImpact);

  /// A workout ended or a strap paired.
  static void success() => _play(HapticFeedback.successNotification);

  /// A sync the user asked for failed.
  static void failure() => _play(HapticFeedback.errorNotification);

  /// True while the app is on screen and takes touches.
  static bool get inForeground {
    try {
      return WidgetsBinding.instance.lifecycleState ==
          AppLifecycleState.resumed;
    } on Error {
      // No Flutter binding: a background isolate or a plain Dart test.
      return false;
    }
  }

  static void _play(Future<void> Function() pulse) {
    if (inForeground) unawaited(_send(pulse));
  }

  static Future<void> _send(Future<void> Function() pulse) async {
    try {
      await pulse();
    } on PlatformException catch (error) {
      AppLogger.instance.log('Vibration failed', tag: 'haptics', error: error);
    }
  }
}
