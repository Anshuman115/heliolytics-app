import 'package:flutter/material.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';

Future<String?> pickDay(BuildContext context, {required String dayKey}) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: DateUtils.dateOnly(dayKeyToDate(dayKey)),
    firstDate: DateTime(2020),
    lastDate: DateUtils.dateOnly(istToday()),
  );
  return picked == null ? null : dayKeyFor(picked);
}
