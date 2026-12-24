import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/notifications/off_body_notifier.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_transition_log.dart';

import '../../../../support/memory_settings.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class _Notifier implements OffBodyNotifier {
  int shown = 0;
  int cancelled = 0;

  @override
  Future<void> show() async => shown++;

  @override
  Future<void> cancel() async => cancelled++;
}

/// Answers each settings query from a table and records every payload sent.
class _Link extends BandLink {
  _Link() : super((_) {});

  final sent = <String>[];
  final replies = <String, List<List<int>>>{};

  static String hex(List<int> b) =>
      b.map((e) => e.toRadixString(16).padLeft(2, '0')).join(' ');

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async => sent.add(hex(payload));

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    await Future<void>.delayed(Duration.zero);
    final queue = replies[sent.last];
    if (queue == null || queue.isEmpty) return null;
    final next = queue.length > 1 ? queue.removeAt(0) : queue.first;
    return Uint8List.fromList(next);
  }
}

const _wearQuery = '03 00 00 01 10';
const _switchQuery = '03 00 0a 01 2c';
const _worn = [0x04, 1, 0x00, 1, 0, 1, 0x10, 0x0b, 1];
const _off = [0x04, 1, 0x00, 1, 0, 1, 0x10, 0x0b, 0];
const _switchOff = [0x04, 1, 0x0a, 1, 0, 1, 0x2c, 0x0b, 0];
const _switchOn = [0x04, 1, 0x0a, 1, 0, 1, 0x2c, 0x0b, 1];
const _switchAbsent = [0x04, 1, 0x0a, 1, 0, 0];

StrapBatteryStatus _status(StrapChargeState state) =>
    StrapBatteryStatus(flags: 0, level: 80, chargeState: state);

void main() {
  setUpAll(() => registerFallbackValue(BandSessionOp.strapConfig));

  late _MockBand band;
  late Rx<BandSessionSnapshot> snapshot;
  late Rxn<StrapBatteryStatus> battery;
  late StreamController<Uint8List> pushes;
  late _Link link;
  late _Notifier notifier;
  late WearTransitionLog transitions;
  late DateTime clock;
  late StrapOffBodyService service;

  setUp(() {
    band = _MockBand();
    snapshot = Rx(
      const BandSessionSnapshot(linkState: BandLinkState.connected),
    );
    pushes = StreamController<Uint8List>.broadcast();
    link = _Link();
    notifier = _Notifier();
    transitions = WearTransitionLog(testSettings);
    clock = DateTime.utc(2026, 12, 20, 8);
    when(() => band.snapshot).thenReturn(snapshot);
    when(() => band.settingsPushes).thenAnswer((_) => pushes.stream);
    battery = Rxn<StrapBatteryStatus>();
    when(() => band.batteryStatus).thenReturn(battery);
    when(() => band.savedStrapMac()).thenAnswer((_) async => 'AA');
    when(() => band.withLink<void>(any(), any())).thenAnswer(
      (call) =>
          (call.positionalArguments[1] as Future<void> Function(BandLink))(
            link,
          ),
    );
    service = StrapOffBodyService(
      band: band,
      store: testSettings,
      transitions: transitions,
      notifier: notifier,
      now: () => clock,
      log: (_) {},
    );
    // Hold off the connect-time query; each test asks for its own.
    snapshot.value = const BandSessionSnapshot(
      linkState: BandLinkState.connected,
      activeOp: BandSessionOp.strapConfig,
    );
  });

  tearDown(() => pushes.close());

  test('a strap that does not report key 0x2c gets no write', () async {
    link.replies[_switchQuery] = [_switchAbsent];

    await expectLater(
      service.setBuzz(true),
      throwsA(isA<StrapSwitchUnsupported>()),
    );

    expect(link.sent, [_switchQuery]);
    expect(service.reminder.value?.buzz, isNull);
  });

  test('the strap switch is written, then read back', () async {
    link.replies[_switchQuery] = [_switchOff, _switchOn];
    link.replies['05 0a 01 00 01 2c 0b 01'] = [
      [0x06, 0x01],
    ];

    final result = await service.setBuzz(true);

    expect(link.sent, [_switchQuery, '05 0a 01 00 01 2c 0b 01', _switchQuery]);
    expect(result.buzz, isTrue);
    verify(() => band.endOwnerHold()).called(1);
  });

  test('a read-back that differs is a failure', () async {
    link.replies[_switchQuery] = [_switchOff];
    link.replies['05 0a 01 00 01 2c 0b 01'] = [
      [0x06, 0x01],
    ];

    await expectLater(service.setBuzz(true), throwsStateError);
    expect(service.reminder.value?.buzz, isFalse);
  });

  test('wear is read, pushed, and unknown when the link drops', () async {
    link.replies[_wearQuery] = [_worn];
    link.replies[_switchQuery] = [_switchAbsent];

    await service.fetch();
    expect(service.wear.value.worn, isTrue);
    expect(service.wear.value.at, clock);
    expect(service.reminder.value?.onWristAt, clock.toIso8601String());

    clock = clock.add(const Duration(hours: 4, minutes: 30));
    pushes.add(Uint8List.fromList(_off));
    await Future<void>.delayed(Duration.zero);
    expect(service.wear.value.worn, isFalse);

    clock = clock.add(const Duration(minutes: 30));
    snapshot.value = const BandSessionSnapshot();
    await Future<void>.delayed(Duration.zero);
    expect(service.wear.value.worn, isNull);
    await Future<void>.delayed(Duration.zero);
    final list = transitions.read('AA');
    expect(list.map((t) => t.worn), [true, false, null]);
  });

  test('the phone note posts once while off body and clears after', () async {
    link.replies[_wearQuery] = [_off];
    link.replies[_switchQuery] = [_switchAbsent];
    await service.fetch();
    expect(notifier.shown, 1);

    await service.fetch();
    pushes.add(Uint8List.fromList(_off));
    await Future<void>.delayed(Duration.zero);
    expect(notifier.shown, 1);

    final cancelled = notifier.cancelled;
    pushes.add(Uint8List.fromList(_worn));
    await Future<void>.delayed(Duration.zero);
    expect(notifier.cancelled, cancelled + 1);

    pushes.add(Uint8List.fromList(_off));
    await Future<void>.delayed(Duration.zero);
    expect(notifier.shown, 2);
    snapshot.value = const BandSessionSnapshot();
    await Future<void>.delayed(Duration.zero);
    expect(notifier.cancelled, cancelled + 1);
  });

  test('charging clears the note, unplugging off body raises it again', () async {
    link.replies[_wearQuery] = [_off];
    link.replies[_switchQuery] = [_switchAbsent];
    await service.fetch();
    final cancelled = notifier.cancelled;

    battery.value = _status(StrapChargeState.charging);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.cancelled, cancelled + 1);
    expect(notifier.shown, 1);

    battery.value = _status(StrapChargeState.notCharging);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.shown, 2);
  });

  test('with the phone reminder off nothing is posted', () async {
    await service.setPhoneNote(false);
    link.replies[_wearQuery] = [_off];
    link.replies[_switchQuery] = [_switchAbsent];

    await service.fetch();

    expect(notifier.shown, 0);
    expect(service.reminder.value?.phoneNote, isFalse);
    expect(link.sent, isNot(contains('05 0a 01 00 01 2c 0b 00')));
  });

  test('startup keeps the note and closes a known state', () async {
    await transitions.record('AA', DateTime.utc(2026, 12, 19, 8), true);
    final restarted = StrapOffBodyService(
      band: band,
      store: testSettings,
      transitions: transitions,
      notifier: notifier,
      now: () => clock,
      log: (_) {},
    );
    await Future<void>.delayed(Duration.zero);
    clock = clock.add(const Duration(minutes: 1));
    link.replies[_wearQuery] = [_off];
    link.replies[_switchQuery] = [_switchAbsent];
    await restarted.fetch();
    await Future<void>.delayed(Duration.zero);

    expect(notifier.cancelled, 0);
    expect(transitions.read('AA').map((t) => t.worn).take(2), [true, null]);
  });

  test('a strap that never pushes is asked each minute while idle', () {
    fakeAsync((async) {
      snapshot.value = const BandSessionSnapshot(
        linkState: BandLinkState.connected,
        activeOp: BandSessionOp.sync,
      );
      final polled = StrapOffBodyService(
        band: band,
        store: testSettings,
        transitions: transitions,
        notifier: notifier,
        now: () => clock,
        log: (_) {},
      );
      async.flushMicrotasks();
      link.sent.clear();
      link.replies[_wearQuery] = [_worn, _off];

      // Busy link: no query.
      async.elapse(const Duration(minutes: 1));
      expect(link.sent, isEmpty);

      // Band alerts hold the link for their whole session; wear still asks.
      snapshot.value = const BandSessionSnapshot(
        linkState: BandLinkState.connected,
        activeOp: BandSessionOp.bandAlerts,
      );
      async.elapse(const Duration(minutes: 1));
      expect(polled.wear.value.worn, isTrue);
      expect(notifier.shown, 0);

      async.elapse(const Duration(minutes: 1));
      expect(polled.wear.value.worn, isFalse);
      expect(notifier.shown, 1);

      // An unchanged answer posts nothing new.
      async.elapse(const Duration(minutes: 1));
      expect(notifier.shown, 1);

      // Link down: polling stops.
      snapshot.value = const BandSessionSnapshot();
      async.flushMicrotasks();
      final sent = link.sent.length;
      async.elapse(const Duration(minutes: 3));
      expect(link.sent.length, sent);
      polled.onClose();
    });
  });

  test('no poll with the reminder off; three misses stop it', () {
    fakeAsync((async) {
      snapshot.value = const BandSessionSnapshot(
        linkState: BandLinkState.connected,
      );
      final polled = StrapOffBodyService(
        band: band,
        store: testSettings,
        transitions: transitions,
        notifier: notifier,
        now: () => clock,
        log: (_) {},
      );
      async.flushMicrotasks();
      link.sent.clear();

      unawaited(polled.setPhoneNote(false));
      async.elapse(const Duration(minutes: 2));
      expect(link.sent, isEmpty);

      unawaited(polled.setPhoneNote(true));
      // No reply to the wear query: each poll is a miss.
      async.elapse(const Duration(minutes: 5));
      expect(link.sent.where((s) => s == _wearQuery), hasLength(3));

      // A reconnect starts polling again.
      snapshot.value = const BandSessionSnapshot();
      async.flushMicrotasks();
      link.replies[_wearQuery] = [_off];
      link.replies[_switchQuery] = [_switchAbsent];
      snapshot.value = const BandSessionSnapshot(
        linkState: BandLinkState.connected,
      );
      async.elapse(const Duration(minutes: 1));
      expect(polled.wear.value.worn, isFalse);
      polled.onClose();
    });
  });
}
