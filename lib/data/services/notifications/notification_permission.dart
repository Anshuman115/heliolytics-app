import 'package:permission_handler/permission_handler.dart';

/// What the phone says about showing notifications, for the screens that
/// draw a reminder.
abstract interface class NotificationPermission {
  Future<bool> isGranted();

  /// Shows the OS dialog when the phone still allows it, else the app's
  /// settings page.
  Future<void> request();
}

class PlatformNotificationPermission implements NotificationPermission {
  const PlatformNotificationPermission();

  @override
  Future<bool> isGranted() => Permission.notification.status.isGranted;

  @override
  Future<void> request() async {
    final status = await Permission.notification.request();
    if (status.isPermanentlyDenied) await openAppSettings();
  }
}
