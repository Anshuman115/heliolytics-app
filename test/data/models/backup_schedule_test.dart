import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/backup_schedule.dart';

void main() {
  group('BackupSchedule', () {
    test('the daily copy runs at 03:00 and keeps seven copies', () {
      expect(BackupSchedule.dailyHour, 3);
      expect(BackupSchedule.keepCopies, 7);
      expect(BackupSchedule.historyDays, 30);
    });

 });
}
