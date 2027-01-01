import 'package:app_settings/app_settings.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Opens screens of the phone's own settings app.
class PhoneSettingsService extends GetxService {
  static const _channel = MethodChannel('com.heliolytics/phone');

  /// The phone's make and model, or null when the platform does not say.
  Future<String?> model() => _ask('model');

  /// The Android version, such as `15`, or null when the platform does not say.
  Future<String?> androidVersion() => _ask('androidVersion');

  Future<String?> _ask(String method) async {
    try {
      return await _channel.invokeMethod<String>(method);
    } on MissingPluginException {
      return null;
    }
  }

  /// The battery optimisation screen, where the user lets the app keep its
  /// strap link while closed.
  Future<void> openBatteryOptimisation() =>
      AppSettings.openAppSettings(type: AppSettingsType.batteryOptimization);
}
