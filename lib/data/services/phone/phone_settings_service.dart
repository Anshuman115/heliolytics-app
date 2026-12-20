import 'package:app_settings/app_settings.dart';
import 'package:get/get.dart';

/// Opens screens of the phone's own settings app.
class PhoneSettingsService extends GetxService {
  /// The battery optimisation screen, where the user lets the app keep its
  /// strap link while closed.
  Future<void> openBatteryOptimisation() =>
      AppSettings.openAppSettings(type: AppSettingsType.batteryOptimization);
}
