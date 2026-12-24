import 'package:geolocator/geolocator.dart';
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

  /// True when the app may use location and the phone's Location is on.
  Future<bool> isUsable() async =>
      await Geolocator.isLocationServiceEnabled() && await isAllowed();

  /// What the user's Turn on does: opens the phone's Location settings while
  /// Location is off, else asks for the permission and opens the app's
  /// settings when it was refused for good. True when usable now; the pages
  /// check again when the user comes back.
  Future<bool> turnOn() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
      return false;
    }
    final status = await Permission.locationWhenInUse.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    return status.isGranted || status.isLimited;
  }
}
