import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_log.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

/// Fetches every production record type over a connected [client] and returns
/// the finished session in memory. Throws [BandLinkDisconnectedException] when
/// the strap drops mid-fetch; any other per-type failure is recorded in the
/// catalog and the fetch continues.
Future<SyncPayload> fetchSession({
  required BandLinkPort client,
  required String? deviceMac,
  required SyncWindowPlan plan,
  HealthConfigSnapshot? strapConfig,
}) async {
  final startedAt = DateTime.now().toUtc();
  final entries = <DumpEntry>[];
  final rawByCode = <String, Uint8List>{};
  final incompleteTypes = <String, TypeFetchOutcome>{};

  for (var i = 0; i < productionRecordTypes.length; i++) {
    final type = productionRecordTypes[i];
    syncLog('Fetching ${type.key} (${type.label}) ...');
    try {
      final fetched = await client.fetchCode(
        type.code,
        SyncWindow.sinceForType(plan, type.key),
      );
      final entry = _entryFor(type, fetched);
      if (fetched.outcome != TypeFetchOutcome.complete) {
        incompleteTypes[type.key] = fetched.outcome;
      }
      entries.add(entry);
      if (entry.status == DumpStatus.ok) rawByCode[type.key] = fetched.raw;
      if (fetched.outcome == TypeFetchOutcome.fastCharge) {
        for (final rest in productionRecordTypes.skip(i + 1)) {
          entries.add(_unfetched(rest));
          incompleteTypes[rest.key] = TypeFetchOutcome.fastCharge;
        }
        break;
      }
    } on BandLinkDisconnectedException {
      rethrow;
    } catch (e) {
      syncLog('  ✗ ${type.key}: ERROR — $e');
      entries.add(_unfetched(type));
    }
  }

  int count(DumpStatus status) =>
      entries.where((entry) => entry.status == status).length;
  syncLog(
    '═══ DONE ═══  ${count(DumpStatus.ok)} ok  '
    '${count(DumpStatus.empty)} empty  ${count(DumpStatus.rejected)} rejected',
  );

  final sessionId = startedAt.microsecondsSinceEpoch.toString();
  return SyncPayload(
    session: Session(
      sessionId: sessionId,
      startedAt: startedAt,
      endedAt: DateTime.now().toUtc(),
      deviceMac: deviceMac,
      batteryPercent: client.batteryPercent,
    ),
    catalog: SessionCatalog(
      chunked: List.unmodifiable(entries),
      strapConfig: strapConfig,
    ),
    rawByCode: Map.unmodifiable(rawByCode),
    incompleteTypes: Map.unmodifiable(incompleteTypes),
  );
}

DumpEntry _entryFor(StrapRecordType type, TypeFetchResult fetched) {
  final raw = fetched.raw;
  switch (fetched.outcome) {
    case TypeFetchOutcome.disconnected:
      throw const BandLinkDisconnectedException();
    case TypeFetchOutcome.timedOut:
      syncLog('  ✗ ${type.key}: timed out');
      return _unfetched(type);
    case TypeFetchOutcome.complete:
      break;
    case TypeFetchOutcome.refused:
    case TypeFetchOutcome.malformed:
    case TypeFetchOutcome.badPage:
    case TypeFetchOutcome.cyclic:
    case TypeFetchOutcome.fastCharge:
    case TypeFetchOutcome.pageBudget:
    case TypeFetchOutcome.writeFailed:
      if (raw.isEmpty) {
        syncLog('  ✗ ${type.key}: ${fetched.outcome.name}');
        final refusal =
            fetched.outcome == TypeFetchOutcome.refused ||
            fetched.outcome == TypeFetchOutcome.malformed;
        return refusal
            ? _entry(type, fetched, DumpStatus.rejected)
            : _unfetched(type);
      }
      syncLog(
        '  ⚠ ${type.key}: incomplete (${fetched.outcome.name}), '
        '${raw.length} bytes kept',
      );
      return _okEntry(type, fetched);
  }
  final DumpStatus status;
  if (raw.isNotEmpty) {
    status = DumpStatus.ok;
    syncLog('  ✓ ${type.key}: ${raw.length} bytes');
  } else if (fetched.expected < 0) {
    status = DumpStatus.rejected;
    syncLog('  — ${type.key}: rejected');
  } else {
    status = DumpStatus.empty;
    syncLog('  — ${type.key}: empty');
  }
  return _entry(type, fetched, status);
}

DumpEntry _okEntry(StrapRecordType type, TypeFetchResult fetched) =>
    _entry(type, fetched, DumpStatus.ok);

DumpEntry _entry(
  StrapRecordType type,
  TypeFetchResult fetched,
  DumpStatus status,
) {
  final raw = fetched.raw;
  return DumpEntry(
    code: type.key,
    status: status,
    // Catalog `samples` has always been bytes / 4 whatever the record size;
    // kept so catalog.json values do not change.
    samples: raw.length ~/ 4,
    bytes: raw.length,
    file: type.rawFileName,
    roundStart: fetched.roundStart,
    roundSegments: fetched.roundSegments,
  );
}

DumpEntry _unfetched(StrapRecordType type) =>
    DumpEntry(code: type.key, status: DumpStatus.unknown, samples: 0, bytes: 0);
