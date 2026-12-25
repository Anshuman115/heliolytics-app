import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/notifications/phone_reminders_service.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_service.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/strap_state_cleaner.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

class MockBatteryReminder extends Mock implements StrapBatteryReminderService {}

class MockDetection extends Mock implements StrapDetectionService {}

class MockOffBody extends Mock implements StrapOffBodyService {}

class MockHealthEvents extends Mock implements StrapHealthEventService {}

class MockReminders extends Mock implements PhoneRemindersService {}

class MockBackgroundLink extends Mock implements StrapBackgroundLinkService {}

/// A cleaner over [auth] and [settings] with mocked battery and wear services.
StrapStateCleaner cleanerFor(
  AuthKeyStorage auth,
  SettingsStore settings, {
  StrapBatteryReminderService? battery,
  StrapOffBodyService? offBody,
  StrapHealthEventService? healthEvents,
  StrapBackgroundLinkService? backgroundLink,
}) {
  final l = MockBackgroundLink();
  when(l.forget).thenAnswer((_) async {});
  final b = battery ?? (MockBatteryReminder()..stubClear());
  final o = offBody ?? (MockOffBody()..stubForget());
  final d = MockDetection();
  when(d.forgetStrap).thenAnswer((_) async {});
  final h = MockHealthEvents();
  when(() => h.forgetStrap(any())).thenAnswer((_) async {});
  final r = MockReminders();
  when(r.forgetStrap).thenAnswer((_) async {});
  return StrapStateCleaner(
    auth: auth,
    kinds: SyncKindsStorage(settings),
    clocks: SyncClocksStorage(settings),
    battery: () => b,
    offBody: () => o,
    detection: () => d,
    healthEvents: () => healthEvents ?? h,
    reminders: () => r,
    backgroundLink: () => backgroundLink ?? l,
  );
}

extension on MockBatteryReminder {
  void stubClear() => when(() => clearFor(any())).thenAnswer((_) async {});
}

extension on MockOffBody {
  void stubForget() => when(() => forgetStrap(any())).thenAnswer((_) async {});
}
