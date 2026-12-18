import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';

import '../today_test_support.dart';

class MockNudgesService extends Mock implements NudgesService {}

Nudge nudge(
  String type, {
  String? id,
  int? value,
  String? unit,
  bool? atRest,
  DateTime? at,
}) => Nudge(
  id: id ?? 'ndg_$type',
  type: type,
  at: at ?? istAt(11, 42),
  value: value,
  unit: unit,
  atRest: atRest,
);

Nudges replies(List<Nudge> items) => Nudges(
  unread: items.length,
  counts: NudgeCounts(all: items.length, health: items.length),
  items: items,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockNudgesService nudges;
  late MockNotes notes;

  setUp(() {
    nudges = MockNudgesService();
    notes = MockNotes();
    when(
      () => nudges.fetchHealthDay(any(), allowFixture: false),
    ).thenAnswer((_) async => replies(const []));
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) async => const DayNotes(
        dayKey: todayKey,
        notes: {'today.strap-alert': 'plenty left'},
      ),
    );
  });

  StrapAlertController controller() =>
      StrapAlertController(nudges: nudges, notes: notes, now: fixedNow);

  Future<StrapAlertController> loaded(List<Nudge> items) async {
    when(
      () => nudges.fetchHealthDay(any(), allowFixture: false),
    ).thenAnswer((_) async => replies(items));
    final strap = controller();
    await strap.load();
    return strap;
  }

  test('a high heart rate alert draws the newest alert', () async {
    final strap = await loaded([
      nudge('highHeartRate', value: 128, unit: 'bpm', atRest: true),
    ]);
    expect(strap.status.value, LoadStatus.ready);
    expect(strap.state, StrapAlertState.highHeartRate);
    expect(strap.value, 128);
    expect(strap.unit, 'bpm');
    expect(strap.atRest, isTrue);
    expect(strap.alertCount, 1);
    expect(strap.moreCount, 0);
    expect(strap.note, 'plenty left');
    verify(() => nudges.fetchHealthDay(todayKey, allowFixture: false)).called(1);
  });

  test('a low blood oxygen alert maps spo2Dip', () async {
    final strap = await loaded([
      nudge('spo2Dip', value: 86, unit: '%', atRest: true),
    ]);
    expect(strap.state, StrapAlertState.lowBloodOxygen);
    expect(strap.value, 86);
  });

  test('a high stress alert draws its state', () async {
    final strap = await loaded([nudge('highStress', value: 82)]);
    expect(strap.state, StrapAlertState.highStress);
    expect(strap.value, 82);
    expect(strap.unit, isNull);
  });

  test('an irregular rhythm alert draws its state', () async {
    final strap = await loaded([nudge('irregularRhythm')]);
    expect(strap.state, StrapAlertState.irregularRhythm);
    expect(strap.value, isNull);
  });

  test('no alerts draws none today and keeps the note', () async {
    final strap = await loaded(const []);
    expect(strap.state, StrapAlertState.noneToday);
    expect(strap.alert, isNull);
    expect(strap.alertCount, 0);
    expect(strap.moreCount, 0);
    expect(strap.note, 'plenty left');
  });

  test('further alerts count the +N chip and the sheet title', () async {
    final strap = await loaded([
      nudge('highHeartRate', value: 128, unit: 'bpm', atRest: true),
      nudge('spo2Dip', value: 88, unit: '%', atRest: true),
    ]);
    expect(strap.moreCount, 1);
    expect(strap.alertCount, 2);
    expect(strap.sheetOpen.value, isFalse);
    strap.openSheet();
    expect(strap.state, StrapAlertState.allAlertsSheet);
    strap.closeSheet();
    expect(strap.state, StrapAlertState.highHeartRate);
  });

  test('the sheet does not open on a day without alerts', () async {
    final strap = await loaded(const []);
    strap.openSheet();
    expect(strap.sheetOpen.value, isFalse);
    expect(strap.state, StrapAlertState.noneToday);
  });

  test('a health kind the row does not draw stays in the inbox', () async {
    final strap = await loaded([
      nudge('bodyCheck'),
      nudge('highStress', value: 82),
    ]);
    expect(strap.alertCount, 1);
    expect(strap.state, StrapAlertState.highStress);
  });

  test('a failed read leaves no alerts and logs the failure', () async {
    when(() => nudges.fetchHealthDay(any(), allowFixture: false)).thenAnswer(
      (_) => Future<Nudges>.error(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/nudges',
        ),
      ),
    );
    final strap = controller();
    await strap.load();
    expect(strap.status.value, LoadStatus.failed);
    expect(strap.alerts, isEmpty);
    expect(strap.state, StrapAlertState.noneToday);
    expect(strap.note, 'plenty left');
  });

  test('a route the server does not serve leaves no alerts and is ready', () async {
    when(() => nudges.fetchHealthDay(any(), allowFixture: false)).thenAnswer(
      (_) => Future<Nudges>.error(
        const ApiException(
          type: ApiFailureType.notFound,
          path: '/api/nudges',
        ),
      ),
    );
    final strap = controller();
    await strap.load();
    expect(strap.status.value, LoadStatus.ready);
    expect(strap.alerts, isEmpty);
    expect(strap.state, StrapAlertState.noneToday);
    expect(strap.served.value, isFalse);
    expect(strap.note, 'plenty left');
  });

  test('a failed note read leaves the note null', () async {
    when(() => nudges.fetchHealthDay(any(), allowFixture: false)).thenAnswer(
      (_) async => replies([nudge('highHeartRate', value: 128, unit: 'bpm')]),
    );
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) => Future<DayNotes>.error(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        ),
      ),
    );
    final strap = controller();
    await strap.load();
    expect(strap.state, StrapAlertState.highHeartRate);
    expect(strap.note, isNull);
  });

  test(
    'a day selected while a read is in flight keeps the new reply',
    () async {
      final slow = Completer<Nudges>();
      when(
        () => nudges.fetchHealthDay(any(), allowFixture: false),
      ).thenAnswer((invocation) {
        final day = invocation.positionalArguments.first as String;
        if (day == todayKey) return slow.future;
        return Future.value(
          replies([nudge('highStress', value: 82, at: istAt(9, 5))]),
        );
      });
      final strap = controller();
      final first = strap.load();
      await strap.selectDay(yesterdayKey);
      slow.complete(replies([nudge('highHeartRate', value: 140, unit: 'bpm')]));
      await first;
      expect(strap.dayKey, yesterdayKey);
      expect(strap.state, StrapAlertState.highStress);
      expect(strap.value, 82);
    },
  );
}
