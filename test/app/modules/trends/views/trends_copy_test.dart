import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/trends/views/trends_copy.dart';

void main() {
  test('readinessFlagText maps every missing code and known name', () {
    expect(TrendsCopy.readinessFlagText('missing:hrv'), 'no HRV data');
    expect(TrendsCopy.readinessFlagText('missing:rhr'), 'no resting HR data');
    expect(TrendsCopy.readinessFlagText('missing:resp'), 'no breath data');
    expect(TrendsCopy.readinessFlagText('missing:sleep'), 'no sleep data');
    expect(TrendsCopy.readinessFlagText('missing:load'), 'no load data');
    expect(
      TrendsCopy.readinessFlagText('missing:temp'),
      'no temperature data',
    );
    expect(TrendsCopy.readinessFlagText('missing:custom'), 'no custom data');
  });

  test('readinessFlagText maps every baseline_stale code and known name', () {
    expect(TrendsCopy.readinessFlagText('baseline_stale:hrv'), 'HRV baseline old');
    expect(
      TrendsCopy.readinessFlagText('baseline_stale:rhr'),
      'resting HR baseline old',
    );
    expect(
      TrendsCopy.readinessFlagText('baseline_stale:resp'),
      'breath baseline old',
    );
    expect(
      TrendsCopy.readinessFlagText('baseline_stale:sleep'),
      'sleep baseline old',
    );
    expect(
      TrendsCopy.readinessFlagText('baseline_stale:load'),
      'load baseline old',
    );
    expect(
      TrendsCopy.readinessFlagText('baseline_stale:temp'),
      'temperature baseline old',
    );
    expect(
      TrendsCopy.readinessFlagText('baseline_stale:custom'),
      'custom baseline old',
    );
  });

  test('readinessFlagText maps the fixed boundary flags', () {
    expect(TrendsCopy.readinessFlagText('temp_high'), 'temperature high');
    expect(TrendsCopy.readinessFlagText('temp_low'), 'temperature low');
    expect(TrendsCopy.readinessFlagText('load_spike'), 'load spike');
    expect(TrendsCopy.readinessFlagText('low_coverage'), 'low wear coverage');
  });

  test('readinessFlagText drops an unknown code', () {
    expect(TrendsCopy.readinessFlagText('made_up'), isNull);
    expect(TrendsCopy.readinessFlagText(''), isNull);
  });
}
