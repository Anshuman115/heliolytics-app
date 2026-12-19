import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/app/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/app/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/app/data/services/strap/strap_state_cleaner.dart';

class MockBatteryReminder extends Mock implements StrapBatteryReminderService {}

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
  return StrapStateCleaner(
    auth: auth,
    kinds: SyncKindsStorage(settings),
    clocks: SyncClocksStorage(settings),
    battery: () => b,
    offBody: () => o,
  );
}

extension on MockBatteryReminder {
  void stubClear() => when(() => clearFor(any())).thenAnswer((_) async {});
}

extension on MockOffBody {
  void stubForget() => when(() => forgetStrap(any())).thenAnswer((_) async {});
}
