import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/lifecycle/app_lifecycle_scope.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/notifications/phone_reminders_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

import '../../support/getx_test_helpers.dart';
import '../../modules/updates/updates_test_support.dart';

class _MockBand extends Mock implements BandSessionService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockAlerts extends Mock implements BandAlertsService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockBackgroundLink extends Mock implements StrapBackgroundLinkService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockSync extends Mock implements SyncOrchestratorService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockReminders extends Mock implements PhoneRemindersService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

void main() {
  tearDown(resetGetx);

  testWidgets('resuming after midnight moves today to the new IST day', (
    tester,
  ) async {
    final band = _MockBand();
    when(band.onAppResumed).thenAnswer((_) async {});
    when(band.onAppPaused).thenAnswer((_) async {});
    final alerts = _MockAlerts();
    when(alerts.onAppResumed).thenAnswer((_) async {});
    var now = DateTime.utc(2026, 12, 11, 18);
    final day = TodayDayKeyService(now: () => now);
    final sync = _MockSync();
    when(sync.scheduleAutoConnect).thenAnswer((_) async {});
    Get.put<BandSessionService>(band);
    final backgroundLink = _MockBackgroundLink();
    when(backgroundLink.refresh).thenAnswer((_) async {});
    Get.put<BandAlertsService>(alerts);
    Get.put<StrapBackgroundLinkService>(backgroundLink);
    Get.put<SyncOrchestratorService>(sync);
    Get.put<TodayDayKeyService>(day);
    final reminders = _MockReminders();
    when(reminders.sync).thenAnswer((_) async {});
    Get.put<PhoneRemindersService>(reminders);
    addTearDown(day.onClose);
    Get.put<ReleaseService>(FakeReleases());
    await tester.pumpWidget(const AppLifecycleScope(child: SizedBox()));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime.utc(2026, 12, 11, 19);
    expect(day.today.value, '2026-12-11');
    verifyNever(sync.scheduleAutoConnect);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    expect(day.today.value, '2026-12-12');
    verify(sync.scheduleAutoConnect).called(1);
    verify(reminders.sync).called(1);
    // An association removed in Android settings shows on return.
    verify(backgroundLink.refresh).called(1);
  });
}
