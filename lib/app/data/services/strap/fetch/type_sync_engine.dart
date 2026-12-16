import 'dart:async';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:heliolytics/app/data/services/strap/fetch/activity_parser.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/fetch/huami_time.dart';

/// Types whose payload may be smaller than the START size (ticket 123), and
/// 0x0D, whose pages can mix record sizes (ticket 121).
const Set<int> startSizeExemptTypes = {60, 80, 84, 0x0D};

/// Huami activity-fetch over plaintext GATT (control 0x0004, data 0x0005).
/// Protocol: [0x01,type]+HuamiTime → meta reply [0x10,0x01,status,expected,date]
/// → [0x02] fetch → data on 0x0005 [counter,payload..] → [0x03,resultCode]
/// close.
class TypeSyncEngine {
  static const int _response = 0x10;
  static const int _cmdStartDate = 0x01;
  static const int _cmdFetchData = 0x02;
  static const int _cmdAck = 0x03;
  static const int _resultSuccess = 0x01;
  static const int _resultOtherFailure = 0x04;
  static const int _resultIndexError = 0x06;
  static const int _resultCrcMismatch = 0x08;
  static const int _resultDecompressFailed = 0x0D;
  static const int _resultSizeMismatch = 0x0E;
  static const int _resultTimeout = 0x32;

  /// Fixed window after the completion reply in which the next expected
  /// packets may still arrive. A receiver policy, not a strap guarantee.
  static const Duration _trailingWindow = Duration(milliseconds: 300);

  /// First byte of the START reply's expansion: the compression flag
  /// (`01` = zlib; absent or any other value = bytes as received).
  static const int _compressionFlagOffset = 15;

  /// Longest silence tolerated while waiting for the START reply, and between
  /// messages while a page is arriving. Both fail the exchange.
  static const Duration _receiveTimeout = Duration(seconds: 20);

  /// Longest wait for the strap's reply to an ACK before the next START goes
  /// out anyway.
  static const Duration _ackReplyTimeout = Duration(seconds: 20);

  /// START reply status that means the strap is charging fast and refuses to
  /// serve history.
  static const int _startStatusFastCharge = 0x33;

  /// START reply status names, for the log line of a refused START. Unknown
  /// values print as `unknown 0xNN`.
  static const Map<int, String> _startStatusNames = {
    0x01: 'success',
    0x02: 'unknown command',
    0x03: 'invalid parameter',
    0x04: 'operation failed',
    0x05: 'invalid state',
    0x06: 'packet index error',
    0x07: 'busy',
    0x08: 'CRC mismatch',
    0x09: 'cancelled by app',
    0x0A: 'content parse error',
    0x0B: 'unauthorized',
    0x0C: 'compression failed',
    0x0D: 'decompression failed',
    0x0E: 'data size mismatch',
    0x30: 'music running',
    0x31: 'speech running',
    0x32: 'timeout',
    0x33: 'fast-recharge mode',
  };

  final Future<void> Function(List<int>) writeControl;
  final void Function(String)? log;

  /// Called with the type code, the round number and the byte length of each
  /// page the engine accepts. The data dump draws its progress from it.
  final void Function(int code, int round, int bytes)? onPageAccepted;

  _FetchJob? _job;
  bool _lost = false;

  TypeSyncEngine(this.writeControl, {this.log, this.onPageAccepted});

  /// Fetches [code] in rounds until the strap has nothing newer or [timeout]
  /// passes. On timeout the strap is told we are done so it is ready for the
  /// next code, and what arrived so far is returned.
  ///
  /// [timeout] is the time left in the whole sync. With [singleExchange] the
  /// job accepts one page and closes instead of paging. The workout job uses
  /// this to pair each summary page with its detail page at one cursor.
  /// [onRound] receives the `from` time of each round as it starts.
  Future<TypeFetchResult> fetchType(
    int code,
    DateTime since, {
    required Duration timeout,
    bool singleExchange = false,
    void Function(DateTime cursor)? onRound,
  }) {
    final job = _FetchJob(
      code,
      since,
      singleExchange: singleExchange,
      onRound: onRound,
    );
    if (_lost) {
      return Future.value(job.result(TypeFetchOutcome.disconnected));
    }
    _job = job;
    _startRound();
    return job.completer.future.timeout(
      timeout,
      onTimeout: () {
        log?.call('  fetch 0x${code.toRadixString(16)} timed out');
        job.cancelTimers();
        if (_job == job) _job = null;
        Future.sync(
          () => writeControl([_cmdAck, _resultTimeout]),
        ).catchError((Object e) => log?.call('  timeout ack failed: $e'));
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
    job.cancelTimers();
    job.phase = _Phase.closing;
    _write(
      job,
      [_cmdAck, job.resultCode],
      onWritten: () => _complete(outcome),
    );
  }

  void _startRound() {
    final job = _job;
    if (job == null) return;
    job.rounds++;
    job.onRound?.call(job.since);
    log?.call(
      '  request round ${job.rounds}: 0x${job.code.toRadixString(16)} '
      'from ${job.since.toIso8601String()}',
    );
    _sendStart(job);
  }

  /// Requests the page at the job's current cursor; used for a new round and
  /// byte-for-byte again for a retry.
  void _sendStart(_FetchJob job, {bool retry = false}) {
    job.data.clear();
    job.nextIndex = 0;
    job.lastPacket = null;
    job.badPage = null;
    job.completionStatus = 0;
    job.compressed = false;
    job.resultCode = _resultSuccess;
    job.retrying = retry;
    job.phase = _Phase.starting;
    _armIdle(job);
    _write(job, [
      _cmdStartDate,
      job.code,
      ...HuamiTime.fromDateTime(job.since),
    ]);
  }

  void _armIdle(_FetchJob job) {
    job.idle?.cancel();
    job.idle = Timer(_receiveTimeout, () => _onIdle(job));
  }

  void _onIdle(_FetchJob job) {
    if (_job != job) return;
    job.resultCode = _resultTimeout;
    _failExchange(
      job,
      job.phase == _Phase.starting
          ? 'no START reply for ${_receiveTimeout.inSeconds}s'
          : 'silent for ${_receiveTimeout.inSeconds}s',
    );
  }

  /// Closes a failed exchange with its `03 resultCode`, then re-requests the
  /// same cursor while the type's failure budget lasts, else ends as badPage.
  void _failExchange(_FetchJob job, String reason) {
    job.cancelTimers();
    if (job.resultCode == _resultSuccess) {
      job.resultCode = _resultOtherFailure;
    }
    job.failures++;
    final budget =
        strapRecordType(job.code)?.failedExchangeBudget ??
        defaultFailedExchangeBudget;
    log?.call('  failed exchange ${job.failures} of $budget: $reason');
    if (job.singleExchange || job.failures >= budget) {
      _closeWith(job, TypeFetchOutcome.badPage);
      return;
    }
    log?.call('  retry ${job.failures} of round ${job.rounds}');
    _ackThenStart(job, retry: true);
  }

  void onControl(Uint8List p) {
    final job = _job;
    if (job == null) return;
    log?.call('  ctrl ${_hex(p)}');
    if (job.phase == _Phase.fetching) _armIdle(job);
    if (p.length < 3 || p[0] != _response) {
      log?.call('  control non-response: ${_hex(p)}');
      return;
    }
    final cmd = p[1];
    final status = p[2];
    // The strap answers our ACK (03 09) with a reply of the same opcode.
    if (cmd == _cmdAck) {
      if (job.phase != _Phase.waitingAck) {
        if (!job.ackIgnoredLogged) {
          job.ackIgnoredLogged = true;
          log?.call('  ack reply ignored');
        }
        return;
      }
      _sendNext(job);
      return;
    }
    if (cmd == _cmdStartDate) {
      if (job.phase != _Phase.starting) {
        log?.call('  stale start reply ignored');
        return;
      }
      if (status != 0x01) {
        final reason =
            'start rejected 0x${status.toRadixString(16)} '
            '(${_startStatusName(status)})';
        if (status == _startStatusFastCharge) {
          log?.call('  finish 0x${job.code.toRadixString(16)}: $reason');
          log?.call(
            "The strap is in fast-charge mode. Sync again once it's off.",
          );
          job.resultCode = _resultOtherFailure;
          _closeWith(job, TypeFetchOutcome.fastCharge);
          return;
        }
        _finish(reason, TypeFetchOutcome.refused);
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
        _logUnknownType(job, Uint8List(0));
        _closeWith(job, TypeFetchOutcome.complete);
        return;
      }
      final roundStart = parsed.start;
      if (roundStart == null) {
        _finish('missing start timestamp', TypeFetchOutcome.malformed);
        return;
      }
      final previous = job.lastAcceptedHeader;
      if (previous != null &&
          !job.retrying &&
          job.code != 0x05 &&
          job.code != 0x06 &&
          !roundStart.isAfter(previous)) {
        log?.call(
          '  cyclic page suspected (header '
          '${roundStart.toIso8601String()} <= ${previous.toIso8601String()})',
        );
        job.resultCode = _resultOtherFailure;
        _closeWith(job, TypeFetchOutcome.cyclic);
        return;
      }
      job.roundStart = roundStart;
      job.startReply = Uint8List.fromList(p);
      if (p.length > _compressionFlagOffset) {
        final flag = p[_compressionFlagOffset];
        job.compressed = flag == 0x01;
        if (flag > 0x01) {
          log?.call(
            '  unknown compression flag 0x${flag.toRadixString(16)}, '
            'bytes kept as received',
          );
        }
      }
      log?.call(
        '  round ${job.rounds}: expect ${parsed.expected} pkts '
        'since ${roundStart.toIso8601String()}',
      );
      job.phase = _Phase.fetching;
      _armIdle(job);
      _write(job, [_cmdFetchData]);
    } else if (cmd == _cmdFetchData) {
      if (job.phase != _Phase.fetching) {
        log?.call('  stale completion ignored');
        return;
      }
      job.idle?.cancel();
      job.phase = _Phase.draining;
      job.completionStatus = status;
      job.completion = Uint8List.fromList(p);
      job.window = Timer(_trailingWindow, () => _closeWindow(job));
    }
  }

  void onData(Uint8List value) {
    final job = _job;
    if (job == null || value.isEmpty) return;
    if (job.phase != _Phase.fetching && job.phase != _Phase.draining) {
      log?.call('  stale packet ignored');
      return;
    }
    if (job.phase == _Phase.fetching) _armIdle(job);
    if (job.badPage != null) return;
    final previous = job.lastPacket;
    if (previous != null && _sameBytes(previous, value)) {
      log?.call('  duplicate packet ${value[0]} ignored');
      return;
    }
    final index = value[0];
    if (index != job.nextIndex) {
      job.badPage = previous != null && index == previous[0]
          ? 'changed repeat of packet $index'
          : 'index got=$index exp=${job.nextIndex}';
      job.resultCode = _resultIndexError;
      log?.call('  bad page: ${job.badPage}');
      return;
    }
    job.nextIndex = (index + 1) & 0xFF;
    job.lastPacket = value;
    job.data.add(value.sublist(1));
  }

  void _closeWindow(_FetchJob job) {
    if (_job != job) return;
    final status = job.completionStatus;
    final problem =
        job.badPage ??
        (status == 0x01
            ? null
            : 'completion status 0x${status.toRadixString(16)}');
    if (problem != null) {
      if (job.badPage == null) job.resultCode = _resultOtherFailure;
      _failExchange(job, problem);
      return;
    }
    final wire = job.data.toBytes();
    final crcProblem = _crcProblem(job, wire);
    if (crcProblem != null) {
      job.resultCode = crcProblem.startsWith('crc mismatch')
          ? _resultCrcMismatch
          : _resultOtherFailure;
      _failExchange(job, crcProblem);
      return;
    }
    var page = wire;
    if (job.compressed && wire.isNotEmpty) {
      try {
        page = Uint8List.fromList(ZLibDecoder().convert(wire));
      } on FormatException catch (e) {
        log?.call('  inflate failed: $e');
        job.resultCode = _resultDecompressFailed;
        _failExchange(job, 'inflate failed');
        return;
      }
    }
    final sizeProblem = _sizeProblem(job, page);
    if (sizeProblem != null) {
      log?.call('  bad page: $sizeProblem');
      job.resultCode = _resultSizeMismatch;
      _closeWith(job, TypeFetchOutcome.badPage);
      return;
    }
    _ackAndPage(job, page, wireLength: wire.length);
  }

  /// Why [page] does not fit the START size, or null when it fits.
  String? _sizeProblem(_FetchJob job, Uint8List page) {
    if (job.expected <= 0) return null;
    if (startSizeExemptTypes.contains(job.code) ||
        keepCursorTypes.contains(job.code)) {
      return null;
    }
    final type = strapRecordType(job.code);
    final count = job.code == 0x01
        ? page.length ~/ type!.strideFor(page.length)
        : page.length;
    // A version byte on a page may or may not be counted in the START size.
    final lenient =
        type != null && type.headerOptional && page.length % type.stride == 1;
    final problem = _countProblem(count, job.expected);
    if (problem != null &&
        lenient &&
        _countProblem(count - 1, job.expected) == null) {
      return null;
    }
    return problem;
  }

  static String? _countProblem(int count, int expected) {
    if (count < expected) {
      return 'payload $count below START size $expected';
    }
    if (count % expected != 0) {
      return 'START size $expected does not divide payload $count';
    }
    return null;
  }

  static String _startStatusName(int status) =>
      _startStatusNames[status] ??
      'unknown 0x${status.toRadixString(16).padLeft(2, '0')}';

  /// Checks the completion reply's CRC32 against the accepted wire bytes.
  /// Returns the problem to fail the exchange with, or null when the reply
  /// carries exactly four extra bytes whose u32 LE equals the CRC.
  String? _crcProblem(_FetchJob job, Uint8List wire) {
    final reply = job.completion;
    if (reply == null) return 'crc absent (no completion reply)';
    final extra = reply.length - 3;
    if (extra != 4) return 'crc absent ($extra extra bytes)';
    final calculated = getCrc32(wire);
    final expected =
        reply[3] | (reply[4] << 8) | (reply[5] << 16) | (reply[6] << 24);
    if (calculated != expected) {
      return 'crc mismatch got=$calculated exp=$expected';
    }
    log?.call('  crc ok');
    return null;
  }

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _ackAndPage(_FetchJob job, Uint8List page, {required int wireLength}) {
    job.lastAcceptedHeader = job.roundStart;
    job.firstRoundStart ??= job.roundStart;
    if (page.isNotEmpty) {
      job.segments.add(_anchorFor(job, wireLength));
    }
    job.allRaw.add(page);
    onPageAccepted?.call(job.code, job.rounds, page.length);
    _logUnknownType(job, page);
    log?.call(
      job.compressed
          ? '  round ${job.rounds}: ${wireLength}B compressed -> '
                '${page.length}B'
          : '  round ${job.rounds}: ${page.length}B raw',
    );

    if (job.singleExchange ||
        singleStartTypes.contains(job.code) ||
        keepCursorTypes.contains(job.code)) {
      _closeWith(job, TypeFetchOutcome.complete);
      return;
    }

    final last = ActivityParser.lastSampleTime(
      strapRecordType(job.code),
      page: page,
      stream: job.allRaw.toBytes,
      roundStart: job.roundStart,
    );
    final nextSince = last?.add(nextStartAdvance(job.code));
    if (nextSince != null && nextSince.isAfter(job.since)) {
      job.since = nextSince;
      _ackThenStart(job);
      return;
    }
    _closeWith(job, TypeFetchOutcome.complete);
  }

  /// Writes the close with this exchange's result code, then sends the next
  /// START once the strap's reply to the close arrives or after
  /// [_ackReplyTimeout]. The reply is optional: the START goes out on timeout
  /// too.
  void _ackThenStart(_FetchJob job, {bool retry = false}) {
    job.pendingRetry = retry;
    job.phase = _Phase.waitingAck;
    job.ackWait?.cancel();
    job.ackWait = Timer(_ackReplyTimeout, () {
      if (_job != job) return;
      log?.call('  ack reply timed out');
      _sendNext(job);
    });
    _write(job, [_cmdAck, job.resultCode]);
  }

  /// Sends the START held back by the ACK wait.
  void _sendNext(_FetchJob job) {
    job.ackWait?.cancel();
    job.ackWait = null;
    if (job.pendingRetry) {
      _sendStart(job, retry: true);
    } else {
      _startRound();
    }
  }

  /// Types with no known layout, and 0x07: log what the strap answered so the
  /// next-START rule can be set from the log (ticket 122).
  void _logUnknownType(_FetchJob job, Uint8List page) {
    if (!keepCursorTypes.contains(job.code)) return;
    final head = _hex(Uint8List.sublistView(page, 0, page.length.clamp(0, 64)));
    log?.call(
      '  0x${job.code.toRadixString(16)} status 0x01 size ${job.expected} '
      'header ${job.roundStart.toIso8601String()} first64 $head',
    );
  }

  /// The page anchor for the page just accepted: its place in the blob and
  /// the START reply facts the bytes cannot show.
  static SyncPageAnchor _anchorFor(_FetchJob job, int wireLength) {
    final start = job.startReply;
    return SyncPageAnchor(
      byteOffset: job.allRaw.length,
      roundStart: job.roundStart,
      status: start[2],
      size: job.expected,
      headerTime: job.roundStart,
      tzQuarterHours: start[14].toSigned(8),
      expansionHex: start.length > _compressionFlagOffset
          ? _hex(Uint8List.sublistView(start, _compressionFlagOffset))
          : '',
      compressed: job.compressed,
      wireSize: wireLength,
    );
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
    job.cancelTimers();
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

  /// Completion reply received; trailing packets are accepted until the
  /// window closes.
  draining,

  /// Final ACK in flight; the job completes when it is written.
  closing,

  /// ACK written; the next START waits for the strap's reply to it.
  waitingAck,
}

class _FetchJob {
  final int code;
  final bool singleExchange;
  final void Function(DateTime cursor)? onRound;
  _Phase phase = _Phase.starting;
  DateTime since;
  DateTime roundStart;
  DateTime? firstRoundStart;

  /// Packet count the strap announced for the latest round, or -1 before any
  /// start reply was understood.
  int expected = -1;
  final BytesBuilder data = BytesBuilder();
  final BytesBuilder allRaw = BytesBuilder();
  final List<SyncPageAnchor> segments = [];
  int nextIndex = 0;
  Uint8List? lastPacket;
  String? badPage;
  int completionStatus = 0;

  /// Bytes of the latest completion reply, checked against the page CRC.
  Uint8List? completion;

  /// Whether the START held back by the ACK wait is a retry.
  bool pendingRetry = false;

  /// Timer waiting for the ACK reply before the next START, or null.
  Timer? ackWait;

  /// Whether an out-of-place ACK reply was already logged for this job.
  bool ackIgnoredLogged = false;

  /// START reply currently awaited repeats the previous cursor.
  bool retrying = false;

  /// Header time of the latest accepted page, used by the cyclic check.
  DateTime? lastAcceptedHeader;

  /// Result code sent with the current exchange's close (`03 resultCode`).
  int resultCode = TypeSyncEngine._resultSuccess;

  /// Whether this page's START reply flagged its bytes as zlib.
  bool compressed = false;

  /// The START reply of the page being fetched; set once it parsed.
  Uint8List startReply = Uint8List(0);
  Timer? window;
  Timer? idle;
  int failures = 0;

  void cancelTimers() {
    window?.cancel();
    idle?.cancel();
    ackWait?.cancel();
  }

  int rounds = 0;
  final Completer<TypeFetchResult> completer = Completer<TypeFetchResult>();

  _FetchJob(
    this.code,
    this.since, {
    this.singleExchange = false,
    this.onRound,
  }) : roundStart = since;

  TypeFetchResult result(TypeFetchOutcome outcome) => (
    raw: allRaw.toBytes(),
    expected: expected,
    outcome: outcome,
    roundStart: firstRoundStart,
    roundSegments: segments,
  );
}
