import 'package:permission_handler/permission_handler.dart';

/// What the phone says about the Nearby devices permission.
enum SetupPermissionStatus {
  /// Both scan and connect are allowed.
  granted,

  /// Not granted yet; the OS dialog can still be shown.
  askable,

  /// Refused for good; only the system settings can change it.
  blocked,
}

/// The phone's Nearby devices permission, for the setup permission step.
abstract interface class SetupPermissions {
  Future<SetupPermissionStatus> nearbyStatus();

  /// Shows the OS dialog when the phone still allows it.
  Future<void> requestNearby();

  Future<void> openSettings();
}

class PlatformSetupPermissions implements SetupPermissions {
  const PlatformSetupPermissions();

  @override
  Future<SetupPermissionStatus> nearbyStatus() async {
    final scan = await Permission.bluetoothScan.status;
    final connect = await Permission.bluetoothConnect.status;
    if (scan.isGranted && connect.isGranted) {
      return SetupPermissionStatus.granted;
    }
    if (scan.isPermanentlyDenied ||
        connect.isPermanentlyDenied ||
        scan.isRestricted ||
        connect.isRestricted) {
      return SetupPermissionStatus.blocked;
    }
    return SetupPermissionStatus.askable;
  }

  @override
  Future<void> requestNearby() async {
    await [Permission.bluetoothScan, Permission.bluetoothConnect].request();
  }

  @override
  Future<void> openSettings() => openAppSettings();
}
