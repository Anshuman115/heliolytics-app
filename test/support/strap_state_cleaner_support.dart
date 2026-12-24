import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/strap_state_cleaner.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

class MockBatteryReminder extends Mock implements StrapBatteryReminderService {}

class MockDetection extends Mock implements StrapDetectionService {}

class MockOffBody extends Mock implements StrapOffBodyService {}

/// A cleaner over [auth] and [settings] with mocked battery and wear services.
StrapStateCleaner cleanerFor(
  AuthKeyStorage auth,
  SettingsStore settings, {
  StrapBatteryReminderService? battery,
  StrapOffBodyService? offBody,
}) {
  final b = battery ?? (MockBatteryReminder()..stubClear());
  final o = offBody ?? (MockOffBody()..stubForget());
  final d = MockDetection();
  when(d.forgetStrap).thenAnswer((_) async {});
  return StrapStateCleaner(
    auth: auth,
    kinds: SyncKindsStorage(settings),
    clocks: SyncClocksStorage(settings),
    battery: () => b,
    offBody: () => o,
    detection: () => d,
  );
}

extension on MockBatteryReminder {
  void stubClear() => when(() => clearFor(any())).thenAnswer((_) async {});
}

extension on MockOffBody {
  void stubForget() => when(() => forgetStrap(any())).thenAnswer((_) async {});
}
