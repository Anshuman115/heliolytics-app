import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap_off_body/controllers/strap_off_body_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockStrapOffBodyService extends Mock
    with _ServiceLifecycle
    implements StrapOffBodyService {}

class MockNotificationPermission extends Mock
    with _ServiceLifecycle
    implements NotificationPermission {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

const StrapOffBodyReminder onReminder = StrapOffBodyReminder(
  buzz: true,
  phoneNote: true,
  onWristAt: '2026-11-30T01:42:00.000Z',
);

const BandSessionSnapshot linked = BandSessionSnapshot(
  linkState: BandLinkState.connected,
);

const BandSessionSnapshot unlinked = BandSessionSnapshot();

/// The services one Off-body reminder test runs against, with live values.
class OffBodyFixture {
  OffBodyFixture({
    BandSessionSnapshot bandState = linked,
    StrapOffBodyReminder? reminderValue,
    this.readError,
    this.writeError,
    bool notesOn = true,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       reminder = reminderValue ?? onReminder,
       notes = notesOn {
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => sync.manualSync()).thenAnswer((call) async {
      connectCalls++;
      final gate = connectCompleter;
      if (gate != null) return gate.future;
      return const SyncNothingNew();
    });
    when(() => notifications.request()).thenAnswer((_) async {});
    when(() => notifications.isGranted()).thenAnswer((_) async {
      notesCalls++;
      final gate = notesCompleter;
      if (gate != null) return gate.future;
      return notes;
    });
    when(() => offBody.fetch()).thenAnswer((_) async {
      fetchCalls++;
      final gate = fetchCompleter;
      if (gate != null) return gate.future;
      final error = readError;
      if (error != null) throw error;
      return current;
    });
    when(() => offBody.setBuzz(any())).thenAnswer((call) async {
      buzzWrites.add(call.positionalArguments.first as bool);
      final gate = writeGate;
      if (gate != null) await gate.future;
      final error = writeError;
      if (error != null) throw error;
      current = current.copyWith(buzz: call.positionalArguments.first as bool);
      return current;
    });
    when(() => offBody.setPhoneNote(any())).thenAnswer((call) async {
      noteWrites.add(call.positionalArguments.first as bool);
      final gate = writeGate;
      if (gate != null) await gate.future;
      final error = writeError;
      if (error != null) throw error;
      current = current.copyWith(
        phoneNote: call.positionalArguments.first as bool,
      );
      return current;
    });
  }

  final MockStrapOffBodyService offBody = MockStrapOffBodyService();
  final MockNotificationPermission notifications = MockNotificationPermission();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final Rx<BandSessionSnapshot> bandRx;
  StrapOffBodyReminder reminder;
  late StrapOffBodyReminder current = reminder;
  Object? readError;

  /// Android no longer asks for notifications.
  bool blocked = false;
  int settingsOpened = 0;
  Object? writeError;
  bool notes;
  int fetchCalls = 0;
  int notesCalls = 0;
  int connectCalls = 0;
  Completer<StrapOffBodyReminder>? fetchCompleter;
  Completer<bool>? notesCompleter;
  Completer<SyncRunOutcome>? connectCompleter;
  Completer<void>? writeGate;
  final List<bool> buzzWrites = [];
  final List<bool> noteWrites = [];

  late final StrapOffBodyController controller = StrapOffBodyController(
    offBody: offBody,
    notifications: notifications,
    band: band,
    sync: sync,
    notificationsBlocked: () async => blocked,
    openSettings: () async => settingsOpened++,
  );

  /// Registers the controller the way the binding does.
  StrapOffBodyController put() {
    Get.put<StrapOffBodyController>(controller);
    return controller;
  }
}
