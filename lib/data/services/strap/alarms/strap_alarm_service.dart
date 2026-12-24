import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_protocol.dart';
import 'package:heliolytics/data/services/strap/band_link_when_free.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// Why an alarm command did not end with the strap showing the change.
enum StrapAlarmFailure {
  /// The strap could not be reached or the link dropped.
  unavailable,

  /// The strap did not answer in time. The write may or may not have landed.
  timeout,

  /// The strap answered with a status other than accepted.
  refused,

  /// The strap's bytes did not follow the protocol.
  malformed,

  /// The strap accepted the write but the list could not be read to check.
  unconfirmed,

  /// The strap accepted the write and then listed something else.
  mismatch,

  /// Every slot is taken.
  full,

  /// The alarm to change is not on the strap.
  missing,

  /// The strap cannot do what was asked.
  unsupported,
}

class StrapAlarmException implements Exception {
  const StrapAlarmException(this.failure, this.message, {this.reason});

  final StrapAlarmFailure failure;

  /// For the log; never shown to the user.
  final String message;

  /// Why the strap could not be used, for the page; null when it did not
  /// answer.
  final String? reason;

  @override
  String toString() => 'StrapAlarmException(${failure.name}): $message';
}

/// The strap's alarm list: capabilities, list, add, modify, delete and clear
/// all on endpoint `0x000F`. One command runs at a time, each under one band
/// lease, and every write is read back before it counts.
///
/// [list] is the last list that was read successfully; a failed read leaves
/// it as it was. The strap keeps the alarms and rings them itself: the app
/// holds no alarm table and never writes old alarms back.
class StrapAlarmService extends GetxService {
  StrapAlarmService({
    required BandSessionService band,
    DateTime Function()? now,
    Duration commandTimeout = const Duration(seconds: 8),
    void Function(String)? log,
  }) : _band = band,
       _now = now ?? DateTime.now,
       _timeout = commandTimeout,
       _log = log ?? _defaultLog {
    _pushSub = _band.alarmsChanged.listen((_) => _onPush());
  }

  static void _defaultLog(String line) =>
      AppLogger.instance.log(line, tag: 'alarms');

  final BandSessionService _band;
  final DateTime Function() _now;
  final Duration _timeout;
  final void Function(String) _log;
  StreamSubscription<void>? _pushSub;

  /// The last list read; null until one read succeeds.
  final Rxn<StrapAlarmList> list = Rxn<StrapAlarmList>();

  Future<void> _tail = Future<void>.value();
  Future<StrapAlarmList>? _queuedRead;
  BandLink? _capsLink;
  StrapAlarmCapabilities? _caps;

  /// An add the strap may have applied without the app knowing. The next add
  /// of the same alarm looks for it in the list before it sends anything.
  ({int hour, int minute, int mask, int flags, Set<int> before})?
  _unresolvedAdd;

  @override
  void onClose() {
    unawaited(_pushSub?.cancel());
    super.onClose();
  }

  /// Reads the list. Calls that arrive while another command runs share one
  /// read after it.
  Future<StrapAlarmList> read() {
    final queued = _queuedRead;
    if (queued != null) return queued;
    late final Future<StrapAlarmList> next;
    next = _serial(() {
      if (identical(_queuedRead, next)) _queuedRead = null;
      return _withLink(_readList);
    });
    return _queuedRead = next;
  }

  /// Adds an alarm in the lowest free slot and returns it as the strap
  /// lists it.
  Future<StrapAlarm> add(StrapAlarmDraft draft) => _write((link) async {
    final before = await _readList(link);
    final caps = before.capabilities;
    final flags = StrapAlarm.editedFlags(
      0,
      smartWake: draft.smartWake && caps.smartWake,
      enabled: draft.enabled,
    );
    bool same(StrapAlarm alarm) =>
        alarm.hour == draft.hour &&
        alarm.minute == draft.minute &&
        alarm.repeatMask == draft.repeatMask &&
        _owned(alarm.flags) == _owned(flags);

    final pending = _unresolvedAdd;
    _unresolvedAdd = null;
    if (pending != null &&
        pending.hour == draft.hour &&
        pending.minute == draft.minute &&
        pending.mask == draft.repeatMask &&
        pending.flags == flags) {
      for (final alarm in before.alarms) {
        if (!pending.before.contains(alarm.index) && same(alarm)) {
          _log('• earlier add of ${alarm.time} is on the strap: no new add');
          return alarm;
        }
      }
    }
    final index = before.lowestFreeIndex;
    if (index == null) {
      throw const StrapAlarmException(
        StrapAlarmFailure.full,
        'every alarm slot is taken',
      );
    }
    final alarm = StrapAlarm(
      index: index,
      hour: draft.hour,
      minute: draft.minute,
      repeatMask: draft.repeatMask,
      flags: flags,
    );
    try {
      final read = await _apply(
        link,
        alarmAddRequest(alarm, caps),
        strapAlarmAddReply,
        (list) {
          final found = list.alarmAt(index);
          return found != null && same(found);
        },
      );
      return read.alarmAt(index)!;
    } on StrapAlarmException catch (error) {
      if (error.failure == StrapAlarmFailure.timeout ||
          error.failure == StrapAlarmFailure.unconfirmed ||
          error.failure == StrapAlarmFailure.mismatch) {
        _unresolvedAdd = (
          hour: draft.hour,
          minute: draft.minute,
          mask: draft.repeatMask,
          flags: flags,
          before: {for (final each in before.alarms) each.index},
        );
      }
      rethrow;
    }
  });

  /// Turns one alarm on or off; its time, days and other flags stay.
  Future<StrapAlarmList> setEnabled(int index, bool enabled) => _modify(
    index,
    (alarm, caps) => alarm.copyWith(
      flags: StrapAlarm.editedFlags(
        alarm.flags,
        smartWake: alarm.smartWake,
        enabled: enabled,
      ),
    ),
  );

  /// Turns smart wake on or off for one alarm, independently of whether the
  /// alarm is on.
  Future<StrapAlarmList> setSmartWake(int index, bool smartWake) =>
      _modify(index, (alarm, caps) {
        if (!caps.smartWake) {
          throw const StrapAlarmException(
            StrapAlarmFailure.unsupported,
            'the strap has no smart wake',
          );
        }
        return alarm.copyWith(
          flags: StrapAlarm.editedFlags(
            alarm.flags,
            smartWake: smartWake,
            enabled: alarm.enabled,
          ),
        );
      });

  /// Changes one alarm's time and repeat mask. The alarm is switched on when
  /// [enabled] is true; otherwise its switch stays as it is.
  Future<StrapAlarmList> edit(
    int index, {
    required int hour,
    required int minute,
    required int repeatMask,
    bool enabled = false,
  }) => _modify(
    index,
    (alarm, caps) => alarm.copyWith(
      hour: hour,
      minute: minute,
      repeatMask: repeatMask,
      flags: StrapAlarm.editedFlags(
        alarm.flags,
        smartWake: alarm.smartWake,
        enabled: enabled || alarm.enabled,
      ),
    ),
  );

  /// Removes one alarm. An alarm that is already gone counts as removed.
  Future<StrapAlarmList> delete(int index) => _write((link) async {
    await _capabilities(link);
    return _apply(
      link,
      alarmDeleteRequest(index),
      strapAlarmDeleteReply,
      (list) => list.alarmAt(index) == null,
    );
  });

  /// Removes every alarm.
  Future<StrapAlarmList> deleteAll() => _write((link) async {
    await _capabilities(link);
    return _apply(
      link,
      alarmClearRequest(),
      strapAlarmClearReply,
      (list) => list.alarms.isEmpty,
    );
  });

  void _onPush() {
    _log('• the strap changed its alarms: reading again');
    unawaited(
      read().then<void>(
        (_) {},
        onError: (Object error) => _log('✗ alarm refresh failed: $error'),
      ),
    );
  }

  Future<StrapAlarmList> _modify(
    int index,
    StrapAlarm Function(StrapAlarm alarm, StrapAlarmCapabilities caps) change,
  ) => _write((link) async {
    final current = await _readList(link);
    final old = current.alarmAt(index);
    if (old == null) {
      throw StrapAlarmException(
        StrapAlarmFailure.missing,
        'no alarm in slot $index',
      );
    }
    final next = change(old, current.capabilities);
    return _apply(
      link,
      alarmModifyRequest(next, current.capabilities),
      strapAlarmModifyReply,
      (list) {
        final found = list.alarmAt(index);
        return found != null &&
            found.hour == next.hour &&
            found.minute == next.minute &&
            found.repeatMask == next.repeatMask &&
            _owned(found.flags) == _owned(next.flags);
      },
    );
  });

  /// The flag bits the app sets; the strap may report others as it likes.
  static int _owned(int flags) =>
      flags & (strapAlarmFlagSmartWake | strapAlarmFlagEnabled);

  Future<T> _serial<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<T> _write<T>(Future<T> Function(BandLink link) body) =>
      _serial(() => _withLink(body));

  /// Runs [body] on the strap. While a sync or another short job holds the
  /// strap this waits for it, so opening the page during a sync still reads.
  Future<T> _withLink<T>(Future<T> Function(BandLink link) body) async {
    try {
      return await _band.withLinkWhenFree(BandSessionOp.alarms, body);
    } on StrapAlarmException {
      rethrow;
    } on BandUnavailable catch (error) {
      throw StrapAlarmException(
        StrapAlarmFailure.unavailable,
        error.message,
        reason: error.message,
      );
    } catch (error) {
      throw StrapAlarmException(StrapAlarmFailure.unavailable, '$error');
    }
  }

  /// Sends one write, then reads the list back. [verify] says whether the
  /// list shows the change. A write with no answer may still have landed, so
  /// the list is read before the caller can send anything again.
  Future<StrapAlarmList> _apply(
    BandLink link,
    Uint8List request,
    int replyOpcode,
    bool Function(StrapAlarmList list) verify,
  ) async {
    final reply = await _command(link, request, replyOpcode);
    if (reply == null) {
      final StrapAlarmList read;
      try {
        read = await _readList(link);
      } on StrapAlarmException {
        throw const StrapAlarmException(
          StrapAlarmFailure.timeout,
          'no answer, and the list could not be read to check',
        );
      }
      if (verify(read)) {
        _log('• no answer, but the strap shows the change');
        return read;
      }
      throw const StrapAlarmException(
        StrapAlarmFailure.timeout,
        'no answer and the change is not in the list',
      );
    }
    final int status;
    try {
      status = decodeAlarmAck(reply, replyOpcode);
    } on StrapAlarmProtocolException catch (error) {
      throw StrapAlarmException(StrapAlarmFailure.malformed, error.message);
    }
    if (status != strapAlarmAccepted) {
      throw StrapAlarmException(
        StrapAlarmFailure.refused,
        'status $status (meaning not known)',
      );
    }
    final StrapAlarmList read;
    try {
      read = await _readList(link);
    } on StrapAlarmException catch (error) {
      throw StrapAlarmException(
        StrapAlarmFailure.unconfirmed,
        'accepted, but the read-back failed: ${error.message}',
      );
    }
    if (!verify(read)) {
      throw const StrapAlarmException(
        StrapAlarmFailure.mismatch,
        'accepted, but the strap lists something else',
      );
    }
    return read;
  }

  Future<StrapAlarmCapabilities> _capabilities(BandLink link) async {
    final cached = _caps;
    if (cached != null && identical(_capsLink, link)) return cached;
    final reply = await _command(
      link,
      alarmCapabilitiesRequest(),
      strapAlarmCapabilitiesReply,
    );
    if (reply == null) {
      throw const StrapAlarmException(
        StrapAlarmFailure.timeout,
        'no answer to capabilities',
      );
    }
    try {
      final caps = decodeAlarmCapabilities(reply);
      _caps = caps;
      _capsLink = link;
      return caps;
    } on StrapAlarmProtocolException catch (error) {
      throw StrapAlarmException(StrapAlarmFailure.malformed, error.message);
    }
  }

  Future<StrapAlarmList> _readList(BandLink link) async {
    final caps = await _capabilities(link);
    final reply = await _command(link, alarmListRequest(), strapAlarmListReply);
    if (reply == null) {
      throw const StrapAlarmException(
        StrapAlarmFailure.timeout,
        'no answer to the list',
      );
    }
    try {
      final read = StrapAlarmList(
        capabilities: caps,
        alarms: decodeAlarmList(reply, caps),
        readAt: _now(),
      );
      list.value = read;
      return read;
    } on StrapAlarmProtocolException catch (error) {
      throw StrapAlarmException(StrapAlarmFailure.malformed, error.message);
    }
  }

  /// Sends [request] and waits for the reply with [replyOpcode]; null when
  /// the strap does not answer in time. The listener is registered first.
  Future<Uint8List?> _command(
    BandLink link,
    Uint8List request,
    int replyOpcode,
  ) async {
    _log('→ alarms ${alarmHex(request)}');
    var waiter = link.awaitEndpointPayload(
      strapAlarmEndpoint,
      timeout: _timeout,
    );
    await link.sendEndpointPayload(strapAlarmEndpoint, request);
    for (var stray = 0; ; stray++) {
      final reply = await waiter;
      if (reply == null) {
        _log('✗ alarms: no reply in ${_timeout.inSeconds}s');
        return null;
      }
      if (reply.isEmpty) {
        throw const StrapAlarmException(
          StrapAlarmFailure.unavailable,
          'the strap disconnected',
        );
      }
      _log('← alarms ${alarmHex(reply)}');
      if (reply.first == replyOpcode) return reply;
      if (stray == 3) {
        throw const StrapAlarmException(
          StrapAlarmFailure.malformed,
          'the strap keeps sending other replies',
        );
      }
      _log('• alarms: reply 0x${reply.first.toRadixString(16)} ignored');
      waiter = link.awaitEndpointPayload(strapAlarmEndpoint, timeout: _timeout);
    }
  }
}
