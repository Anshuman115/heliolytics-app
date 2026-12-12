import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';

void main() {
  group('dotKindForBand', () {
    test('a good band is a filled dot', () {
      expect(dotKindForBand(ReadinessBand.good), DotKind.good);
    });

    test('a fair band is a ringed dot', () {
      expect(dotKindForBand(ReadinessBand.fair), DotKind.fair);
    });

    test('a low band is a haloed dot', () {
      expect(dotKindForBand(ReadinessBand.low), DotKind.low);
    });

    test('no band is a hollow dot', () {
      expect(dotKindForBand(null), DotKind.empty);
    });

    test('the strip and the detail chart share one shape per band', () {
      expect(ReadinessBand.values.map(dotKindForBand), DotKind.values.take(3));
    });
  });
}
