import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/journal.dart';

void main() {
  group('own tag', () {
    test('is lower case and trimmed', () {
      expect(JournalRules.tagFrom('  Sauna '), 'sauna');
      expect(JournalRules.tagFrom('Café-2 go'), 'café-2 go');
      expect(JournalRules.tagFrom('ध्यान'), 'ध्यान');
    });

    test('refuses an empty one, other signs and more than 24 characters', () {
      for (final typed in ['', '   ', 'a_b', 'tea!', 'a\nb', 'x' * 25]) {
        expect(JournalRules.tagFrom(typed), isNull, reason: '"$typed"');
      }
      expect(JournalRules.tagFrom('x' * 24), 'x' * 24);
    });

    test('that names a fixed tag is that tag', () {
      expect(JournalRules.tagFrom('Late meal'), 'late_meal');
      expect(JournalRules.tagFrom('ALCOHOL'), 'alcohol');
    });
  });

  test('text is counted in characters, without the space around it', () {
    expect(JournalRules.textLength('  a😀 '), 2);
  });

  test('the order of tags does not make another note', () {
    const one = JournalDay(dayKey: '2026-11-30', tags: ['ill', 'travel']);
    const two = JournalDay(dayKey: '2026-11-30', tags: ['travel', 'ill']);
    expect(one.sameNote(two), isTrue);
  });

  test('effects read, with a value this app does not know', () {
    final effects = JournalEffects.fromJson({
      'from': '2025-11-30',
      'to': '2026-11-30',
      'effects': [
        {
          'tag': 'alcohol',
          'withNights': 12,
          'otherNights': 60,
          'metrics': [
            {
              'metric': 'hrv',
              'with': 44.1,
              'other': 52.3,
              'change': -8.2,
              'unit': 'ms',
            },
            {
              'metric': 'restingHr',
              'with': 52,
              'other': 55,
              'change': -3,
              'unit': 'bpm',
            },
            {
              'metric': 'skinTemp',
              'with': 1,
              'other': 1,
              'change': 0,
              'unit': 'C',
            },
          ],
        },
      ],
      'waiting': [
        {'tag': 'ill', 'nights': 3, 'need': 5},
      ],
    });

    final [hrv, restingHr, unknown] = effects.effects.single.metrics;
    expect(hrv.isBetter, isFalse);
    expect(restingHr.isBetter, isTrue);
    expect(unknown.metric, JournalMetric.unknown);
    expect(effects.waiting.single.need, 5);
  });
}
