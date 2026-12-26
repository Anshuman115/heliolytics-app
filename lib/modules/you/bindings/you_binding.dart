import 'package:get/get.dart';

import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';

/// Registers the You controller over the services from main.dart.
class YouBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<YouController>(
      () => YouController(
        dayKey: Get.find<TodayDayKeyService>(),
        profile: Get.find<ProfileService>(),
        metrics: Get.find<DailyMetricsService>(),
        normal: Get.find<YourNormalService>(),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        bandAlerts: Get.find<BandAlertsService>(),
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
        server: Get.find<ServerConnection>(),
        releases: Get.find<ReleaseService>(),
        ai: Get.find<AiSettingsService>(),
      ),
    );
  }
}
