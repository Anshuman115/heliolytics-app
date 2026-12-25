import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart' show verify;

import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';

import '../../../../support/memory_settings.dart';
import '../../../../support/scripted_strap.dart';

class PushingBand extends ScriptedBand {
  PushingBand(super.link);

  final pushes = StreamController<Uint8List>.broadcast(sync: true);

  @override
  Stream<Uint8List> get settingsPushes => pushes.stream;
}

List<int> flag(int key, bool on) => [key, 0x0b, on ? 1 : 0];

List<int> choice(int key, int value, List<int> options) => [
  key,
  0x10,
  value,
  options.length,
  ...options,
];

const intervals = [0x00, 0x01, 0x05, 0xfe];
const highs = [0, 140, 150];
const lows = [0, 40, 50];
const spo2Lows = [0, 85, 88];

List<int> groupReply(List<List<int>> entries, {int group = 0x08}) => [
  0x04,
  0x01,
  group,
  0x01,
  0x01,
  entries.length,
  for (final entry in entries) ...entry,
];

/// Answers the version ask and each read with the next of [reads].
class Strap {
  Strap(List<List<List<int>>> reads, {this.ack = const [0x06, 0x01]}) {
    final queue = [...reads];
    link = ScriptedLink(
      (payload) => switch (payload.first) {
        0x01 => [
          [0x02, 0x05],
        ],
        0x03 => queue.isEmpty ? null : [groupReply(queue.removeAt(0))],
        _ => [?ack],
      },
    );
    band = PushingBand(link);
    service = StrapHealthSettingsService(
      band: band,
      preferences: StrapHealthPreferencesStorage(testSettings),
    );
  }

  final List<int>? ack;
  late final ScriptedLink link;
  late final PushingBand band;
  late final StrapHealthSettingsService service;

  List<String> get writes =>
      link.sent.where((frame) => frame.startsWith('05')).toList();
}

Matcher failure(String message) => throwsA(
  isA<StrapHealthSettingsFailure>().having(
    (e) => e.message,
    'message',
    message,
  ),
);

void main() {
  test('a high alert the strap held elsewhere is not confirmed', () async {
    final strap = Strap([
      [choice(0x02, 140, highs)],
      [choice(0x02, 140, highs)],
    ]);

    final unconfirmed = await strap.service.setValue(
      StrapHealthSetting.highAlert,
      150,
    );

    expect(strap.link.sent, [
      '01',
      '03 01 08 00',
      '05 08 01 00 01 02 10 96',
      '03 01 08 00',
    ]);
    expect(unconfirmed.single.setting, StrapHealthSetting.highAlert);
    expect(unconfirmed.single.requested, 150);
    expect(unconfirmed.single.actual, 140);
    expect(
      strap.service.reading(StrapHealthSetting.highAlert),
      isA<StrapHealthAt>().having((r) => r.value, 'value', 140),
    );
  });

  test('a slower interval turns both alerts off in the same write', () async {
    final strap = Strap([
      [
        choice(0x01, 0xfe, intervals),
        choice(0x02, 150, highs),
        choice(0x03, 40, lows),
      ],
      [
        choice(0x01, 5, intervals),
        choice(0x02, 0, highs),
        choice(0x03, 0, lows),
      ],
    ]);

    final unconfirmed = await strap.service.setValue(
      StrapHealthSetting.interval,
      5,
    );

    expect(strap.writes, ['05 08 01 00 03 01 10 05 02 10 00 03 10 00']);
    expect(unconfirmed, isEmpty);
  });

  test('the automatic interval leaves the alerts alone', () async {
    final strap = Strap([
      [choice(0x01, 0xff, const [0, 1, 0xff]), choice(0x02, 140, highs)],
      [choice(0x01, 0xff, const [0, 1, 0xff]), choice(0x02, 150, highs)],
    ]);

    final unconfirmed = await strap.service.setValues({
      StrapHealthSetting.interval: 0xff,
      StrapHealthSetting.highAlert: 150,
    });

    expect(strap.writes, ['05 08 01 00 01 02 10 96']);
    expect(unconfirmed, isEmpty);
  });

  test('a slow interval wins over alerts saved with it', () async {
    final strap = Strap([
      [
        choice(0x01, 0xfe, intervals),
        choice(0x02, 140, highs),
        choice(0x03, 40, lows),
      ],
      [
        choice(0x01, 5, intervals),
        choice(0x02, 0, highs),
        choice(0x03, 0, lows),
      ],
    ]);

    final unconfirmed = await strap.service.setValues({
      StrapHealthSetting.highAlert: 150,
      StrapHealthSetting.interval: 5,
    });

    expect(strap.writes, ['05 08 01 00 03 01 10 05 02 10 00 03 10 00']);
    expect(unconfirmed, isEmpty);
  });

  test('several settings go in one message, keys ascending', () async {
    final strap = Strap([
      [choice(0x02, 140, highs), choice(0x03, 40, lows)],
      [choice(0x02, 150, highs), choice(0x03, 40, lows)],
    ]);

    final unconfirmed = await strap.service.setValues({
      StrapHealthSetting.lowAlert: 50,
      StrapHealthSetting.highAlert: 150,
    });

    expect(strap.writes, ['05 08 01 00 02 02 10 96 03 10 32']);
    expect(unconfirmed.single.setting, StrapHealthSetting.lowAlert);
    expect(unconfirmed.single.actual, 40);
  });

  test('turning measurement off disables a reported alert only', () async {
    final strap = Strap([
      [choice(0x01, 1, intervals), choice(0x02, 150, highs)],
      [choice(0x01, 0, intervals), choice(0x02, 0, highs)],
    ]);

    await strap.service.setSwitch(StrapHealthSetting.interval, false);

    expect(strap.writes, ['05 08 01 00 02 01 10 00 02 10 00']);
    verify(() => strap.band.endOwnerHold()).called(1);
  });

  test('continuous turns activity heart rate on when reported', () async {
    final strap = Strap([
      [choice(0x01, 1, intervals), flag(0x04, false)],
      [choice(0x01, 0xfe, intervals), flag(0x04, true)],
    ]);

    await strap.service.setValue(StrapHealthSetting.interval, 0xfe);

    expect(strap.writes, ['05 08 01 00 02 01 10 fe 04 0b 01']);
  });

  test('off, on and not reported are different results', () async {
    final strap = Strap([
      [flag(0x11, false), flag(0x13, true), choice(0x02, 0, highs)],
    ]);

    await strap.service.refresh();

    expect(
      strap.service.reading(StrapHealthSetting.detailedSleep),
      isA<StrapHealthOff>(),
    );
    expect(
      strap.service.reading(StrapHealthSetting.stress),
      isA<StrapHealthOn>(),
    );
    expect(
      strap.service.reading(StrapHealthSetting.broadcast),
      isA<StrapHealthNotReported>(),
    );
    expect(
      strap.service.reading(StrapHealthSetting.highAlert),
      isA<StrapHealthOff>(),
    );
    expect(strap.service.choices(StrapHealthSetting.highAlert), [140, 150]);
  });

  test('turning a switch on writes one key and reads it back', () async {
    final strap = Strap([
      [flag(0x83, false), flag(0x11, true)],
      [flag(0x83, true), flag(0x11, true)],
    ]);

    final unconfirmed = await strap.service.setSwitch(
      StrapHealthSetting.broadcast,
      true,
    );

    expect(strap.writes, ['05 08 01 00 01 83 0b 01']);
    expect(strap.link.sent.last, '03 01 08 00');
    expect(unconfirmed, isEmpty);
  });

  test('high on picks the last choice and low on the first', () async {
    final strap = Strap([
      [choice(0x02, 0, highs)],
      [choice(0x02, 150, highs)],
      [choice(0x03, 0, lows)],
      [choice(0x03, 40, lows)],
    ]);

    await strap.service.setSwitch(StrapHealthSetting.highAlert, true);
    await strap.service.setSwitch(StrapHealthSetting.lowAlert, true);

    expect(strap.writes, [
      '05 08 01 00 01 02 10 96',
      '05 08 01 00 01 03 10 28',
    ]);
  });

  test('a setting the strap does not report is never written', () async {
    final strap = Strap([
      [flag(0x11, true)],
    ]);

    await expectLater(
      strap.service.setSwitch(StrapHealthSetting.broadcast, true),
      failure('The strap does not report this setting.'),
    );
    expect(strap.writes, isEmpty);
  });

  for (final (name, entries, setting, value, message) in [
    (
      'a value the strap does not offer',
      [choice(0x02, 0, highs)],
      StrapHealthSetting.highAlert,
      145,
      'The strap does not offer that value.',
    ),
    (
      'a heart rate alert at a slow interval',
      [choice(0x01, 5, intervals), choice(0x02, 0, highs)],
      StrapHealthSetting.highAlert,
      150,
      'Heart rate alerts need continuous or every-minute measurement.',
    ),
    (
      'a low SpO2 alert with automatic SpO2 off',
      [flag(0x31, false), choice(0x32, 0, spo2Lows)],
      StrapHealthSetting.lowSpo2Alert,
      85,
      'Turn on automatic SpO2 first.',
    ),
  ]) {
    test('$name is refused before writing', () async {
      final strap = Strap([entries]);

      await expectLater(
        strap.service.setValue(setting, value),
        failure(message),
      );
      expect(strap.writes, isEmpty);
    });
  }

  test('a refused write is reported and not read back', () async {
    final strap = Strap(
      [
        [flag(0x83, false)],
      ],
      ack: [0x06, 0x02],
    );

    await expectLater(
      strap.service.setSwitch(StrapHealthSetting.broadcast, true),
      failure('The strap did not accept the change.'),
    );
    expect(strap.link.sent.last, startsWith('05'));
  });

  test('a lost answer to a write is settled by the read-back', () async {
    final strap = Strap([
      [flag(0x83, false)],
      [flag(0x83, true)],
    ], ack: null);

    expect(
      await strap.service.setSwitch(StrapHealthSetting.broadcast, true),
      isEmpty,
    );
  });

  test('a refused write leaves the saved SpO2 choice', () async {
    final preferences = StrapHealthPreferencesStorage(testSettings);
    await preferences.saveAllDay(false);
    final strap = Strap(
      [
        [flag(0x31, false)],
      ],
      ack: [0x06, 0x02],
    );

    await expectLater(
      strap.service.setSwitch(StrapHealthSetting.allDaySpo2, true),
      failure('The strap did not accept the change.'),
    );

    expect((await preferences.load()).allDay, isFalse);
  });

  for (final (held, saved) in [(true, true), (false, null)]) {
    test('an unanswered write saves the choice only if held: $held', () async {
      final strap = Strap([
        [flag(0x31, false)],
        [flag(0x31, held)],
      ], ack: null);

      await strap.service.setSwitch(StrapHealthSetting.allDaySpo2, true);

      final preferences = StrapHealthPreferencesStorage(testSettings);
      expect((await preferences.load()).allDay, saved);
    });
  }

  for (final (name, flags) in [
    ('disabled', [1, 0, 0]),
    ('locked', [0, 0, 1]),
  ]) {
    test('a $name setting is not written', () async {
      final strap = Strap([
        [
          [...flag(0x83, false), ...flags],
        ],
      ]);

      await expectLater(
        strap.service.setSwitch(StrapHealthSetting.broadcast, true),
        failure('The strap does not allow changing this.'),
      );
      expect(strap.writes, isEmpty);
    });
  }

  test('a hidden setting is written', () async {
    final strap = Strap([
      [
        [...flag(0x83, false), 0, 1, 0],
      ],
      [
        [...flag(0x83, true), 0, 1, 0],
      ],
    ]);

    await strap.service.setSwitch(StrapHealthSetting.broadcast, true);

    expect(strap.writes, ['05 08 01 00 01 83 0b 01']);
  });

  test('the protocol version frames a read with an unknown type', () async {
    final strap = Strap([
      [
        [...flag(0x11, true), 0, 0],
        [0x55, 0x99, 0x01, 0, 0],
      ],
    ]);

    await strap.service.refresh();

    expect(
      strap.service.reading(StrapHealthSetting.detailedSleep),
      isA<StrapHealthOn>(),
    );
  });

  test('a reply for another group does not complete the read', () async {
    final strap = Strap([]);
    strap.link.reply = (payload) => switch (payload.first) {
      0x01 => [
        [0x02, 0x03],
      ],
      _ => [
        groupReply([flag(0x11, false)], group: 0x0a),
        groupReply([flag(0x11, true)]),
      ],
    };

    await strap.service.refresh();

    expect(
      strap.service.reading(StrapHealthSetting.detailedSleep),
      isA<StrapHealthOn>(),
    );
  });

  test('a push merges into the group and a lost link forgets it', () async {
    final strap = Strap([
      [flag(0x11, true), flag(0x13, true)],
    ]);
    await strap.service.refresh();

    strap.band.pushes.add(Uint8List.fromList(groupReply([flag(0x13, false)])));
    strap.band.pushes.add(
      Uint8List.fromList(groupReply([flag(0x11, false)], group: 0x0a)),
    );

    expect(
      strap.service.reading(StrapHealthSetting.stress),
      isA<StrapHealthOff>(),
    );
    expect(
      strap.service.reading(StrapHealthSetting.detailedSleep),
      isA<StrapHealthOn>(),
    );

    strap.band.drop();
    await Future<void>.delayed(Duration.zero);

    expect(
      strap.service.reading(StrapHealthSetting.detailedSleep),
      isA<StrapHealthNotReported>(),
    );
  });

  test('a confirmed SpO2 choice replaces the one a sync re-applies', () async {
    final preferences = StrapHealthPreferencesStorage(testSettings);
    await preferences.saveAllDay(false);
    await preferences.saveLowAlert(85);
    final strap = Strap([
      [flag(0x31, false)],
      [flag(0x31, true)],
      [flag(0x31, true), choice(0x32, 85, spo2Lows)],
      [flag(0x31, true), choice(0x32, 88, spo2Lows)],
    ]);

    await strap.service.setSwitch(StrapHealthSetting.allDaySpo2, true);
    await strap.service.setValue(StrapHealthSetting.lowSpo2Alert, 88);

    final saved = await preferences.load();
    expect(saved.allDay, isTrue);
    expect(saved.lowAlert, 88);
  });

  test('an unreachable strap is reported', () async {
    final strap = Strap([]);
    strap.band.drop();

    await expectLater(strap.service.refresh(), failure('away'));
  });
}
