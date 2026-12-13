import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/bluetooth_controller.dart';

class BluetoothBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<BluetoothController>(
      () => BluetoothController(band: Get.find<BandSessionService>()),
    );
  }
}
