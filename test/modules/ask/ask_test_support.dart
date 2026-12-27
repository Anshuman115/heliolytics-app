// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_view.dart';
import 'package:heliolytics/modules/live_glance/bindings/live_glance_binding.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../support/ai_chats.dart';
import '../../support/ai_settings.dart';
import '../live_glance/live_glance_test_support.dart'
    show registerLiveGlanceServices;

mixin _Lifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockAsk extends Mock with _Lifecycle implements AskService {}

class MockAiSettings extends Mock
    with _Lifecycle
    implements AiSettingsService {}

class MockDaily extends Mock with _Lifecycle implements DailyMetricsService {}

class MockSleep extends Mock with _Lifecycle implements SleepService {}

class MockActivities extends Mock
    with _Lifecycle
    implements ActivitiesService {}

final DioException noNetwork = DioException.connectionError(
  requestOptions: RequestOptions(),
  reason: 'no network',
);

ApiException refusal(int status, String code) => ApiException.forResponse(
  path: '/',
  response: Response<dynamic>(
    requestOptions: RequestOptions(),
    statusCode: status,
    data: {
      'error': {'code': code},
    },
  ),
);

/// The Ask controller over a scripted server. Each time an answer is followed
/// a new stream lands in [lives].
class AskFixture {
  AskFixture({AiSettings? settings, this.settingsError}) {
    when(() => ai.settings).thenReturn(current);
    when(ai.refreshSettings).thenAnswer((_) async {
      await null;
      if (settingsError case final error?) throw error;
      return current.value = this.settings;
    });
    this.settings = settings ?? aiConfigured();
    when(() => service.answer(any())).thenAnswer((_) {
      final live = StreamController<AnswerEvent>();
      lives.add(live);
      return live.stream;
    });
    when(() => service.ask(any(), chatId: any(named: 'chatId'))).thenAnswer((
      _,
    ) async {
      asked++;
      return AiAsked(chatId: 'c1', questionId: 'q$asked', answerId: 'a$asked');
    });
    when(() => service.stop(any())).thenAnswer((_) async {});
    when(() => service.retry(any())).thenAnswer(
      (call) async => AiAsked(
        chatId: 'c1',
        questionId: 'q',
        answerId: call.positionalArguments.single as String,
      ),
    );
    when(service.chats).thenAnswer(
      (_) async => [
        AiChatSummary(id: 'c1', title: 'First chat', updatedAt: aiAskedAt),
        AiChatSummary(id: 'c2', title: 'Second chat', updatedAt: aiAskedAt),
      ],
    );
    when(() => daily.fetchDay(any())).thenAnswer((_) async => null);
    when(
      () => sleep.fetchScore(any()),
    ).thenAnswer((_) async => throw noNetwork);
    when(
      () => activities.fetchRange(any(), any()),
    ).thenAnswer((_) async => const []);
    when(() => service.deleteChat(any())).thenAnswer((_) async {});
    when(service.deleteAll).thenAnswer((_) async {});
  }

  final service = MockAsk();
  final ai = MockAiSettings();
  final daily = MockDaily();
  final sleep = MockSleep();
  final activities = MockActivities();

  /// 27 December 2026, 12:00 IST.
  DateTime now = DateTime.utc(2026, 12, 27, 6, 30);
  final Rxn<AiSettings> current = Rxn<AiSettings>();
  final regained = StreamController<List<ConnectivityResult>>.broadcast();
  late final connectivity = ConnectivityState(changes: regained.stream);
  final List<StreamController<AnswerEvent>> lives = [];
  late AiSettings settings;
  Object? settingsError;
  int asked = 0;

  late final AskController controller = AskController(
    ask: service,
    settings: ai,
    connectivity: connectivity,
    daily: daily,
    sleep: sleep,
    activities: activities,
    dayKey: TodayDayKeyService(now: () => now),
    now: () => now,
  );

  /// The answer being followed now.
  StreamController<AnswerEvent> get live => lives.last;

  void serveChat(String id, List<AiMessage> messages) => when(
    () => service.chat(id),
  ).thenAnswer((_) async => AiChat(id: id, title: 'Chat', messages: messages));
}

/// Any other route, as a page that shows its own name.
final List<GetPage<void>> otherPages = [
  for (final path in ['/:a', '/:a/:b', '/:a/:b/:c'])
    GetPage<void>(
      name: path,
      page: () => Scaffold(body: Text('page ${Get.currentRoute}')),
    ),
];

/// The Ask page over [fixture], as the shell shows it.
Future<void> pumpAsk(
  WidgetTester tester,
  AskFixture fixture, {
  Size size = const Size(360, 780),
  double textScale = 1,
  TdMode mode = TdMode.light,
  Key? boundary,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (!Get.isRegistered<ShellNavController>()) {
    registerLiveGlanceServices();
    LiveGlanceBinding().dependencies();
    Get.put(ShellNavController());
  }
  if (!Get.isRegistered<AskController>()) Get.put(fixture.controller);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(mode, TdDayState.on),
        initialRoute: Routes.home,
        getPages: [
          GetPage<void>(
            name: Routes.home,
            page: () => Builder(
              builder: (context) => Scaffold(
                backgroundColor: TdColors.of(mode, TdDayState.on).bg,
                body: const AskView(),
              ),
            ),
          ),
          ...otherPages,
        ],
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}
