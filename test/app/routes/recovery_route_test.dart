// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/recovery/controllers/recovery_controller.dart';
import 'package:heliolytics/app/modules/recovery/views/recovery_view.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';

/// The service as GetX sees it: a real GetxService (Get runs its lifecycle),
/// with the network read stubbed out.
class _StubDailyMetricsService extends DailyMetricsService {
  _StubDailyMetricsService() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> fetched = [];

  @override
  Future<DayMetric?> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return null;
  }
}

/// The notes route as GetX sees it, with the fetch stubbed out.
class _StubNotesService extends NotesService {
  _StubNotesService() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> fetched = [];

  @override
  Future<DayNotes> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return DayNotes(dayKey: dayKey);
  }
}

class _MemoryStore implements AuthKeyStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late _StubDailyMetricsService metrics;
  late _StubNotesService notes;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
    metrics = _StubDailyMetricsService();
    Get.put<DailyMetricsService>(metrics);
    notes = _StubNotesService();
    Get.put<NotesService>(notes);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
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
