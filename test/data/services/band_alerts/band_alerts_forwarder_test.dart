import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/models/band_alert_event.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/notification_caps.dart';
import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_forwarder.dart';
import 'package:heliolytics/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';

const int callEndpoint = 0x001e;
const int patternEndpoint = 0x0018;
const int motorEndpoint = 0x001a;

class _RecordingLink extends BandLink {
  _RecordingLink() : super((_) {});

  bool ready = true;
  Completer<void>? gate;

  /// Holds only the steady vibration start write.
  Completer<void>? steadyGate;
  final List<(int, List<int>)> sent = [];

  @override
  bool get isCommsReady => ready;

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    final waiting = gate;
    if (waiting != null) await waiting.future;
    if (endpoint == motorEndpoint && payload.first == 0x03) {
      await steadyGate?.future;
    }
    sent.add((endpoint, List<int>.of(payload)));
  }

  int get callStarts => sent
      .where((s) =>
          s.$1 == callEndpoint && s.$2.length > 6 && s.$2[5] == 0x03 && s.$2[6] == 0x00)
      .length;
  int get callEnds => sent
      .where((s) =>
          s.$1 == callEndpoint && s.$2.length > 6 && s.$2[5] == 0x03 && s.$2[6] == 0x02)
      .length;
  int get callBuzzes => sent
      .where((s) =>
          s.$1 == patternEndpoint && s.$2.length > 3 && s.$2[1] == 0x01 && s.$2[3] == 1)
      .length;
  List<int> get motor => [
    for (final s in sent)
      if (s.$1 == motorEndpoint) s.$2.single,
  ];
  int get appBuzzes => sent
      .where((s) =>
          s.$1 == patternEndpoint && s.$2.length > 3 && s.$2[1] == 0x00 && s.$2[3] == 1)
      .length;
  int get appNotifications => sent
      .where((s) => s.$1 == callEndpoint && s.$2.length > 5 && s.$2[5] == 0xfa)
      .length;
}

class _Rig {
  _Rig() {
    forwarder = BandAlertsForwarder(
      link: link,
      caps: NotificationCaps.v4,
      readConfig: () => config,
      setStatus: (msg) => statuses.add(msg),
      appPattern: (_) => VibrationSlot.appAlerts.defaultPattern,
      callPattern: () => VibrationSlot.incomingCall.defaultPattern,
      readOptions: () => options,
      now: () => DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true),
    );
  }

  final link = _RecordingLink();
  final statuses = <String>[];
  late final BandAlertsForwarder forwarder;
  PhoneAlertOptions options = PhoneAlertOptionsService.defaults;

  void atClock(int hour, int minute) =>
      nowMs = DateTime.utc(2026, 12, 10, hour, minute).millisecondsSinceEpoch;
  var nowMs = DateTime.utc(2026, 12, 10, 10).millisecondsSinceEpoch;
  BandAlertsConfig config = const BandAlertsConfig(
    enabled: true,
    forwardCalls: true,
    allowedPackages: {'com.whatsapp'},
  );

  void ring(FakeAsync async, {String source = 'phone'}) {
    forwarder.handle(callRing(source: source));
    async.flushMicrotasks();
  }

  void answered(FakeAsync async, {String source = 'phone'}) {
    forwarder.handle(
      BandAlertEvent(type: BandAlertEventType.callAnswered, source: source),
    );
    async.flushMicrotasks();
  }

  void end(FakeAsync async, {String? source}) {
    forwarder.handle(
      BandAlertEvent(type: BandAlertEventType.callEnd, source: source),
    );
    async.flushMicrotasks();
  }

  void notification(FakeAsync async, {String package = 'com.whatsapp'}) {
    forwarder.handle(
      BandAlertEvent(
        type: BandAlertEventType.appNotification,
        packageId: package,
        notificationId: 7,
        title: 'Secret title',
        body: 'Secret body',
      ),
    );
    async.flushMicrotasks();
  }
}

PhoneAlertOptions _quietNights({bool callsToo = false}) => PhoneAlertOptions(
  quietHours: const QuietHours(enabled: true, from: '22:00', to: '07:00'),
  callsToo: callsToo,
);

PhoneAlertOptions _callBuzz({
  CallBuzzLength length = CallBuzzLength.untilAnswered,
  bool pulsed = true,
}) => PhoneAlertOptions(
  callBuzz: CallBuzz(length: length.wireName, pulsed: pulsed),
);

BandAlertEvent callRing({String source = 'phone', int? emittedAtMillis}) =>
    BandAlertEvent(
      type: BandAlertEventType.callRing,
      source: source,
      callerName: 'Alice',
      callerNumber: '+15551234567',
      emittedAtMillis: emittedAtMillis,
    );

void main() {
  test('a duplicate ring from another source joins the same call', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.ring(async, source: 'com.whatsapp');

      expect(rig.link.callStarts, 1);
      rig.end(async, source: 'com.whatsapp');
      async.flushMicrotasks();
      expect(rig.link.callEnds, 0, reason: 'one source still ringing');

      rig.end(async, source: 'phone');
      async.flushMicrotasks();
      expect(rig.link.callEnds, 1);
    });
  });

  test('a ring racing the first ring send starts one call', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.link.gate = Completer<void>();
      rig.ring(async);
      rig.ring(async, source: 'com.whatsapp');
      async.flushMicrotasks();
      expect(rig.link.callStarts, 0);

      rig.link.gate!.complete();
      rig.link.gate = null;
      async.flushMicrotasks();
      expect(rig.link.callStarts, 1);
    });
  });

  test('a missing call end stops the buzz after the watchdog', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      expect(rig.link.callStarts, 1);

      async.elapse(const Duration(seconds: 30));
      expect(rig.link.callEnds, 0);
      expect(rig.link.callBuzzes, greaterThan(1));

      async.elapse(const Duration(seconds: 31));
      expect(rig.link.callEnds, 1);
      final buzzes = rig.link.callBuzzes;

      async.elapse(const Duration(minutes: 5));
      expect(rig.link.callBuzzes, buzzes, reason: 'no loop left running');
      expect(rig.link.callEnds, 1);
    });
  });

  test('turning alerts off while ringing cancels the pulse and ends the call',
      () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.config = rig.config.copyWith(enabled: false);
      rig.forwarder.stop(endCall: true);
      async.flushMicrotasks();

      expect(rig.link.callEnds, 1);
      final buzzes = rig.link.callBuzzes;
      async.elapse(const Duration(minutes: 2));
      expect(rig.link.callBuzzes, buzzes);
    });
  });

  test('an answered call clears every ringing source', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.ring(async, source: 'com.whatsapp');
      rig.answered(async);
      expect(rig.link.callEnds, 1);

      rig.end(async, source: 'com.whatsapp');
      expect(rig.link.callEnds, 1, reason: 'the call already ended');
    });
  });

  test('a fast ring-end-ring buzzes the second call only', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.end(async);
      rig.ring(async);

      expect(rig.link.callStarts, 2);
      expect(rig.link.callEnds, 1);
      final buzzes = rig.link.callBuzzes;
      async.elapse(const Duration(seconds: 10));
      expect(rig.link.callBuzzes, greaterThan(buzzes));

      rig.end(async);
      expect(rig.link.callEnds, 2);
    });
  });

  test('a late stop from the old call does not end the new one', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.end(async);
      rig.ring(async);
      final ends = rig.link.callEnds;

      // The first call's watchdog would have fired at 60 s; the second call is
      // younger than that and must keep buzzing.
      async.elapse(const Duration(seconds: 45));
      expect(rig.link.callEnds, ends);
      expect(
        rig.statuses.where((s) => s.contains('time limit')),
        isEmpty,
      );
    });
  });

  test('a stale buffered event is dropped, a fresh one is used', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.forwarder.handle(
        callRing(emittedAtMillis: rig.nowMs - 60 * 1000),
      );
      async.flushMicrotasks();
      expect(rig.link.callStarts, 0);

      rig.forwarder.handle(callRing(emittedAtMillis: rig.nowMs - 1000));
      async.flushMicrotasks();
      expect(rig.link.callStarts, 1);
    });
  });

  test('a notification on a dead link is dropped, a later one is not', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.link.ready = false;
      rig.notification(async);
      expect(rig.link.appNotifications, 0);

      rig.link.ready = true;
      rig.notification(async);
      expect(rig.link.appNotifications, 1);
    });
  });

  test('a ringing call waits for the strap, then gives up', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.link.ready = false;
      rig.ring(async);
      expect(rig.link.callStarts, 0);

      rig.link.ready = true;
      async.elapse(const Duration(seconds: 5));
      async.flushMicrotasks();
      expect(rig.link.callStarts, 1);
    });
  });

  test('a ringing call gives up after the wait when the strap stays away', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.link.ready = false;
      rig.ring(async);
      async.elapse(const Duration(seconds: 20));
      async.flushMicrotasks();
      expect(rig.link.callStarts, 0);
      expect(
        rig.statuses,
        contains('dropped call — strap not connected'),
      );
    });
  });

  test('a link drop mid-call cancels the pulse without an end command', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.link.ready = false;
      rig.forwarder.stop();
      async.flushMicrotasks();

      expect(rig.link.callEnds, 0);
      final buzzes = rig.link.callBuzzes;
      async.elapse(const Duration(minutes: 2));
      expect(rig.link.callBuzzes, buzzes);
    });
  });

  test('no caller name or notification text reaches the status line', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.notification(async);
      rig.forwarder.handle(callRing(source: 'com.whatsapp'));
      async.flushMicrotasks();

      for (final status in rig.statuses) {
        expect(status, isNot(contains('Alice')));
        expect(status, isNot(contains('+1555')));
        expect(status, isNot(contains('Secret')));
      }
    });
  });

  test('stop waits for the in-flight write before sending the end command', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.link.gate = Completer<void>();
      rig.ring(async);
      expect(rig.link.callStarts, 0);

      var stopped = false;
      rig.forwarder.stop(endCall: true).then((_) => stopped = true);
      async.flushMicrotasks();
      expect(stopped, isFalse);
      expect(rig.link.callEnds, 0);

      rig.link.gate!.complete();
      async.flushMicrotasks();
      expect(stopped, isTrue);
      expect(rig.link.callStarts, 1);
      expect(rig.link.callEnds, 1);
    });
  });

  test('forward calls off ignores a ring but still clears an active buzz', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.ring(async);
      rig.config = rig.config.copyWith(forwardCalls: false);
      rig.end(async);
      expect(rig.link.callEnds, 1);

      rig.ring(async);
      expect(rig.link.callStarts, 1);
    });
  });

  group('quiet hours', () {
    for (final (hour, minute, quiet) in [
      (21, 59, false),
      (22, 0, true),
      (6, 59, true),
      (7, 0, false),
    ]) {
      final clock = '$hour:${minute.toString().padLeft(2, '0')}';
      test('22:00 to 07:00 at $clock is ${quiet ? 'quiet' : 'open'}', () {
        fakeAsync((async) {
          final rig = _Rig()..options = _quietNights();
          rig.atClock(hour, minute);
          rig.notification(async);

          expect(rig.link.appNotifications, quiet ? 0 : 1);
          expect(rig.link.appBuzzes, quiet ? 0 : 1);
          expect(
            rig.statuses.last,
            quiet
                ? 'ignored WhatsApp — quiet hours'
                : 'Pattern buzzed WhatsApp',
          );
        });
      });
    }

    for (final callsToo in [false, true]) {
      test('calls ${callsToo ? 'are quiet' : 'still buzz'} with Calls too '
          '${callsToo ? 'on' : 'off'}', () {
        fakeAsync((async) {
          final rig = _Rig()..options = _quietNights(callsToo: callsToo);
          rig.atClock(23, 0);
          rig.ring(async);

          expect(rig.link.callStarts, callsToo ? 0 : 1);
          expect(rig.link.callBuzzes, callsToo ? 0 : 1);
          rig.end(async);
        });
      });
    }

    test('a call that began before quiet hours is not cut', () {
      fakeAsync((async) {
        final rig = _Rig()..options = _quietNights(callsToo: true);
        rig.atClock(21, 59);
        rig.ring(async);

        rig.atClock(22, 0);
        rig.ring(async, source: 'com.whatsapp');
        async.elapse(const Duration(seconds: 10));

        expect(rig.link.callEnds, 0);
        expect(rig.link.callBuzzes, greaterThan(1));
        rig.end(async);
      });
    });
  });

  group('call buzz length', () {
    for (final length in [
      CallBuzzLength.five,
      CallBuzzLength.ten,
      CallBuzzLength.fifteen,
    ]) {
      test('${length.wireName} stops the buzz and keeps the call ringing', () {
        fakeAsync((async) {
          final rig = _Rig()..options = _callBuzz(length: length);
          rig.ring(async);

          async.elapse(Duration(seconds: length.seconds! - 1));
          expect(rig.link.callEnds, 0);
          async.elapse(const Duration(seconds: 1));
          expect(rig.link.callEnds, 1);
          final buzzes = rig.link.callBuzzes;

          rig.ring(async, source: 'com.whatsapp');
          rig.notification(async);
          async.elapse(const Duration(seconds: 5));
          expect(rig.link.callStarts, 1, reason: 'the same call');
          expect(rig.link.callBuzzes, buzzes);
          expect(rig.link.appBuzzes, 0);
          expect(rig.forwarder.inCall, isTrue);

          rig.answered(async);
          expect(rig.link.callEnds, 1, reason: 'already told to stop');
          expect(rig.forwarder.inCall, isFalse);
          rig.ring(async);
          expect(rig.link.callStarts, 2);
          rig.end(async);
        });
      });
    }
  });

  group('steady call buzz', () {
    test('starts once and sends no pattern', () {
      fakeAsync((async) {
        final rig = _Rig()..options = _callBuzz(pulsed: false);
        rig.ring(async);
        rig.ring(async, source: 'com.whatsapp');
        async.elapse(const Duration(seconds: 30));

        expect(rig.link.motor, [0x03]);
        expect(rig.link.callBuzzes, 0);
        rig.answered(async);
      });
    });

    final stops = <String, void Function(_Rig, FakeAsync)>{
      'the call ending': (rig, async) => rig.end(async),
      'an answer': (rig, async) => rig.answered(async),
      'the 60 s cap': (rig, async) => async.elapse(bandAlertsCallWatchdog),
      'alerts off': (rig, async) {
        rig.forwarder.stop(endCall: true);
        async.flushMicrotasks();
      },
      'a stop on an open link': (rig, async) {
        rig.forwarder.stop();
        async.flushMicrotasks();
      },
    };
    for (final stop in stops.entries) {
      test('is stopped once by ${stop.key}', () {
        fakeAsync((async) {
          final rig = _Rig()..options = _callBuzz(pulsed: false);
          rig.ring(async);

          stop.value(rig, async);
          async.elapse(const Duration(minutes: 2));

          expect(rig.link.motor, [0x03, 0x06]);
        });
      });
    }

    test('is stopped when the buzz length runs out', () {
      fakeAsync((async) {
        final rig = _Rig()
          ..options = _callBuzz(length: CallBuzzLength.five, pulsed: false);
        rig.ring(async);
        async.elapse(const Duration(seconds: 5));
        expect(rig.link.motor, [0x03, 0x06]);

        rig.ring(async, source: 'com.whatsapp');
        rig.end(async);
        async.elapse(const Duration(minutes: 2));
        expect(rig.link.motor, [0x03, 0x06]);
      });
    });

    test('a call ending while the start is sent still stops it', () {
      fakeAsync((async) {
        final rig = _Rig()..options = _callBuzz(pulsed: false);
        rig.link.steadyGate = Completer<void>();
        rig.ring(async);
        rig.end(async);
        expect(rig.link.motor, isEmpty);

        rig.link.steadyGate!.complete();
        async.flushMicrotasks();
        expect(rig.link.motor, [0x03, 0x06]);
        expect(rig.link.callEnds, 1);
      });
    });

    test('alerts off while the start is sent stops it after the start', () {
      fakeAsync((async) {
        final rig = _Rig()..options = _callBuzz(pulsed: false);
        rig.link.steadyGate = Completer<void>();
        rig.ring(async);
        rig.forwarder.stop(endCall: true);
        async.flushMicrotasks();
        expect(rig.link.motor, isEmpty);

        rig.link.steadyGate!.complete();
        async.flushMicrotasks();
        expect(rig.link.motor, [0x03, 0x06]);
      });
    });

    test('a strap without the motor endpoint gets the pattern', () {
      fakeAsync((async) {
        final rig = _Rig()..options = _callBuzz(pulsed: false);
        rig.link.endpointList = StrapEndpointList.fromReply(
          Uint8List.fromList([0x04, 0x01, 0x00, 0x18, 0x00, 0x00]),
        );
        rig.ring(async);

        expect(rig.link.motor, isEmpty);
        expect(rig.link.callBuzzes, 1);
        rig.end(async);
      });
    });
  });
}
