// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:get/get.dart';

import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/modules/strap_wear/controllers/strap_wear_controller.dart';
import '../../support/band_connect_stub.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockLease extends Mock implements BandLease {}

class MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockWear extends Mock
    with _ServiceLifecycle
    implements WearSegmentsService {}

class MockAuth extends Mock with _ServiceLifecycle implements AuthKeyStorage {}

class MockOffBody extends Mock
    with _ServiceLifecycle
    implements StrapOffBodyService {}

class MockPermission extends Mock
    with _ServiceLifecycle
    implements NotificationPermission {}

class MockFind extends Mock
    with _ServiceLifecycle
    implements FindDeviceService {}

/// 21:30 IST on 11 December 2026; OpenPencil draws the saved copy 12 minutes earlier.
final DateTime wearNow = DateTime.utc(2026, 12, 11, 16);
final DateTime wearSyncedAt = DateTime.utc(2026, 12, 11, 15, 48);

/// One day with the given worn minutes and segments. A null [wornMin] is a
/// day with no usable minute; [partial] defaults to what the server derives.
WearSegmentsDay wearDay(
  String dayKey, {
  int? wornMin = 1240,
  bool? partial,
  int thresholdMin = 600,
  List<WearSegment> segments = const [
    WearSegment(start: '00:00', end: '07:00', state: 'worn'),
    WearSegment(start: '07:00', end: '08:05', state: 'off'),
    WearSegment(start: '08:05', end: '22:00', state: 'worn'),
  ],
}) => WearSegmentsDay(
  dayKey: dayKey,
  wornMin: wornMin,
  partial: partial ?? (wornMin == null || wornMin < thresholdMin),
  thresholdMin: thresholdMin,
  segments: segments,
);

/// Today's day for the on-wrist OpenPencil frame: worn since 08:05, 20h 40m worn.
WearSegmentsDay openPencilToday({
  int? wornMin = 1240,
  int thresholdMin = 600,
  List<WearSegment> segments = const [
    WearSegment(start: '00:00', end: '07:00', state: 'worn'),
    WearSegment(start: '07:00', end: '08:05', state: 'off'),
    WearSegment(start: '08:05', end: '22:00', state: 'worn'),
  ],
}) => wearDay(
  '2026-12-11',
  wornMin: wornMin,
  thresholdMin: thresholdMin,
  segments: segments,
);

/// The week behind today: good, good, fair, good, good, good and today.
Map<String, WearSegmentsDay> openPencilWeek() => {
  '2026-12-05': wearDay('2026-12-05', wornMin: 1300),
  '2026-12-06': wearDay('2026-12-06', wornMin: 1250),
  '2026-12-07': wearDay('2026-12-07', wornMin: 900),
  '2026-12-08': wearDay('2026-12-08', wornMin: 1280),
  '2026-12-09': wearDay('2026-12-09', wornMin: 1260),
  '2026-12-10': wearDay('2026-12-10', wornMin: 1240),
};

bool _fallbacksRegistered = false;
void _registerFallbacks() {
  if (_fallbacksRegistered) return;
  _fallbacksRegistered = true;
  registerFallbackValue(const Duration(seconds: 1));
  registerFallbackValue(const WearSegmentsDay(dayKey: '2026-01-01'));
  registerFallbackValue(MockBandLink());
  registerFallbackValue(BandSessionOp.motorProof);
  registerFallbackValue((BandLink _) async {});
}

class MockBandLink extends Mock implements BandLink {}

/// One Wear fixture: mocked services with live values and the controller.
class StrapWearFixture {
  StrapWearFixture({
    BandSessionSnapshot bandState = const BandSessionSnapshot(
      linkState: BandLinkState.connected,
    ),
    StrapBatteryStatus? battery,
    bool offline = false,
    WearSegmentsDay? today,
    this.todayError,
    Map<String, WearSegmentsDay>? week,
    this.weekError,
    StrapOffBodyReminder? reminder,
    bool granted = true,
    DateTime? syncedAt,
    this.todayGate = false,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       batteryRx = Rxn<StrapBatteryStatus>(battery),
       todayValue = today ?? openPencilToday(),
       weekValue = week ?? openPencilWeek(),
       reminderValue =
           reminder ?? const StrapOffBodyReminder(buzz: true, phoneNote: true),
       grantedValue = granted,
       syncedAtValue = syncedAt ?? wearSyncedAt {
    _registerFallbacks();
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => band.batteryStatus).thenReturn(batteryRx);
    stubConnectStrap(band);
    when(() => band.open(any())).thenAnswer((_) async {
      scans++;
      return MockLease();
    });
    when(() => band.withLink<void>(any(), any())).thenAnswer((call) async {
      final body =
          call.positionalArguments[1] as Future<void> Function(BandLink);
      await body(MockBandLink());
    });
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => syncedAtValue);
    when(() => auth.readName()).thenAnswer((_) async => 'Helio');
    when(() => auth.readMac()).thenAnswer((_) async => 'AA:BB:CC:DD:A3:F2');
    when(() => offBodyService.fetch()).thenAnswer((_) async => reminderValue);
    when(() => offBodyService.setBuzz(any())).thenAnswer((call) async {
      final error = offBodyServiceError;
      if (error != null) throw error;
      reminderCalls.add(call.positionalArguments.first as bool);
      final gate = reminderGate;
      if (gate != null) return gate.future;
      return reminderValue.copyWith(
        buzz: call.positionalArguments.first as bool,
      );
    });
    when(() => permission.isGranted()).thenAnswer((_) async => grantedValue);
    when(() => permission.request()).thenAnswer((_) async {
      permissionRequests++;
      grantedValue = grantOnRequest;
    });
    when(() => findService.finding).thenReturn(findingRx);
    when(() => findService.failure).thenReturn(Rxn<FindDeviceFailure>());
    when(() => findService.start()).thenAnswer((_) async {
      findCalls++;
      findingRx.value = true;
      final gate = findGate;
      if (gate != null) await gate.future;
    });
    when(() => findService.stop()).thenAnswer((_) async {
      findingRx.value = false;
    });
    connectivity.offline.value = offline;
    when(() => wearService.fetch(date: any(named: 'date'))).thenAnswer((
      call,
    ) async {
      wearCalls++;
      final date = call.namedArguments[#date] as String;
      if (date == '2026-12-11') {
        final gate = todayCompleter;
        if (gate != null) return gate.future;
        if (todayGate) return todayCompleter!.future;
        final error = todayError;
        if (error != null) throw error;
        return todayValue;
      }
      return wearDay(date, wornMin: 1240);
    });
    when(
      () => wearService.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((call) async {
      final from = call.namedArguments[#from] as String;
      final to = call.namedArguments[#to] as String;
      rangeCalls.add((from: from, to: to));
      final gate = weekCompleter;
      if (gate != null) return gate.future;
      final error = weekError;
      if (error != null) throw error;
      return WearSegmentsRange(
        days: [
          for (
            var key = from;
            key.compareTo(to) <= 0;
            key = shiftDayKey(key, 1)
          )
            weekValue[key] ?? wearDay(key, wornMin: 1240),
        ],
      );
    });
  }

  final MockBand band = MockBand();
  final MockWear wearService = MockWear();
  final MockAuth auth = MockAuth();
  final MockOffBody offBodyService = MockOffBody();
  final MockPermission permission = MockPermission();
  final MockFind findService = MockFind();
  final ConnectivityState connectivity = ConnectivityState();
  final Rx<BandSessionSnapshot> bandRx;
  final Rxn<StrapBatteryStatus> batteryRx;
  final WearSegmentsDay todayValue;
  Object? todayError;
  final Map<String, WearSegmentsDay> weekValue;
  Object? weekError;
  final StrapOffBodyReminder reminderValue;
  Object? offBodyServiceError;
  bool grantedValue;
  final DateTime syncedAtValue;
  final bool todayGate;

  int scans = 0;
  int wearCalls = 0;
  final List<({String from, String to})> rangeCalls = [];
  int findCalls = 0;
  final RxBool findingRx = false.obs;
  int permissionRequests = 0;

  /// What a permission request leaves granted, and whether Android still asks.
  bool grantOnRequest = true;
  bool blocked = false;
  int settingsOpened = 0;
  final List<bool> reminderCalls = [];
  Completer<WearSegmentsDay>? todayCompleter;
  Completer<WearSegmentsRange>? weekCompleter;
  Completer<StrapOffBodyReminder>? reminderGate;
  Completer<void>? findGate;

  StrapWearController put() {
    final controller = StrapWearController(
      band: band,
      wear: wearService,
      auth: auth,
      connectivity: connectivity,
      offBody: offBodyService,
      permission: permission,
      find: findService,
      now: () => wearNow,
      notificationsBlocked: () async => blocked,
      openSettings: () async => settingsOpened++,
    );
    Get.put(controller);
    return controller;
  }
}
