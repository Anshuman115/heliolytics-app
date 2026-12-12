import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/modules/updates/views/updates_dots.dart';

void main() {
  test('thirty dots, each 3.33 percent', () {
    expect(updateFilledDots(null), 0);
    expect(updateFilledDots(0), 0);
    expect(updateFilledDots(0.62), 18);
    expect(updateFilledDots(1), 30);
    expect(updateFilledDots(1.4), 30);
  });

  test('a download fills the finished dots and rings the next', () {
    final kinds = updateDotKinds(UpdateDotsMode.downloading, 7 / 18);

    expect(kinds, hasLength(30));
    expect(kinds.where((kind) => kind == DotKind.good), hasLength(11));
    expect(kinds[11], DotKind.pending);
    expect(kinds.where((kind) => kind == DotKind.empty), hasLength(18));
  });

  test('a finished download has no pending dot left', () {
    final kinds = updateDotKinds(UpdateDotsMode.downloading, 1);

    expect(kinds.every((kind) => kind == DotKind.good), isTrue);
  });

  test('an install fills all thirty dots', () {
    final kinds = updateDotKinds(UpdateDotsMode.installing, null);

    expect(kinds, hasLength(30));
    expect(kinds.every((kind) => kind == DotKind.good), isTrue);
  });

  test('a stopped download rings the dot it stopped on', () {
    final kinds = updateDotKinds(UpdateDotsMode.failed, 7 / 18);

    expect(kinds[10], DotKind.good);
    expect(kinds[11], DotKind.pending);
    expect(kinds[12], DotKind.empty);
  });

  test('a running check draws thirty low dots', () {
    final kinds = updateDotKinds(UpdateDotsMode.checking, 0.62);

    expect(kinds.every((kind) => kind == DotKind.low), isTrue);
  });
}
