import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/briefs.dart';
import 'package:heliolytics/data/services/ai/briefs_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/today/controllers/today_briefs_controller.dart';

class _MockBriefs extends Mock implements BriefsService {}

const _today = '2026-11-30';
const _tomorrow = '2026-12-01';

Briefs _written(String dayKey, String text) => Briefs(
  dayKey: dayKey,
  morning: Brief(text: text),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MockBriefs service;
  late RxString today;
  late Rx<SyncRunSnapshot> run;
  late TodayBriefsController briefs;
  late List<String> asked;
  late Future<Briefs> Function(String dayKey) answer;

  setUp(() {
    service = _MockBriefs();
    today = _today.obs;
    run = Rx(const SyncRunSnapshot());
    asked = [];
    when(() => service.fetchDay(any())).thenAnswer((invocation) {
      final dayKey = invocation.positionalArguments.single as String;
      asked.add(dayKey);
      return answer(dayKey);
    });
    briefs = TodayBriefsController(
      service: service,
      connectivity: ConnectivityState(),
      today: today,
      syncRun: run,
    );
  });

  test('asks again after 5, 10 and 20 seconds, then stops', () {
    fakeAsync((async) {
      answer = (day) async => Briefs(dayKey: day, writing: true);
      briefs.onInit();
      async.flushMicrotasks();
      expect(asked, hasLength(1));
      expect(briefs.writingMorning, isTrue);

      async.elapse(const Duration(seconds: 5));
      expect(asked, hasLength(2));
      async.elapse(const Duration(seconds: 9));
      expect(asked, hasLength(2));
      async.elapse(const Duration(seconds: 1));
      expect(asked, hasLength(3));
      async.elapse(const Duration(seconds: 20));
      expect(asked, hasLength(4));
      expect(briefs.writingMorning, isFalse);
      async.elapse(const Duration(hours: 1));
      expect(asked, hasLength(4));
      briefs.onClose();
    });
  });

  test('stops asking once the brief is there', () {
    fakeAsync((async) {
      answer = (day) async => asked.length == 1
          ? Briefs(dayKey: day, writing: true)
          : _written(day, 'Slept well.');
      briefs.onInit();
      async.elapse(const Duration(minutes: 5));

      expect(asked, hasLength(2));
      expect(briefs.morning, 'Slept well.');
      briefs.onClose();
    });
  });

  test('asks no more after the page is gone', () {
    fakeAsync((async) {
      answer = (day) async => Briefs(dayKey: day, writing: true);
      briefs.onInit();
      async.flushMicrotasks();
      briefs.onClose();
      async.elapse(const Duration(minutes: 5));

      expect(asked, hasLength(1));
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a reply for yesterday is ignored after the day changed', () async {
    final slow = Completer<Briefs>();
    answer = (day) =>
        day == _today ? slow.future : Future.value(Briefs(dayKey: day));
    briefs.onInit();
    today.value = _tomorrow;
    await pumpEventQueue();
    slow.complete(_written(_today, 'Old.'));
    await pumpEventQueue();

    expect(asked, [_today, _tomorrow]);
    expect(briefs.morning, isNull);
    briefs.onClose();
  });

  test('a new day drops the brief before the new one is read', () async {
    answer = (day) => day == _today
        ? Future.value(_written(day, 'Slept well.'))
        : Completer<Briefs>().future;
    briefs.onInit();
    await pumpEventQueue();
    expect(briefs.morning, 'Slept well.');

    today.value = _tomorrow;
    await pumpEventQueue();
    expect(briefs.morning, isNull);
    briefs.onClose();
  });

  test('an old server and a failed read leave nothing', () async {
    for (final status in [404, 500]) {
      answer = (_) => Future.error(
        ApiException(
          type: status == 404
              ? ApiFailureType.notFound
              : ApiFailureType.serverError,
          path: '/api/briefs',
          statusCode: status,
        ),
      );
      briefs.load();
      await pumpEventQueue();
      expect(briefs.morning, isNull);
      expect(briefs.week, isNull);
      expect(briefs.writingMorning, isFalse);
    }
  });

  test('a finished sync reads the brief of the new night', () async {
    answer = (day) async => Briefs(dayKey: day);
    briefs.onInit();
    await pumpEventQueue();

    run.value = const SyncRunSnapshot(outcome: SyncAccepted());
    await pumpEventQueue();

    expect(asked, hasLength(2));
    briefs.onClose();
  });
}
