import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('the last sync per kind round trips', () async {
    await openMemorySettings();
    final storage = SyncKindsStorage(await SettingsStore.open());
    final at = DateTime.utc(2026, 12, 10, 9);
    final entries = [
      for (final kind in SyncKind.values)
        switch (kind) {
          SyncKind.heartRate => SyncKindEntry(
            kind: kind,
            status: SyncKindStatus.done,
            bytes: 8,
            rows: 7,
            uploadStatus: IngestStatus.accepted,
            lastGoodAt: at,
          ),
          SyncKind.stress => SyncKindEntry(
            kind: kind,
            status: SyncKindStatus.failed,
            fetchOutcome: TypeFetchOutcome.refused,
            rejected: true,
          ),
          _ => SyncKindEntry(kind: kind),
        },
    ];

    await storage.save(SyncKindsSnapshot(entries, hasRun: true));

    final loaded = await SyncKindsStorage(await SettingsStore.open()).load();
    expect(loaded, isNotNull);
    expect(loaded!.hasRun, isTrue);
    final heart = loaded.entryOf(SyncKind.heartRate);
    expect(heart.status, SyncKindStatus.done);
    expect(heart.bytes, 8);
    expect(heart.rows, 7);
    expect(heart.uploadStatus, IngestStatus.accepted);
    expect(heart.lastGoodAt, at);
    final stress = loaded.entryOf(SyncKind.stress);
    expect(stress.status, SyncKindStatus.failed);
    expect(stress.fetchOutcome, TypeFetchOutcome.refused);
    expect(stress.rejected, isTrue);
    expect(loaded.entryOf(SyncKind.sleep).status, SyncKindStatus.waiting);
    expect(loaded.entryOf(SyncKind.sleep).lastGoodAt, isNull);
  });

  test('the clocks of each kind round trip', () async {
    final storage = SyncKindsStorage(await openMemorySettings());
    final checked = DateTime.utc(2026, 12, 10, 9);
    final sample = DateTime.utc(2026, 12, 10, 8, 45);
    final failed = DateTime.utc(2026, 12, 9, 9);
    await storage.save(
      SyncKindsSnapshot([
        for (final kind in SyncKind.values)
          kind == SyncKind.sleep
              ? SyncKindEntry(
                  kind: kind,
                  lastCheckedAt: checked,
                  newestSampleAt: sample,
                  lastError: 'timedOut',
                  lastErrorAt: failed,
                )
              : SyncKindEntry(kind: kind),
      ], hasRun: false),
    );

    final loaded = (await storage.load())!;

    final sleep = loaded.entryOf(SyncKind.sleep);
    expect(sleep.lastCheckedAt, checked);
    expect(sleep.newestSampleAt, sample);
    expect(sleep.lastError, 'timedOut');
    expect(sleep.lastErrorAt, failed);
    expect(sleep.lastGoodAt, isNull);
    final other = loaded.entryOf(SyncKind.stress);
    expect(other.lastCheckedAt, isNull);
    expect(other.newestSampleAt, isNull);
    expect(other.lastError, isNull);
  });

  test('a value saved before the clocks existed still loads', () async {
    final settings = await openMemorySettings({
      SyncKindsStorage.storageKey:
          '{"heartRate":{"status":"done","lastGoodAt":"2026-12-10T09:00:00.000Z",'
          '"bytes":8,"rows":7,"upload":"accepted"}}',
    });

    final loaded = (await SyncKindsStorage(settings).load())!;

    final heart = loaded.entryOf(SyncKind.heartRate);
    expect(heart.status, SyncKindStatus.done);
    expect(heart.rows, 7);
    expect(heart.lastGoodAt, DateTime.utc(2026, 12, 10, 9));
    expect(heart.lastCheckedAt, isNull);
    expect(heart.newestSampleAt, isNull);
    expect(heart.lastError, isNull);
    expect(loaded.entryOf(SyncKind.sleep).status, SyncKindStatus.waiting);
  });

  test('a kind that was never synced stays empty', () async {
    final storage = SyncKindsStorage(await openMemorySettings());

    expect(await storage.load(), isNull);

    await storage.save(SyncKindsSnapshot.initial());

    expect(await storage.load(), isNull);
  });
}
