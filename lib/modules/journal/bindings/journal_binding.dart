import 'package:get/get.dart';

import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';
import 'package:heliolytics/modules/journal/controllers/journal_controller.dart';

class JournalBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<JournalController>(
      () => JournalController(
        service: Get.find<JournalService>(),
        drafts: Get.find<JournalDraftStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        today: Get.find<TodayDayKeyService>().today,
      ),
    );
  }
}
