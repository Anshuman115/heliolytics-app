import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';

void main() {
  test('stress zones run pale, mid, ink and never take the day accent', () {
    for (final colors in [
      TdColors.lightOn,
      TdColors.lightOff,
      TdColors.darkOn,
      TdColors.darkOff,
    ]) {
      expect(
        [
          for (final zone in StressZone.values)
            stressZoneColor(colors, zone.index),
        ],
        [colors.dl, colors.df, colors.ink],
      );
    }
  });

  test('an index outside the three zones is an error, not a colour', () {
    expect(() => stressZoneColor(TdColors.lightOn, -1), throwsAssertionError);
    expect(() => stressZoneColor(TdColors.lightOn, 3), throwsAssertionError);
  });
}
