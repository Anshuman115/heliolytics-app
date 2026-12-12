import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/backup_status.dart';
import 'package:heliolytics/app/data/models/export_job.dart';

Map<String, dynamic> _fixture() =>
    jsonDecode(
          File('assets/fixtures/routes/export-job.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

ExportJob _job({
  ExportState? state = ExportState.ready,
  bool? lastOk,
  int percent = 100,
  int tableCount = 31,
}) {
  final runs = lastOk == null
      ? <Map<String, dynamic>>[]
      : [
          {
            'at': '2026-12-05T03:00:00Z',
            'ok': lastOk,
            'errorCode': lastOk ? null : 'folder_missing',
            'records': 120000,
            'settings': 12,
            'skipped': 0,
          },
        ];
  return ExportJob.fromJson({
    'jobId': 'exp_01',
    'state': state?.name,
    'percent': percent,
    'tableCount': tableCount,
    'runs30': runs,
  });
}

void main() {
  group('ExportJob', () {
    test('parses the ready job and its copy history', () {
      final job = ExportJob.fromJson(_fixture());

      expect(job.jobId, 'exp_01');
      expect(job.state, ExportState.ready);
      expect(job.percent, 100);
      expect(job.tableCount, 31);
      expect(job.tables.take(3), ['heart_rate', 'sleep_session', 'stress']);
      expect(job.tables, hasLength(31));
      expect(job.url, 'https://example.invalid/export-exp_01.zip');
      expect(job.error, isNull);
      expect(job.runs30, hasLength(6));
    });

    test('counts the saved and missed days and lists the copies', () {
      final job = ExportJob.fromJson(_fixture());

      expect(job.savedCount, 5);
      expect(job.missedCount, 1);
      expect(job.copies, hasLength(5));
      expect(job.lastRun!.ok, isTrue);
      expect(job.runs30.last.ok, isFalse);
      expect(job.runs30.last.errorCode, 'folder_missing');
      expect(job.lastCopy!.at, DateTime.utc(2026, 12, 5, 3));
    });

    test('names a copy by its IST day and reads its size and tables', () {
      final job = ExportJob.fromJson(_fixture());

      expect(job.lastCopy!.fileName, 'hl-2026-12-05.zip');
      expect(job.lastCopyFileName, 'hl-2026-12-05.zip');
      expect(job.lastCopy!.sizeBytes, 14200000);
      expect(job.lastCopy!.tableCount, 31);
      expect(job.lastCopyBytes, 14200000);
    });

    test('packing progress counts finished tables from the percent', () {
      expect(_job(percent: 62).packedTables, 19);
      expect(_job(percent: 100).packedTables, 31);
      expect(_job(percent: 0).packedTables, 0);
      expect(_job(percent: 140).packedTables, 31);
      expect(_job(tableCount: 0).packedTables, 0);
    });

    test('a state this build does not know parses as null', () {
      final job = ExportJob.fromJson({
        'jobId': 'exp_02',
        'state': 'queued',
        'percent': 0,
        'tableCount': 0,
        'tables': <String>[],
        'error': null,
        'runs30': <Map<String, dynamic>>[],
      });

      expect(job.state, isNull);
      expect(job.isRunning, isFalse);
      expect(job.isFailed, isFalse);
      expect(job.lastRun, isNull);
      expect(job.lastCopy, isNull);
      expect(job.lastCopyFileName, isNull);
    });

    test('round trips the fixture without losing a key', () {
      final job = ExportJob.fromJson(_fixture());

      expect(ExportJob.fromJson(job.toJson()).toJson(), job.toJson());
    });
  });

  group('BackupStatus', () {
    test('a phone without a folder needs a fix', () {
      const status = BackupStatus(job: null, folder: null);

      expect(status.hasFolder, isFalse);
      expect(status.backedUp, isFalse);
      expect(status.needsFix, isTrue);
    });

    test('a folder and a written last run is backed up', () {
      final status = BackupStatus(
        job: _job(lastOk: true),
        folder: 'Documents/Heliolytics',
      );

      expect(status.lastRun!.ok, isTrue);
      expect(status.backedUp, isTrue);
      expect(status.needsFix, isFalse);
    });

    test('a failed last run needs a fix', () {
      final status = BackupStatus(
        job: _job(lastOk: false),
        folder: 'Documents/Heliolytics',
      );

      expect(status.backedUp, isFalse);
      expect(status.needsFix, isTrue);
    });

    test('a folder set with no run yet is not a fix', () {
      final status = BackupStatus(job: _job(), folder: 'Documents/Heliolytics');

      expect(status.lastRun, isNull);
      expect(status.backedUp, isFalse);
      expect(status.needsFix, isFalse);
    });
  });
}
