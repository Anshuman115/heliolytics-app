import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';

/// A day key service whose today is [dayKey], on a clock that never moves.
TodayDayKeyService fixedToday(String dayKey) =>
    TodayDayKeyService(now: () => dayKeyToDate(dayKey));
