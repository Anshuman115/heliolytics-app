import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart'
    hide ServiceStatus;

import 'package:heliolytics/data/services/workouts/workout_location_permission.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';

/// Where the phone's GPS fixes come from.
abstract interface class WorkoutPositionSource {
  /// True when the app may use location. The pages ask for it, with the
  /// reason, before Android's prompt.
  Future<bool> hasPermission();

  Stream<WorkoutPosition> positions();

  /// Fires when the phone's Location is turned on.
  Stream<void> turnedOn();

  Future<void> stop();
}

/// Where the phone's step count comes from.
abstract interface class WorkoutStepSource {
  Future<bool> ensurePermission();

  /// Cumulative device steps since boot.
  Stream<int> steps();

  Future<void> stop();
}

/// GPS fixes through `geolocator`, kept alive with the screen off by its
/// Android foreground service.
class GeolocatorWorkoutPositionSource implements WorkoutPositionSource {
  GeolocatorWorkoutPositionSource({
    WorkoutLocationPermission? permission,
    Stream<WorkoutPosition> Function()? stream,
  }) : _permission =
           permission ?? const PlatformWorkoutLocationPermission(),
       _stream = stream;

  final WorkoutLocationPermission _permission;
  final Stream<WorkoutPosition> Function()? _stream;

  @override
  Future<bool> hasPermission() => _permission.isAllowed();

  @override
  Stream<void> turnedOn() => Geolocator.getServiceStatusStream().where(
    (status) => status == ServiceStatus.enabled,
  );

  @override
  Stream<WorkoutPosition> positions() {
    final custom = _stream;
    if (custom != null) return custom();
    final settings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            // Google's client refuses to start while Google Location Accuracy
            // is off, even though the phone's GPS works.
            forceLocationManager: true,
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
            intervalDuration: const Duration(seconds: 1),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Heliolytics',
              notificationText: 'Recording your workout route',
              notificationChannelName: 'Workout location',
              notificationIcon: AndroidResource(
                name: 'ic_stat_heliolytics',
                defType: 'drawable',
              ),
              enableWakeLock: true,
              setOngoing: true,
            ),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
          );
    return Geolocator.getPositionStream(locationSettings: settings).map(
      (position) => WorkoutPosition(
        at: position.timestamp.toUtc(),
        lat: position.latitude,
        lng: position.longitude,
        accuracyM: position.accuracy,
      ),
    );
  }

  @override
  Future<void> stop() async {}
}

/// Step counts through `pedometer`.
class PedometerWorkoutStepSource implements WorkoutStepSource {
  PedometerWorkoutStepSource({Stream<int> Function()? stream})
    : _stream = stream;

  final Stream<int> Function()? _stream;

  @override
  Future<bool> ensurePermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    final status = await Permission.activityRecognition.status;
    if (status.isGranted) return true;
    final result = await Permission.activityRecognition.request();
    return result.isGranted;
  }

  @override
  Stream<int> steps() {
    final custom = _stream;
    if (custom != null) return custom();
    return Pedometer.stepCountStream.map((event) => event.steps);
  }

  @override
  Future<void> stop() async {}
}
