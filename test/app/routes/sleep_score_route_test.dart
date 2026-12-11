// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/modules/sleep_score/bindings/sleep_score_binding.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_view.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../modules/sleep_plan/sleep_plan_test_support.dart';
import '../../support/getx_test_helpers.dart';

const String _dayKey = '2026-11-30';

const SleepScore _score = SleepScore(
  dayKey: _dayKey,
  score: 86,
  band: ReadinessBand.good,
  factors: [
    SleepScoreFactor(
      key: 'asleep',
      label: 'Time asleep',
      value: 466,
      unit: 'min',
      need: 450,
      rating: SleepFactorRating.helping,
    ),
  ],
);

class _StubSleep extends SleepService {
  _StubSleep() : super(ApiConfigStorage(MemoryKeyStore()));

  final List<String> scored = [];

  @override
  Future<SleepScore> fetchScore(String dayKey) async {
    scored.add(dayKey);
    return _score;
  }

  @override
  Future<SleepDay?> fetchDay(String dayKey) async => null;
}

class _StubNotes extends NotesService {
  _StubNotes() : super(ApiConfigStorage(MemoryKeyStore()));

  @override
  Future<DayNotes> fetchDay(String dayKey) async => DayNotes(dayKey: dayKey);
}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [onboardingProvider.overrideWith(_Onboarded.new)],
    );
    Get.put(SetupStateService(container), permanent: true);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  test('the sleep score route carries the night in the path', () {
    expect(Routes.sleepScore, '/sleep/score/:dayKey');
    expect(Routes.sleepScoreFor('2026-11-30'), '/sleep/score/2026-11-30');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepScore,
    );
    expect(page.binding, isA<SleepScoreBinding>());
    expect(page.page(), isA<SleepScoreView>());
    expect(page.opaque, isTrue);
  });

  testWidgets('the route opens the night named in the path', (tester) async {
    final sleep = _StubSleep();
    Get.put<SleepService>(sleep);
    Get.put<NotesService>(_StubNotes());

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          AppPages.pages.firstWhere((page) => page.name == Routes.sleepScore),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.sleepScoreFor(_dayKey));
    await tester.pumpAndSettle();

    expect(find.byType(SleepScoreView), findsOneWidget);
    expect(find.text('Sleep score'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(sleep.scored, [_dayKey]);
  });
}
