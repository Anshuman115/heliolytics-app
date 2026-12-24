// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';
import 'package:heliolytics/modules/recovery/views/recovery_view.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../modules/setup/support/setup_test_services.dart';
import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';
import '../support/test_server.dart';

/// The service as GetX sees it: a real GetxService (Get runs its lifecycle),
/// with the network read stubbed out.
class _StubDailyMetricsService extends DailyMetricsService {
  _StubDailyMetricsService() : super(testServer());

  final List<String> fetched = [];

  @override
  Future<DayMetric?> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return null;
  }
}

/// The notes route as GetX sees it, with the fetch stubbed out.
class _StubNotesService extends NotesService {
  _StubNotesService() : super(testServer());

  final List<String> fetched = [];

  @override
  Future<DayNotes> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return DayNotes(dayKey: dayKey);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _StubDailyMetricsService metrics;
  late _StubNotesService notes;

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
    metrics = _StubDailyMetricsService();
    Get.put<DailyMetricsService>(metrics);
    notes = _StubNotesService();
    Get.put<NotesService>(notes);
    Get.lazyPut<SyncOrchestratorService>(MockSyncOrchestratorService.new);
  });

  tearDown(() {
    resetGetx();
  });

  testWidgets('the recovery route opens the page for the day in the path', (
    tester,
  ) async {
    final recovery = AppPages.pages.firstWhere(
      (page) => page.name == Routes.recoveryPattern,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          recovery,
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.recovery('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(RecoveryView), findsOneWidget);
    final controller = Get.find<RecoveryController>();
    expect(controller.dayKey, '2026-11-30');
    expect(controller.state, RecoveryState.nothingStored);
    expect(metrics.fetched, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);
  });
}
