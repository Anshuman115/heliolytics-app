import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/trends/bindings/trends_binding.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';

import '../../../support/getx_test_helpers.dart';

mixin _Lifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _Trends extends Mock with _Lifecycle implements TrendsService {}

class _Normal extends Mock with _Lifecycle implements YourNormalService {}

class _Notes extends Mock with _Lifecycle implements NotesService {}

class _Sync extends Mock with _Lifecycle implements SyncOrchestratorService {}

void main() {
  tearDown(resetGetx);

  test('the tab controller knows when the phone is offline', () {
    final sync = _Sync();
    when(() => sync.run).thenReturn(Rx(const SyncRunSnapshot()));
    final connectivity = ConnectivityState()..offline.value = true;
    Get.put<TrendsService>(_Trends());
    Get.put<YourNormalService>(_Normal());
    Get.put<NotesService>(_Notes());
    Get.put<SyncOrchestratorService>(sync);
    Get.put(TodayDayKeyService());
    Get.put(connectivity);

    TrendsBinding().dependencies();

    expect(
      Get.find<TrendsController>(tag: TrendsBinding.tag).connectivityOffline,
      isTrue,
    );
  });
}
