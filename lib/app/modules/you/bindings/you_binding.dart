import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';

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
        notes: Get.find<NotesService>(),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        bandAlerts: Get.find<BandAlertsService>(),
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
    );
  }
}
