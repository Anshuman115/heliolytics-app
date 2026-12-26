import 'package:get/get.dart';

import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';

/// Registers the AI settings controller over the services from main.dart.
class AiSettingsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AiSettingsController>(
      () => AiSettingsController(
        ai: Get.find<AiSettingsService>(),
        chatGpt: Get.find<ChatGptSignInService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
