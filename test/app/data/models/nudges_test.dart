import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/nudges.dart';

void main() {
  test('Nudges round trips every field', () {
    final nudges = Nudges(
      unread: 2,
      counts: const NudgeCounts(all: 2, health: 2, system: 0),
      items: [
        Nudge(
          id: 'ndg_07',
          type: 'highHeartRate',
          at: DateTime.utc(2026, 11, 30, 6, 12),
          value: 128,
          unit: 'bpm',
          atRest: true,
          clientId: 'ndg_local_01',
          link: const NudgeLink(dayKey: '2026-11-30', metric: 'hr'),
          remindAt: DateTime.utc(2026, 11, 30, 21),
        ),
      ],
    );

    expect(Nudges.fromJson(nudges.toJson()).toJson(), nudges.toJson());
  });

  test('a nudge with no value, unit, rest flag or link stays null', () {
    final nudge = Nudge(
      id: 'ndg_08',
      type: 'irregularRhythm',
      at: DateTime.utc(2026, 11, 30, 2, 15),
    );

    final json = nudge.toJson();

    expect(json['value'], isNull);
    expect(json['unit'], isNull);
    expect(json['atRest'], isNull);
    expect(json['read'], isFalse);
    expect(json['clientId'], isNull);
    expect(json['link'], isNull);
    expect(json['remindAt'], isNull);
    expect(Nudge.fromJson(json).toJson(), json);
  });

  test('Nudges defaults to empty counts and items', () {
    final nudges = Nudges.fromJson({'unread': 0});

    expect(nudges.unread, 0);
    expect(nudges.counts.all, 0);
    expect(nudges.counts.health, 0);
    expect(nudges.counts.system, 0);
    expect(nudges.items, isEmpty);
  });
}
