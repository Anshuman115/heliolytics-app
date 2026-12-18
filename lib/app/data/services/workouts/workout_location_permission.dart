import 'package:permission_handler/permission_handler.dart';

/// The one place the phone checks and asks for the location permission the
/// Ready and Live · distance screens and the GPS source share.
abstract interface class WorkoutLocationPermission {
  Future<bool> isAllowed();

  Future<bool> request();
}

class PlatformWorkoutLocationPermission implements WorkoutLocationPermission {
  const PlatformWorkoutLocationPermission();

  @override
  Future<bool> isAllowed() async {
    final status = await Permission.locationWhenInUse.status;
    return status.isGranted || status.isLimited;
  }

  @override
  Future<bool> request() async {
    final status = await Permission.locationWhenInUse.request();
    return status.isGranted || status.isLimited;
  }
}
