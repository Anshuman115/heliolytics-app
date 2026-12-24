import 'package:get/get.dart';

import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';

/// A link can be the first visit. Seed the first read with its selection
/// instead of fetching Recovery first and immediately discarding it.
class TrendsBinding extends Bindings {
  static const tag = 'trends-tab';

  String? _metric;
  String? _day;
  TrendPeriod? _period;

  @override
  void dependencies() {
    Get.lazyPut<TrendsController>(
      () => TrendsController(
        Get.find<TrendsService>(),
        normal: Get.find<YourNormalService>(),
        notes: Get.find<NotesService>(),
        dayKeys: Get.find<TodayDayKeyService>(),
        sync: Get.find<SyncOrchestratorService>(),
        connectivity: Get.find<ConnectivityState>(),
        initialMetric: _metric,
        initialDay: _day,
        initialPeriod: _period,
      ),
      tag: tag,
    );
  }

  Future<void> open({String? metric, String? dayKey, TrendPeriod? period}) async {
    if (Get.isPrepared<TrendsController>(tag: tag)) {
      _metric = metric;
      _day = dayKey;
      _period = period;
      Get.find<TrendsController>(tag: tag);
      return;
    }
    await Get.find<TrendsController>(tag: tag).openLink(
      metricId: metric,
      dayKey: dayKey,
      requestedPeriod: period,
    );
  }
}
