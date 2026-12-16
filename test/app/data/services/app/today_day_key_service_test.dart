import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';

/// 23:30 on 11 December 2026, IST.
final DateTime _beforeMidnight = DateTime.utc(2026, 12, 11, 18);

void main() {
  test('refresh moves today across the IST midnight and not before', () {
    var now = _beforeMidnight;
    final service = TodayDayKeyService(now: () => now);
    final seen = <String>[];
    service.today.listen(seen.add);
    expect(service.today.value, '2026-12-11');

    service.refresh();
    expect(seen, isEmpty);

    now = _beforeMidnight.add(const Duration(hours: 1));
    service.refresh();

    expect(service.today.value, '2026-12-12');
    expect(seen, ['2026-12-12']);
  });

  testWidgets('the midnight timer moves today without a refresh', (
    tester,
  ) async {
    var elapsed = Duration.zero;
    final service = TodayDayKeyService(now: () => _beforeMidnight.add(elapsed))
      ..onInit();
    addTearDown(service.onClose);

    await tester.pump(const Duration(minutes: 29));
    expect(service.today.value, '2026-12-11');

    elapsed = const Duration(minutes: 31);
    await tester.pump(const Duration(minutes: 2));

    expect(service.today.value, '2026-12-12');
  });
}
