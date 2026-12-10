import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';

/// Today's IST day key; re-evaluates at the next IST midnight, which also
/// resets [selectedDayKeyProvider] to the new day. Timers can stall while the
/// app is suspended, so the lifecycle scope also calls [refreshTodayDayKey].
final todayDayKeyProvider = Provider<String>((ref) {
  final nextMidnight = istToday()
      .add(const Duration(days: 1))
      .subtract(const Duration(seconds: istOffsetSec));
  final timer = Timer(
    nextMidnight.difference(DateTime.now().toUtc()),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return todayDayKey();
});

void refreshTodayDayKey(WidgetRef ref) {
  if (ref.read(todayDayKeyProvider) != todayDayKey()) {
    ref.invalidate(todayDayKeyProvider);
  }
}

final selectedDayKeyProvider = StateProvider<String>(
  (ref) => ref.watch(todayDayKeyProvider),
);

bool isTodayDayKey(String? dayKey) => dayKey == todayDayKey();

void selectDay(WidgetRef ref, String dayKey) {
  ref.read(selectedDayKeyProvider.notifier).state = dayKey;
}

String? stepDayKey(String current, int delta, {DateTime? now}) {
  final next = shiftDayKey(current, delta);
  return next.compareTo(todayDayKey(now: now)) > 0 ? null : next;
}

