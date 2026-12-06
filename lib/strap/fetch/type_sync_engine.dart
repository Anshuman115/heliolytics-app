import 'dart:async';
import 'dart:typed_data';

import 'package:heliolytics/strap/fetch/activity_parser.dart';
import 'package:heliolytics/strap/fetch/record_types.dart';
import 'package:heliolytics/strap/fetch/band_link_port.dart';
import 'package:heliolytics/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/strap/fetch/huami_time.dart';

/// Huami activity-fetch over plaintext GATT (control 0x0004, data 0x0005).
/// Protocol: [0x01,type]+HuamiTime → meta reply [0x10,0x01,status,expected,date]
/// → [0x02] fetch → data on 0x0005 [counter,payload..] → [0x03,0x09] ack (keep).
class TypeSyncEngine {
  static const int _response = 0x10;
  static const int _cmdStartDate = 0x01;
  static const int _cmdFetchData = 0x02;
  static const int _cmdAck = 0x03;
  static const int _ackKeep = 0x09;

  final Future<void> Function(List<int>) writeControl;
  final void Function(String)? log;
  final DateTime Function() _now;

  _FetchJob? _job;
  bool _lost = false;

  TypeSyncEngine(this.writeControl, {this.log, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// Fetches [code] in rounds until the strap has nothing newer, [maxRounds]
  /// is reached, or [timeout] passes. On timeout the strap is told we are done
  /// so it is ready for the next code, and what arrived so far is returned.
  Future<TypeFetchResult> fetchType(
    int code,
    DateTime since, {
    required int maxRounds,
    required Duration timeout,
  }) {
    final job = _FetchJob(code, since, maxRounds);
    if (_lost) {
      return Future.value(job.result(TypeFetchOutcome.disconnected));
    }
    _job = job;
    _startRound();
    return job.completer.future.timeout(
      timeout,
      onTimeout: () {
        log?.call('  fetch 0x${code.toRadixString(16)} timed out');
        if (_job == job) _job = null;
        Future.sync(() => writeControl([_cmdAck, _ackKeep])).catchError(
          (Object e) => log?.call('  timeout ack failed: $e'),
        );
        return job.result(TypeFetchOutcome.timedOut);
      },
    );
  }

  void abortDisconnected() {
    _lost = true;
    _complete(TypeFetchOutcome.disconnected);
  }

  /// Writes [bytes] for [job]. A write error ends the job as `writeFailed`;
  /// [onWritten] runs once the write resolves, if the job is still current.
  void _write(_FetchJob job, List<int> bytes, {void Function()? onWritten}) {
    Future.sync(() => writeControl(bytes)).then<void>(
      (_) {
        if (_job == job) onWritten?.call();
      },
      onError: (Object e) {
        if (_job != job) return;
        log?.call('  control write failed: $e');
        _complete(TypeFetchOutcome.writeFailed);
      },
    );
  }

  /// Sends the final ACK and completes with [outcome] once it is written.
  void _closeWith(_FetchJob job, TypeFetchOutcome outcome) {
    job.phase = _Phase.closing;
    _write(job, [_cmdAck, _ackKeep], onWritten: () => _complete(outcome));
  }

  void _startRound() {
    final job = _job;
    if (job == null) return;
    job.data.clear();
    job.lastCounter = -1;
    job.rounds++;
    job.phase = _Phase.starting;
    log?.call(
      '  request round ${job.rounds}: 0x${job.code.toRadixString(16)} '
      'from ${job.since.toIso8601String()}',
    );
    final cmd = <int>[
      _cmdStartDate,
      job.code,
      ...HuamiTime.fromDateTime(job.since),
    ];
    _write(job, cmd);
  }

  void onControl(Uint8List p) {
    final job = _job;
    if (job == null) return;
    log?.call('  ctrl ${_hex(p)}');
    if (p.length < 3 || p[0] != _response) {
      log?.call('  control non-response: ${_hex(p)}');
      return;
    }
    final cmd = p[1];
    final status = p[2];
    if (cmd == _cmdStartDate) {
      if (job.phase != _Phase.starting) {
        log?.call('  stale start reply ignored');
        return;
      }
      if (status != 0x01) {
        _finish(
          'start rejected 0x${status.toRadixString(16)}',
          TypeFetchOutcome.refused,
        );
        return;
      }
      final parsed = HuamiTime.parseStartDate(p);
      if (parsed == null) {
        _finish('bad start reply', TypeFetchOutcome.malformed);
        return;
      }
      job.expected = parsed.expected;
      if (parsed.expected == 0) {
        log?.call('  round ${job.rounds}: expect 0 pkts');
        _closeWith(job, TypeFetchOutcome.complete);
        return;
      }
      final roundStart = parsed.start;
      if (roundStart == null) {
        _finish('missing start timestamp', TypeFetchOutcome.malformed);
        return;
      }
      job.roundStart = roundStart;
      job.firstRoundStart ??= roundStart;
      log?.call(
        '  round ${job.rounds}: expect ${parsed.expected} pkts '
        'since ${roundStart.toIso8601String()}',
      );
      job.phase = _Phase.fetching;
      _write(job, [_cmdFetchData]);
    } else if (cmd == _cmdFetchData) {
      if (job.phase != _Phase.fetching) {
        log?.call('  stale completion ignored');
        return;
      }
      if (status != 0x01) {
        _finish(
          'fetch failed 0x${status.toRadixString(16)}',
          TypeFetchOutcome.refused,
        );
        return;
      }
      _ackAndPage();
    }
  }

  void onData(Uint8List value) {
    final job = _job;
    if (job == null || value.isEmpty) return;
    if (job.phase != _Phase.fetching) {
      log?.call('  stale packet ignored');
      return;
    }
    final counter = value[0];
    if (job.lastCounter >= 0 && counter != ((job.lastCounter + 1) & 0xFF)) {
      log?.call(
        '  counter gap got=$counter exp=${(job.lastCounter + 1) & 0xFF}',
      );
    }
    job.lastCounter = counter;
    job.data.add(value.sublist(1));
  }

  void _ackAndPage() {
    final job = _job;
    if (job == null) return;
    final page = job.data.toBytes();
    if (page.isNotEmpty) {
      job.segments.add(
        SyncPageAnchor(
          byteOffset: job.allRaw.length,
          roundStart: job.roundStart,
        ),
      );
    }
    job.allRaw.add(page);
    log?.call('  round ${job.rounds}: ${page.length}B raw');

    final last = ActivityParser.lastSampleTime(
      strapRecordType(job.code),
      page: page,
      stream: job.allRaw.toBytes,
      roundStart: job.roundStart,
    );
    final nextSince = last?.add(const Duration(minutes: 1));
    if (nextSince != null &&
        nextSince.isBefore(_now().subtract(const Duration(seconds: 30))) &&
        nextSince.isAfter(job.since)) {
      if (job.rounds >= job.maxRounds) {
        _closeWith(job, TypeFetchOutcome.pageBudget);
        return;
      }
      job.since = nextSince;
      _write(job, [_cmdAck, _ackKeep]);
      _startRound();
      return;
    }
    _closeWith(job, TypeFetchOutcome.complete);
  }

  void _finish(String reason, TypeFetchOutcome outcome) {
    final job = _job;
    if (job == null) return;
    log?.call('  finish 0x${job.code.toRadixString(16)}: $reason');
    _complete(outcome);
  }

  void _complete(TypeFetchOutcome outcome) {
    final job = _job;
    if (job == null) return;
    _job = null;
    if (!job.completer.isCompleted) {
      job.completer.complete(job.result(outcome));
    }
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}

/// Where the single in-flight exchange of a job stands. Replies and packets
/// that do not belong to the current phase are stale and ignored.
enum _Phase {
  /// START written, waiting for its reply.
  starting,

  /// FETCH written; packets and the completion reply are expected.
  fetching,

  /// Final ACK in flight; the job completes when it is written.
  closing,
}

class _FetchJob {
  final int code;
  _Phase phase = _Phase.starting;
  final int maxRounds;
  DateTime since;
  DateTime roundStart;
  DateTime? firstRoundStart;

  /// Packet count the strap announced for the latest round, or -1 before any
  /// start reply was understood.
  int expected = -1;
  final BytesBuilder data = BytesBuilder();
  final BytesBuilder allRaw = BytesBuilder();
  final List<SyncPageAnchor> segments = [];
  int lastCounter = -1;
  int rounds = 0;
  final Completer<TypeFetchResult> completer = Completer<TypeFetchResult>();

  _FetchJob(this.code, this.since, this.maxRounds) : roundStart = since;

  TypeFetchResult result(TypeFetchOutcome outcome) => (
    raw: allRaw.toBytes(),
    expected: expected,
    outcome: outcome,
    roundStart: firstRoundStart,
    roundSegments: segments,
  );
}
