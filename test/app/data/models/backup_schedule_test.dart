import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/backup_schedule.dart';

void main() {
  group('BackupSchedule', () {
    test('the daily copy runs at 03:00 and keeps seven copies', () {
      expect(BackupSchedule.dailyHour, 3);
      expect(BackupSchedule.keepCopies, 7);
      expect(BackupSchedule.historyDays, 30);
    });

    test('the next run today comes at 03:00', () {
      expect(
        BackupSchedule.nextRunAt(DateTime.utc(2026, 12, 5, 2, 30)),
        DateTime.utc(2026, 12, 5, 3),
      );
    });

    test('a run due exactly now waits for tomorrow', () {
      expect(
        BackupSchedule.nextRunAt(DateTime.utc(2026, 12, 5, 3)),
        DateTime.utc(2026, 12, 6, 3),
      );
    });

    test('an evening check finds tomorrow morning', () {
      expect(
        BackupSchedule.nextRunAt(DateTime.utc(2026, 12, 5, 23, 10)),
        DateTime.utc(2026, 12, 6, 3),
      );
    });
  });
}
