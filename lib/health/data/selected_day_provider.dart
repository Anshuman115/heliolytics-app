import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/core/day_key.dart';

final todayDayKeyProvider = Provider<String>((ref) => todayDayKey());
final selectedDayKeyProvider = StateProvider<String>(
  (ref) => ref.watch(todayDayKeyProvider),
);

bool isTodayDayKey(String? dayKey) => dayKey == todayDayKey();

void selectDay(WidgetRef ref, String dayKey) {
  ref.read(selectedDayKeyProvider.notifier).state = dayKey;
}

/// Next selectable day key; null when [delta] would pass IST today.
String? stepDayKey(String current, int delta, {DateTime? now}) {
  final next = shiftDayKey(current, delta);
  return next.compareTo(todayDayKey(now: now)) > 0 ? null : next;
}

