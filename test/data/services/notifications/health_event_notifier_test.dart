import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/strap_health_event.dart';
import 'package:heliolytics/data/services/notifications/health_event_notifier.dart';

import '../../../support/display_prefs.dart';

class _Plugin extends Mock implements FlutterLocalNotificationsPlugin {}

StrapHealthEvent _event(StrapHealthEventType type, int value, DateTime at) =>
    StrapHealthEvent(
      timestamp: at.millisecondsSinceEpoch ~/ 1000,
      type: type,
      value: value,
      receivedAt: at,
    );

/// 14:05 and 03:20 IST.
final _afternoon = DateTime.utc(2026, 1, 10, 8, 35);
final _night = DateTime.utc(2026, 1, 9, 21, 50);

void main() {
  late _Plugin plugin;
  late List<(int, String?, String?)> posted;
  late List<String?> payloads;
  late LocalHealthEventNotifier notifier;

  setUp(() {
    plugin = _Plugin();
    posted = [];
    payloads = [];
    when(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    ).thenAnswer((call) async {
      payloads.add(call.namedArguments[#payload] as String?);
      posted.add((
        call.namedArguments[#id] as int,
        call.namedArguments[#title] as String?,
        call.namedArguments[#body] as String?,
      ));
    });
    notifier = LocalHealthEventNotifier(plugin: plugin);
  });

  tearDown(Get.reset);

  test('each type has its own note with the approved words', () async {
    await notifier.show(
      _event(StrapHealthEventType.highHeartRate, 152, _afternoon),
    );
    await notifier.show(_event(StrapHealthEventType.lowHeartRate, 41, _night));
    await notifier.show(
      _event(StrapHealthEventType.highStress, 88, _afternoon),
    );
    await notifier.show(_event(StrapHealthEventType.lowOxygen, 86, _night));
    await notifier.show(
      _event(StrapHealthEventType.irregularRhythm, 120, _afternoon),
    );

    expect(posted.map((p) => (p.$2, p.$3)), [
      ('High heart rate', '152 bpm at 14:05'),
      ('Low heart rate', '41 bpm at 03:20'),
      ('High stress', 'Stress was high at 14:05'),
      ('Low blood oxygen', '86% at 03:20'),
      ('Irregular rhythm', 'Noticed at 14:05. This is not a diagnosis.'),
    ]);
    expect(posted.map((p) => p.$1).toSet(), hasLength(5));
  });

  test('a tap payload names the type and the event IST day', () async {
    for (final type in StrapHealthEventType.values) {
      // 03:20 IST on the 10th is still the 9th in UTC.
      await notifier.show(_event(type, 90, _night));
    }

    expect(payloads.map(readHealthAlertPayload), [
      for (final type in StrapHealthEventType.values)
        (type: type, dayKey: '2026-01-10'),
    ]);
  });

  test('a later alert of a type reuses its id', () async {
    await notifier.show(
      _event(StrapHealthEventType.highHeartRate, 152, _night),
    );
    await notifier.show(
      _event(StrapHealthEventType.highHeartRate, 160, _afternoon),
    );

    expect(posted.first.$1, posted.last.$1);
  });

  test('follows the 12 hour clock setting', () async {
    await chooseDisplayPrefs(timeFormat: '12h');

    await notifier.show(
      _event(StrapHealthEventType.highHeartRate, 152, _afternoon),
    );

    expect(posted.single.$3, '152 bpm at 2:05 pm');
  });
}
