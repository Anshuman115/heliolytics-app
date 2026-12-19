import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/data/services/notifications/wind_down_delivery_service.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';

import '../../../../support/memory_settings.dart';
import '../sleep_plan_test_support.dart'
    show MockWindDownDeliveryService, windDownDeliveryMock;

/// The day every wind down frame runs on: a Friday, so today's wake is the
/// weekday 06:30 the OpenPencil frames draw.
const String windDownToday = '2026-12-04';

class MockSleepService extends Mock implements SleepService {}

class MockNotesService extends Mock implements NotesService {}

class MockNotificationPermission extends Mock
    implements NotificationPermission {}

class MockBandSessionService extends Mock implements BandSessionService {}

class MockVibrationPatternService extends Mock
    implements VibrationPatternService {}

/// The plan all six frames count back from: lights out 22:45 and a 45 minute
/// lead put the buzz at 22:00.
SleepPlan windDownPlan() => const SleepPlan(
  sleepNeedMin: 450,
  wakeWeekday: '06:30',
  wakeWeekend: '08:00',
  daysMask: '1111100',
  windDownLeadMin: 45,
  bedtime: '22:45',
);

/// Gives a mocked GetX service the lifecycle callbacks `Get.deleteAll` reads.
void _stubLifecycle(GetLifeCycleBase service) {
  when(
    () => service.onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => service.onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}

/// The plan and services behind one Wind-down reminder frame.
class WindDownFixture {
  WindDownFixture._({
    this.enabled = false,
    this.granted = true,
    this.link = BandLinkState.connected,
    this.patternChosen = false,
    this.saved = false,
  });

  factory WindDownFixture.off() => WindDownFixture._();

  factory WindDownFixture.on() => WindDownFixture._(enabled: true);

  factory WindDownFixture.patternChosen() =>
      WindDownFixture._(enabled: true, patternChosen: true);

  factory WindDownFixture.blocked() =>
      WindDownFixture._(enabled: true, granted: false);

  factory WindDownFixture.disconnected() =>
      WindDownFixture._(enabled: true, link: BandLinkState.disconnected);

  factory WindDownFixture.saved() =>
      WindDownFixture._(enabled: true, saved: true);

  final bool enabled;
  final bool granted;
  final BandLinkState link;
  final bool patternChosen;
  final bool saved;

  final MockSleepService sleep = MockSleepService();
  final MockNotesService notes = MockNotesService();
  final MockWindDownDeliveryService delivery = windDownDeliveryMock();
  final MockNotificationPermission notifications = MockNotificationPermission();
  final MockBandSessionService band = MockBandSessionService();
  final Rx<BandSessionSnapshot> snapshot = const BandSessionSnapshot(
    linkState: BandLinkState.connected,
  ).obs;
  late final SettingsStore store = testSettings;

  /// Registers the services the route's binding reads, without a controller.
  WindDownReminderStorage registerServices() {
    // The in-memory store takes a write at once; only its disk copy is async.
    unawaited(store.set(WindDownReminderStorage.storageKey, enabled));
    unawaited(
      store.set(
        WindDownReminderStorage.patternKey,
        WindDownPattern.twoShort.wireName,
      ),
    );
    final settings = WindDownReminderStorage(store);

    when(() => sleep.fetchPlan()).thenAnswer((_) async => windDownPlan());
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => const DayNotes(dayKey: windDownToday));
    when(() => notifications.isGranted()).thenAnswer((_) async => granted);
    when(() => notifications.request()).thenAnswer((_) async {});
    snapshot.value = BandSessionSnapshot(linkState: link);
    when(() => band.snapshot).thenAnswer((_) => snapshot);

    _stubLifecycle(sleep);
    _stubLifecycle(notes);
    _stubLifecycle(band);
    Get.put<SleepService>(sleep);
    Get.put<NotesService>(notes);
    Get.put<NotificationPermission>(notifications);
    Get.put<BandSessionService>(band);
    Get.put<WindDownReminderStorage>(settings);
    Get.put<WindDownDeliveryService>(delivery);
    return settings;
  }

  WindDownReminderController put() {
    final settings = registerServices();

    final controller = WindDownReminderController(
      sleep: sleep,
      notes: notes,
      settings: settings,
      notifications: notifications,
      band: band,
      patterns: MockVibrationPatternService(),
      delivery: delivery,
      today: () => windDownToday,
    );
    Get.put(controller);
    if (patternChosen) controller.openPatternSheet();
    if (saved) controller.saved.value = true;
    return controller;
  }
}
