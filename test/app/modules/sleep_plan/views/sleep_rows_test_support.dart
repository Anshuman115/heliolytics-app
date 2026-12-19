import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/morning_summary.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/morning_summary_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wake_buzz_controller.dart';

import '../../../../support/fake_alarm_strap.dart';
import '../../../../support/memory_settings.dart';
import '../sleep_plan_test_support.dart';

/// The day every Wake buzz frame runs on.
const String wakeBuzzToday = '2026-12-04';

/// Gives a mocked GetX service the lifecycle callbacks `Get.deleteAll` reads.
void _stubLifecycle(GetLifeCycleBase service) {
  when(
    () => service.onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => service.onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}

/// The strap's alarms, the phone settings and the strap state behind one
/// Wake buzz frame. The alarm service is the real one, over a strap that
/// emulates the alarm endpoint.
class WakeBuzzFixture {
  WakeBuzzFixture._({
    this.seeds = const [],
    this.link = BandLinkState.connected,
    this.note,
    this.unreadable = false,
    this.smart = true,
    this.pending = false,
  });

  /// One alarm on the strap, 06:30 on weekdays, switched off.
  factory WakeBuzzFixture.off() => WakeBuzzFixture._(
    seeds: const [(hour: 6, minute: 30, mask: 0x1F, flags: 0x00)],
    note: 'plan wake is 06:30',
  );

  /// One alarm on the strap, 06:30 on weekdays, on.
  factory WakeBuzzFixture.on() => WakeBuzzFixture._(
    seeds: const [(hour: 6, minute: 30, mask: 0x1F, flags: 0x04)],
    note: 'tap the strap to stop',
  );

  /// The alarm is on but the strap is not reachable now.
  factory WakeBuzzFixture.strapLost() => WakeBuzzFixture._(
    seeds: const [(hour: 6, minute: 30, mask: 0x1F, flags: 0x04)],
    link: BandLinkState.disconnected,
  );

  /// Three alarms; only the 06:30 and the 08:00 have smart wake.
  factory WakeBuzzFixture.several() => WakeBuzzFixture._(
    seeds: const [
      (hour: 6, minute: 30, mask: 0x1F, flags: 0x05),
      (hour: 7, minute: 15, mask: 0x60, flags: 0x04),
      (hour: 8, minute: 0, mask: 0x7F, flags: 0x01),
    ],
  );

  /// The strap holds no alarm.
  factory WakeBuzzFixture.noAlarms() => WakeBuzzFixture._();

  /// The strap does not answer the list.
  factory WakeBuzzFixture.notRead() => WakeBuzzFixture._(unreadable: true);

  /// The strap cannot do smart wake.
  factory WakeBuzzFixture.noSmartWake() => WakeBuzzFixture._(
    seeds: const [(hour: 6, minute: 30, mask: 0x1F, flags: 0x04)],
    smart: false,
  );

  /// The alarm read never answers.
  factory WakeBuzzFixture.loading() => WakeBuzzFixture._(pending: true);

  final List<({int hour, int minute, int mask, int flags})> seeds;
  final BandLinkState link;
  final String? note;
  final bool unreadable;
  final bool smart;
  final bool pending;

  late final FakeAlarmStrap strap = FakeAlarmStrap(smart: smart);
  final MockNotesService notes = MockNotesService();
  late final AlarmsBand band = AlarmsBand(
    strap,
    BandSessionSnapshot(linkState: link),
  );
  late final StrapAlarmService alarms = StrapAlarmService(
    band: band,
    now: () => DateTime.utc(2026, 12, 4, 1),
    log: (_) {},
  );
  late final SettingsStore store = testSettings;

  /// Puts the services the route's binding reads and returns the storage.
  WakeBuzzStorage registerServices() {
    for (var i = 0; i < seeds.length; i++) {
      final seed = seeds[i];
      strap.put(
        i,
        hour: seed.hour,
        minute: seed.minute,
        mask: seed.mask,
        flags: seed.flags,
      );
    }
    if (unreadable) strap.silentLists = 1000;
    if (pending) strap.gate = Completer<void>();
    final settings = WakeBuzzStorage(store);
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture(note));
    _stubLifecycle(notes);
    Get.put<NotesService>(notes);
    Get.put<BandSessionService>(band);
    Get.put<StrapAlarmService>(alarms);
    Get.put<WakeBuzzStorage>(settings);
    return settings;
  }

  WakeBuzzController put() {
    final settings = registerServices();
    final controller = WakeBuzzController(
      notes: notes,
      settings: settings,
      alarms: alarms,
      band: band,
      today: () => wakeBuzzToday,
    );
    Get.put(controller);
    return controller;
  }
}

MorningSummary _night({
  required String dayKey,
  required String bedActual,
  required String wakeActual,
  required int asleepMin,
  required int bedDeltaMin,
  required int wakeDeltaMin,
  MorningSummaryAlarm? alarm,
}) => MorningSummary(
  dayKey: dayKey,
  plan: const MorningSummaryPlan(
    bed: '22:45',
    wake: '06:30',
    sleepNeedMin: 450,
  ),
  actual: MorningSummaryActual(
    bed: bedActual,
    wake: wakeActual,
    asleepMin: asleepMin,
  ),
  deltas: MorningSummaryDeltas(bedMin: bedDeltaMin, wakeMin: wakeDeltaMin),
  alarm: alarm,
  streak: 3,
);

/// The night, its plan and the last seven results behind one Morning summary
/// frame.
class MorningSummaryFixture {
  MorningSummaryFixture._({
    required this.dayKey,
    this.summary,
    this.nights = const [],
    this.note,
    this.failing = false,
    this.pending = false,
  });

  /// 7h 46m against a 7h 30m need, so the night hit the plan.
  factory MorningSummaryFixture.hit() => MorningSummaryFixture._(
    dayKey: '2026-11-30',
    summary: _night(
      dayKey: '2026-11-30',
      bedActual: '22:58',
      wakeActual: '06:44',
      asleepMin: 466,
      bedDeltaMin: 13,
      wakeDeltaMin: 14,
      alarm: MorningSummaryAlarm(
        firedAt: DateTime.utc(2026, 11, 30, 1, 0),
        skipped: false,
        stoppedAt: DateTime.utc(2026, 11, 30, 1, 14),
        stopTaps: 1,
      ),
    ),
    nights: const [
      SleepPlanNight(dayKey: '2026-11-24', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-25', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-26', result: 'near'),
      SleepPlanNight(dayKey: '2026-11-27', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-28', result: 'miss'),
      SleepPlanNight(dayKey: '2026-11-29', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-30', result: 'hit'),
    ],
    note: 'plan hit',
  );

  /// The night began 2h 03m after the plan and ran 1h 28m short.
  factory MorningSummaryFixture.missed() => MorningSummaryFixture._(
    dayKey: '2026-12-03',
    summary: _night(
      dayKey: '2026-12-03',
      bedActual: '00:48',
      wakeActual: '06:50',
      asleepMin: 362,
      bedDeltaMin: 123,
      wakeDeltaMin: 20,
      alarm: MorningSummaryAlarm(
        firedAt: DateTime.utc(2026, 12, 3, 1, 0),
        skipped: false,
        stoppedAt: DateTime.utc(2026, 12, 3, 1, 20),
        stopTaps: 3,
      ),
    ),
    nights: const [
      SleepPlanNight(dayKey: '2026-11-27', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-28', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-29', result: 'near'),
      SleepPlanNight(dayKey: '2026-11-30', result: 'hit'),
      SleepPlanNight(dayKey: '2026-12-01', result: 'miss'),
      SleepPlanNight(dayKey: '2026-12-02', result: 'hit'),
      SleepPlanNight(dayKey: '2026-12-03', result: 'miss'),
    ],
    note: 'late night',
  );

  /// The user was up 18m before the alarm and 9m short of the need.
  factory MorningSummaryFixture.wokeBeforeAlarm() => MorningSummaryFixture._(
    dayKey: '2026-12-04',
    summary: _night(
      dayKey: '2026-12-04',
      bedActual: '22:51',
      wakeActual: '06:12',
      asleepMin: 441,
      bedDeltaMin: 6,
      wakeDeltaMin: -18,
      alarm: const MorningSummaryAlarm(skipped: false),
    ),
    nights: const [
      SleepPlanNight(dayKey: '2026-11-28', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-29', result: 'hit'),
      SleepPlanNight(dayKey: '2026-11-30', result: 'near'),
      SleepPlanNight(dayKey: '2026-12-01', result: 'hit'),
      SleepPlanNight(dayKey: '2026-12-02', result: 'miss'),
      SleepPlanNight(dayKey: '2026-12-03', result: 'hit'),
      SleepPlanNight(dayKey: '2026-12-04', result: 'near'),
    ],
    note: 'up early',
  );

  /// The same early wake as the server serves it today: strap alarms are not
  /// built yet, so the summary carries no alarm.
  factory MorningSummaryFixture.noAlarm() => MorningSummaryFixture._(
    dayKey: '2026-12-04',
    summary: _night(
      dayKey: '2026-12-04',
      bedActual: '22:51',
      wakeActual: '06:12',
      asleepMin: 441,
      bedDeltaMin: 6,
      wakeDeltaMin: -18,
    ),
    note: 'up early',
  );

  /// A short night with no late start and no early wake.
  factory MorningSummaryFixture.aLittleShort() => MorningSummaryFixture._(
    dayKey: '2026-12-04',
    summary: _night(
      dayKey: '2026-12-04',
      bedActual: '22:52',
      wakeActual: '06:35',
      asleepMin: 420,
      bedDeltaMin: 7,
      wakeDeltaMin: 5,
    ),
    nights: const [SleepPlanNight(dayKey: '2026-12-04', result: 'near')],
    note: 'a little short',
  );

  /// The night read never answers.
  factory MorningSummaryFixture.loading() =>
      MorningSummaryFixture._(dayKey: '2026-11-30', pending: true);

  /// The night read fails.
  factory MorningSummaryFixture.failed() =>
      MorningSummaryFixture._(dayKey: '2026-11-30', failing: true);

  final String dayKey;
  final MorningSummary? summary;
  final List<SleepPlanNight> nights;
  final String? note;
  final bool failing;
  final bool pending;

  final MockSleepService sleep = MockSleepService();
  final MockNotesService notes = MockNotesService();

  /// The days whose sleep changed, as the sleep service reports them.
  final StreamController<String> changes = StreamController<String>.broadcast();

  /// Puts the services the route's binding reads.
  void registerServices() {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture(note));
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => planFixture(nights: nights));
    if (pending) {
      when(
        () => sleep.fetchMorningSummary(any()),
      ).thenAnswer((_) => Completer<MorningSummary>().future);
    } else if (failing) {
      when(
        () => sleep.fetchMorningSummary(any()),
      ).thenThrow(Exception('summary failed'));
    } else {
      when(
        () => sleep.fetchMorningSummary(any()),
      ).thenAnswer((_) async => summary!);
    }
    when(() => sleep.changes).thenAnswer((_) => changes.stream);
    _stubLifecycle(sleep);
    _stubLifecycle(notes);
    Get.put<SleepService>(sleep);
    Get.put<NotesService>(notes);
  }

  MorningSummaryController put() {
    registerServices();
    final controller = MorningSummaryController(
      dayKey: dayKey,
      sleep: sleep,
      notes: notes,
    );
    Get.put(controller);
    return controller;
  }
}
