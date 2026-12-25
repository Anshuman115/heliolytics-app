import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/link/strap_yielder.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_window.dart';

import '../../../../support/getx_test_helpers.dart';

/// A mock that fails the test on any call.
class _Forbidden extends Mock {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    fail('Unexpected call: ${invocation.memberName}');
  }
}

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _ForbiddenSync extends _Forbidden
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class _ForbiddenCloud extends _Forbidden
    with _ServiceLifecycle
    implements CloudSyncRepository {}

TypeFetchResult _result(
  TypeFetchOutcome outcome, {
  List<int> bytes = const [],
  List<SyncPageAnchor> pages = const [],
}) => (
  raw: Uint8List.fromList(bytes),
  expected: bytes.length,
  outcome: outcome,
  roundStart: null,
  roundSegments: pages,
);

/// A strap that answers each type from a script. Any member the dump has no
/// business calling (a clock write, a control write) throws.
class _ScriptedLink extends Fake implements BandLink {
  _ScriptedLink({
    this.script = const {},
    this.advertised,
    this.probe = const [],
    this.afterFetch,
  });

  final Map<int, TypeFetchResult> script;
  final StrapAdvertisedTypes? advertised;
  final List<ProbeEntry> probe;

  /// Runs after each fetch has answered; the stop test asks to stop here.
  final void Function(int code)? afterFetch;

  final fetched = <int>[];
  final since = <int, DateTime>{};
  var endpointListReads = 0;

  @override
  int? batteryPercent = 61;

  @override
  StrapFeatureBits? featureBits;

  @override
  void Function(String)? logTap;

  @override
  void Function(int code, int round, int bytes)? onPageAccepted;

  @override
  List<ProbeEntry> get probeEntries => probe;

  @override
  List<int> takePushedTypes() => const [];

  @override
  bool offersEndpoint(int endpoint) => false;

  /// The sleep module answers version 2, so 0x42 is read; the PAI module does
  /// not answer, so the PAI job is skipped.
  @override
  Future<int> moduleVersion(int endpoint) async =>
      endpoint == sleepEndpoint ? 2 : 0;

  @override
  Future<StrapAdvertisedTypes?> readAdvertisedTypes({
    Duration timeout = const Duration(seconds: 5),
  }) async => advertised;

  @override
  Future<StrapEndpointList?> readEndpointList({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    endpointListReads++;
    return null;
  }

  @override
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
    void Function(DateTime cursor)? onCursor,
  }) async {
    fetched.add(code);
    this.since[code] = since;
    final result = script[code] ?? _result(TypeFetchOutcome.complete);
    if (result.raw.isNotEmpty) onPageAccepted?.call(code, 1, result.raw.length);
    afterFetch?.call(code);
    return result;
  }

  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) async {
    fetched.add(code);
    this.since[code] = since;
    return _result(TypeFetchOutcome.complete);
  }
}

class _ScriptedSession extends Fake implements BandSessionService {
  _ScriptedSession(this.link);

  final _ScriptedLink link;
  BandUnavailable? unavailable;
  BandSessionOp? op;
  var held = false;

  @override
  Future<String?> savedStrapMac() async => 'AA:BB:CC:DD:EE:FF';

  @override
  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) async {
    final refusal = unavailable;
    if (refusal != null) throw refusal;
    this.op = op;
    held = true;
    try {
      return await body(link);
    } finally {
      held = false;
    }
  }
}

class _Yielder implements StrapYielder {
  int pauses = 0;

  @override
  bool get canYieldNow => true;

  @override
  Future<T> yieldFor<T>(Future<T> Function() op) {
    pauses++;
    return op();
  }
}

void main() {
  late Directory docs;
  final started = DateTime.utc(2026, 12, 13, 9, 30);

  setUp(() async {
    docs = await Directory.systemTemp.createTemp('strap_dump_test');
    addTearDown(() async {
      if (await docs.exists()) await docs.delete(recursive: true);
    });
  });
  tearDown(resetGetx);

  StrapDumpService serviceFor(
    _ScriptedSession session, {
    void Function()? onDocsRead,
  }) => StrapDumpService(
    band: session,
    appVersion: () => '1.0.2+3',
    documentsDir: () async {
      onDocsRead?.call();
      return docs;
    },
    now: () => started,
  );

  Future<Archive> openZip(DumpResult result) async =>
      ZipDecoder().decodeBytes(await File(result.zipPath).readAsBytes());

  Map<String, dynamic> manifestOf(Archive zip) =>
      jsonDecode(utf8.decode(zip.findFile('manifest.json')!.content))
          as Map<String, dynamic>;

  Map<String, dynamic> typeOf(Map<String, dynamic> manifest, String code) =>
      (manifest['types'] as List).cast<Map<String, dynamic>>().firstWhere(
        (t) => t['code'] == code,
      );

  final page = [
    SyncPageAnchor(
      byteOffset: 0,
      roundStart: DateTime.utc(2026, 7, 26, 8),
      status: 1,
      size: 3,
    ),
  ];

  test('saves every part and a manifest with one outcome per type', () async {
    final probe = [
      ProbeEntry(
        kind: ProbeKind.historyVersion,
        receivedAt: DateTime.utc(2026, 12, 13, 9, 29),
        bytes: Uint8List.fromList([0x10, 0x00, 0x01]),
      ),
    ];
    final link = _ScriptedLink(
      script: {
        0x01: _result(
          TypeFetchOutcome.complete,
          bytes: List.filled(12, 1),
          pages: page,
        ),
        0x48: _result(TypeFetchOutcome.refused),
        0x49: _result(TypeFetchOutcome.badPage, bytes: [7, 8]),
      },
      advertised: StrapAdvertisedTypes.fromReply(
        Uint8List.fromList([
          0x10, 0x00, 0x01, 0x02, 0x00, 0x03, 0x00, //
          0x01, 0x00, 0x48, 0x00, 0x49, 0x00,
        ]),
      ),
      probe: probe,
    );
    final result = await serviceFor(_ScriptedSession(link)).run();

    final zip = await openZip(result);
    expect(zip.files.map((f) => f.name).toSet(), {
      '0x01_raw.bin',
      '0x49_raw.bin',
      'probe_raw.bin',
      'manifest.json',
    });
    expect(zip.findFile('0x01_raw.bin')!.content, List.filled(12, 1));
    expect(zip.findFile('0x49_raw.bin')!.content, [7, 8]);
    expect(
      utf8.decode(zip.findFile('probe_raw.bin')!.content),
      utf8.decode(encodeProbePart(probe)),
    );

    final manifest = manifestOf(zip);
    expect(manifest['mac'], 'AA:BB:CC:DD:EE:FF');
    expect(manifest['appVersion'], '1.0.2+3');
    expect(manifest['startedAt'], '2026-12-13T09:30:00.000Z');
    expect(manifest['endedAt'], '2026-12-13T09:30:00.000Z');
    expect(manifest['plan'], 'first-sync');
    expect(manifest['since'], historyStart.toUtc().toIso8601String());
    expect(manifest['batteryPercent'], 61);
    expect(manifest['stop'], isNull);
    expect(manifest['totalBytes'], 12 + 2 + encodeProbePart(probe).length);
    expect((manifest['parts'] as Map).keys.toSet(), {
      '0x01_raw.bin',
      '0x49_raw.bin',
      'probe_raw.bin',
    });

    final hr = typeOf(manifest, '0x01');
    expect(hr['outcome'], 'complete');
    expect(hr['bytes'], 12);
    expect(hr['file'], '0x01_raw.bin');
    expect(hr['pages'], hasLength(1));
    expect((hr['pages'] as List).single, containsPair('byteOffset', 0));
    expect((hr['pages'] as List).single, containsPair('size', 3));
    expect(hr['cursor'], '2026-07-26T08:03:00.000Z');
    expect(hr['since'], historyStart.toUtc().toIso8601String());
    expect(hr['requestedAt'], '2026-12-13T09:30:00.000Z');

    final refused = typeOf(manifest, '0x48');
    expect(refused['outcome'], 'refused');
    expect(refused['reason'], 'refused');
    expect(refused['bytes'], 0);
    expect(refused.containsKey('file'), isFalse);

    final cut = typeOf(manifest, '0x49');
    expect(cut['outcome'], 'truncated');
    expect(cut['reason'], 'badPage');
    expect(cut['bytes'], 2);
    expect(cut['file'], '0x49_raw.bin');
    expect(cut.containsKey('cursor'), isFalse);

    final missing = typeOf(manifest, '0x13');
    expect(missing['outcome'], 'missing');
    expect(missing['bytes'], 0);
    expect(missing.containsKey('since'), isFalse);

    expect(result.stop, isNull);
    expect(result.cutShort.map((t) => t.code), ['0x48', '0x49']);
    expect(result.codeBytes, {'0x01': 12, '0x49': 2});
  });

  test('an unreadable advertised list asks for every table type', () async {
    final link = _ScriptedLink();
    final result = await serviceFor(_ScriptedSession(link)).run();

    final manifest = manifestOf(await openZip(result));
    final codes = [for (final t in manifest['types'] as List) t['code']];
    expect(codes, strapRecordTypes.map((type) => type.key).toList());
    expect(codes, containsAll(['0x4C', '0x55', '0x57', '0x58']));
    expect(link.fetched, contains(0x58));
    expect(manifest['advertised'], isNull);
    expect(result.typesOffered, isNull);
  });

  test('reads dump-only and unknown advertised types into the zip', () async {
    final link = _ScriptedLink(
      script: {
        0x01: _result(TypeFetchOutcome.complete, bytes: [1, 2, 3, 4]),
        0x58: _result(TypeFetchOutcome.complete, bytes: [5, 6]),
        0x5A: _result(TypeFetchOutcome.complete, bytes: [7, 8, 9]),
      },
      advertised: StrapAdvertisedTypes.fromReply(
        Uint8List.fromList([
          0x10, 0x00, 0x01, 0x02, 0x00, 0x03, 0x00, //
          0x01, 0x00, 0x58, 0x00, 0x5A, 0x00,
        ]),
      ),
    );
    final result = await serviceFor(_ScriptedSession(link)).run();

    expect(link.fetched, containsAll([0x01, 0x58, 0x5A]));
    expect(link.since[0x5A], historyStart);
    final zip = await openZip(result);
    expect(zip.findFile('0x58_raw.bin')!.content, [5, 6]);
    expect(zip.findFile('0x5A_raw.bin')!.content, [7, 8, 9]);
    final manifest = manifestOf(zip);
    expect(manifest['advertised'], ['0x01', '0x58', '0x5A']);
    expect(typeOf(manifest, '0x58')['outcome'], 'complete');
    final unknown = typeOf(manifest, '0x5A');
    expect(unknown['label'], 'Unknown');
    expect(unknown['outcome'], 'complete');
    expect(unknown['file'], '0x5A_raw.bin');
    expect(unknown['bytes'], 3);
    expect(result.typesOffered, 3);
    expect(result.typesRead, 3);
    expect(result.zipBytes, File(result.zipPath).lengthSync());
  });

  test(
    'a dump runs past 30 minutes on a fake clock and reads every type',
    () async {
      var clock = started;
      final link = _ScriptedLink(
        script: {
          for (final type in strapRecordTypes)
            type.code: _result(TypeFetchOutcome.complete, bytes: [1]),
        },
        afterFetch: (_) => clock = clock.add(const Duration(minutes: 20)),
      );
      final result = await StrapDumpService(
        band: _ScriptedSession(link),
        appVersion: () => '1.0.2+3',
        documentsDir: () async => docs,
        now: () => clock,
      ).run();

      expect(
        result.endedAt.difference(result.startedAt).inMinutes,
        greaterThan(30),
      );
      expect(result.stop, isNull);
      expect(
        result.types.every((t) => t.outcome == DumpTypeOutcome.complete),
        isTrue,
      );
      expect(result.typesRead, strapRecordTypes.length);
    },
  );

  test(
    'asks every type from the first-sync floor and reads no coverage',
    () async {
      final link = _ScriptedLink();
      await serviceFor(_ScriptedSession(link)).run();

      expect(link.fetched, isNotEmpty);
      // 0x2C always starts at local midnight; every other type at the floor.
      expect(
        {
          for (final e in link.since.entries)
            if (e.key != 0x2C) e.value,
        },
        {historyStart},
      );
      expect(link.endpointListReads, 1);
    },
  );

  test('pauses band alerts for the read', () async {
    final session = _ScriptedSession(_ScriptedLink());
    final alerts = _Yielder();

    await StrapDumpService(
      band: session,
      alerts: alerts,
      appVersion: () => '1.0.2+3',
      documentsDir: () async => docs,
      now: () => started,
    ).run();

    expect(alerts.pauses, 1);
  });

  test('holds the dump lease from the first read to the zip', () async {
    late _ScriptedSession session;
    final link = _ScriptedLink(afterFetch: (_) => expect(session.held, isTrue));
    session = _ScriptedSession(link);
    var heldWhenZipping = false;
    final result = await serviceFor(
      session,
      onDocsRead: () => heldWhenZipping = session.held,
    ).run();

    expect(session.op, BandSessionOp.dump);
    expect(heldWhenZipping, isTrue);
    expect(session.held, isFalse);
    expect(File(result.zipPath).existsSync(), isTrue);
  });

  test('a busy strap throws before anything is read or saved', () async {
    final link = _ScriptedLink();
    final session = _ScriptedSession(link)
      ..unavailable = const BandUnavailable('Wait for the current sync');

    await expectLater(
      serviceFor(session).run(),
      throwsA(
        isA<BandUnavailable>().having((e) => e.failure, 'failure', isNull),
      ),
    );
    expect(link.fetched, isEmpty);
    expect(docs.listSync(), isEmpty);
  });

  test(
    'a dropped link keeps the bytes read and names where it stopped',
    () async {
      final link = _ScriptedLink(
        script: {
          0x01: _result(TypeFetchOutcome.complete, bytes: [1, 2, 3, 4]),
          0x49: _result(TypeFetchOutcome.disconnected, bytes: [9, 9, 9]),
        },
      );
      final result = await serviceFor(_ScriptedSession(link)).run();

      expect(result.stop?.reason, DumpStopReason.disconnected);
      expect(result.stop?.atType, '0x49');
      final zip = await openZip(result);
      expect(zip.findFile('0x01_raw.bin')!.content, [1, 2, 3, 4]);
      expect(zip.findFile('0x49_raw.bin')!.content, [9, 9, 9]);
      final manifest = manifestOf(zip);
      expect(manifest['stop'], {'reason': 'disconnected', 'atType': '0x49'});
      expect(typeOf(manifest, '0x01')['outcome'], 'complete');
      expect(typeOf(manifest, '0x49')['outcome'], 'truncated');
      expect(typeOf(manifest, '0x49')['reason'], 'disconnected');
      expect(typeOf(manifest, '0x49')['bytes'], 3);
      // Types after the drop were never asked for.
      expect(link.fetched.last, 0x49);
      expect(typeOf(manifest, '0x13')['outcome'], 'truncated');
      expect(typeOf(manifest, '0x13')['reason'], 'disconnected');
      expect(typeOf(manifest, '0x13')['bytes'], 0);
    },
  );

  test('fast charge ends the dump with the types it skipped marked', () async {
    final link = _ScriptedLink(
      script: {
        0x49: _result(TypeFetchOutcome.fastCharge, bytes: [5]),
      },
    );
    final result = await serviceFor(_ScriptedSession(link)).run();

    expect(result.stop?.reason, DumpStopReason.fastCharge);
    expect(result.stop?.atType, '0x49');
    final manifest = manifestOf(await openZip(result));
    expect(typeOf(manifest, '0x49')['outcome'], 'truncated');
    expect(typeOf(manifest, '0x49')['reason'], 'fastCharge');
    expect(typeOf(manifest, '0x49')['bytes'], 1);
    expect(typeOf(manifest, '0x13')['reason'], 'fastCharge');
    expect(manifest['stop'], {'reason': 'fastCharge', 'atType': '0x49'});
  });

  test(
    'stop ends the dump at the next type and still writes the zip',
    () async {
      late StrapDumpService service;
      final link = _ScriptedLink(
        script: {
          0x01: _result(TypeFetchOutcome.complete, bytes: [1, 2]),
        },
        afterFetch: (code) {
          if (code == 0x01) service.stop();
        },
      );
      service = serviceFor(_ScriptedSession(link));
      final result = await service.run();

      expect(result.stop?.reason, DumpStopReason.userStopped);
      // The workout pair follows 0x01: it is the type that was not read.
      final stoppedAt = result.stop?.atType;
      expect(link.fetched.last, 0x01);
      expect(stoppedAt, isNot('0x01'));
      final manifest = manifestOf(await openZip(result));
      expect(typeOf(manifest, '0x01')['outcome'], 'complete');
      expect(typeOf(manifest, stoppedAt!)['reason'], 'userStopped');
      expect(typeOf(manifest, stoppedAt)['outcome'], 'truncated');
    },
  );

  test('progress counts types, accepted bytes and the current type', () async {
    final link = _ScriptedLink(
      script: {
        0x01: _result(TypeFetchOutcome.complete, bytes: [1, 2, 3, 4]),
      },
    );
    final seen = <DumpProgress>[];
    await serviceFor(_ScriptedSession(link)).run(onProgress: seen.add);

    expect(seen.first.typesDone, 0);
    expect(seen.first.typesTotal, greaterThan(0));
    expect(seen.last.typesDone, seen.last.typesTotal);
    expect(seen.last.bytes, 4);
    expect(
      seen.any((p) => p.code == '0x01' && p.page == 1 && p.bytes == 4),
      isTrue,
    );
  });

  test('makes no network, coverage, cursor or pending-upload call', () async {
    Get.put<SyncOrchestratorService>(_ForbiddenSync());
    Get.put<CloudSyncRepository>(_ForbiddenCloud());
    final link = _ScriptedLink(
      script: {
        0x01: _result(
          TypeFetchOutcome.complete,
          bytes: List.filled(12, 1),
          pages: page,
        ),
      },
    );
    final result = await serviceFor(_ScriptedSession(link)).run();

    // The scripted link throws on a clock write, a control write or anything
    // else outside the reads; reaching here means it saw only those.
    expect(link.fetched, contains(0x01));
    // The zip is the only thing left on the phone.
    final files = docs
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path)
        .toList();
    expect(files, [result.zipPath]);
  });

  test('a new dump replaces the zip of the one before', () async {
    final link = _ScriptedLink();
    final first = await serviceFor(_ScriptedSession(link)).run();
    final later = StrapDumpService(
      band: _ScriptedSession(link),
      appVersion: () => '1.0.2+3',
      documentsDir: () async => docs,
      now: () => started.add(const Duration(minutes: 5)),
    );
    final second = await later.run();

    expect(second.zipPath, isNot(first.zipPath));
    expect(File(first.zipPath).existsSync(), isFalse);
    expect(File(second.zipPath).existsSync(), isTrue);
  });

  test(
    'a zip that cannot be written fails the run and frees the lease',
    () async {
      final blocker = File('${docs.path}/blocked')..writeAsStringSync('x');
      final session = _ScriptedSession(_ScriptedLink());
      final service = StrapDumpService(
        band: session,
        appVersion: () => '1.0.2+3',
        documentsDir: () async => Directory(blocker.path),
        now: () => started,
      );

      await expectLater(service.run(), throwsA(isA<FileSystemException>()));
      expect(session.held, isFalse);
    },
  );
}
