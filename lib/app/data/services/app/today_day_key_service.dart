import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';

/// Today's IST day key, kept current.
///
/// [today] moves at the next IST midnight. A timer can stall while the app is
/// suspended, so the lifecycle scope also calls [refresh] on resume. Pages
/// that hold today's day listen to [today] and reload when it moves.
class TodayDayKeyService extends GetxService {
  TodayDayKeyService({DateTime Function()? now}) : _now = now ?? DateTime.now {
    today = todayDayKey(now: _now()).obs;
  }

  final DateTime Function() _now;
  Timer? _midnight;

  /// The IST day key of now.
  late final RxString today;

  @override
  void onInit() {
    super.onInit();
    _arm();
  }

  @override
  void onClose() {
    _midnight?.cancel();
    super.onClose();
  }

  /// Takes the day key of now and, once the service runs, waits for the next
  /// midnight from here. A new day moves [today].
  void refresh() {
    final key = todayDayKey(now: _now());
    if (key != today.value) today.value = key;
    if (_midnight != null) _arm();
  }

  void _arm() {
    _midnight?.cancel();
    final now = _now();
    final nextMidnight = istToday(
      now: now,
    ).add(const Duration(days: 1, seconds: -istOffsetSec));
    _midnight = Timer(nextMidnight.difference(now.toUtc()), refresh);
  }
}
