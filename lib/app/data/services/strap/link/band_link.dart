import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:heliolytics/app/data/services/strap/clock/strap_clock_write.dart';
import 'package:heliolytics/app/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/type_sync_engine.dart';
import 'package:heliolytics/app/data/services/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/app/data/services/strap/link/device_handshake.dart';
import 'package:heliolytics/app/data/services/strap/link/live_hr_stream.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

class BandLink implements BandLinkPort {
  static const String writeUuid = '00000016-0000-3512-2118-0009af100700';
  static const String notifyUuid = '00000017-0000-3512-2118-0009af100700';
  static const String controlUuid = '00000004-0000-3512-2118-0009af100700';
  static const String dataUuid = '00000005-0000-3512-2118-0009af100700';

  /// Pacing the strap needs between consecutive endpoint commands.
  static const int endpointWriteGapMs = 250;

  /// How long the GATT connect may take before the attempt fails.
  static const Duration gattConnectTimeout = Duration(seconds: 30);

  BandLink(this._log);

  @visibleForTesting
  BandLink.withEndpoint(this._log, EncryptedEndpoint endpoint)
    : _comms = endpoint;

  final void Function(String) _log;

  /// Also receives every transport line while set; the raw dump uses it so its
  /// exported log carries auth, paging and timeout details.
  void Function(String)? logTap;

  void log(String message) {
    _log(message);
    logTap?.call(message);
  }

  BluetoothDevice? _device;
  BluetoothCharacteristic? _write;
  BluetoothCharacteristic? _notify;
  BluetoothCharacteristic? _control;
  BluetoothCharacteristic? _data;
  BluetoothCharacteristic? _hrChar;

  DeviceHandshake? _auth;
  EncryptedEndpoint? _comms;
  TypeSyncEngine? _fetcher;
  LiveHrStream? _liveHr;
  final _endpointWaiters = <int, Completer<Uint8List>>{};
  final _lost = Completer<void>();

  /// Completes once when the link drops or is disconnected. Created per
  /// connection attempt, so a lost link is never reused.
  Future<void> get lost => _lost.future;

  /// Set once the find-device capabilities request has gone out on this
  /// connection; the strap needs it before the first buzz of a connection.
  bool findDeviceCapabilitiesRequested = false;

  /// The strap's service list, read once per connection. Null until the first
  /// read and when the read failed.
  StrapEndpointList? endpointList;
  Future<StrapEndpointList?>? _endpointListRead;

  void _markLost() {
    _fetcher?.abortDisconnected();
    _comms?.close();
    _comms = null;
    for (final waiter in _endpointWaiters.values) {
      if (!waiter.isCompleted) waiter.complete(Uint8List(0));
    }
    _endpointWaiters.clear();
    if (!_lost.isCompleted) _lost.complete();
  }

  @override
  int? batteryPercent;

  void Function(Uint8List)? _notifyHandler;
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<List<int>>? _controlSub;
  StreamSubscription<List<int>>? _dataSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;

  bool _ready = false;
  Future<void>? _teardown;

  /// Reports how far the current attempt has got, for the setup screens.
  void Function(BandConnectPhase)? phaseTap;

  /// Connects and authenticates; null means the link is ready, otherwise the
  /// reason setup failed.
  Future<BandFailure?> connectAndAuth({
    required String mac,
    required Uint8List authKey,
  }) async {
    final done = Completer<BandFailure?>();
    _device = BluetoothDevice.fromId(mac);

    var physicallyConnected = false;
    _connSub = _device!.connectionState.listen((s) {
      log('• connection: ${s.name}');
      if (s == BluetoothConnectionState.connected) physicallyConnected = true;
      if (s == BluetoothConnectionState.disconnected &&
          physicallyConnected &&
          !done.isCompleted) {
        log('• disconnected before auth completed');
        done.complete(BandFailure.unreachable);
      }
      if (s == BluetoothConnectionState.disconnected && physicallyConnected) {
        log('• link lost');
        _markLost();
      }
    });

    log('→ connecting to $mac');
    try {
      await _device!.connect(
        timeout: gattConnectTimeout,
        autoConnect: false,
      );
    } catch (e) {
      log('✗ connect failed: $e');
      return BandFailure.unreachable;
    }
    log('✓ connected');

    try {
      final mtu = await _device!.requestMtu(247);
      log('• MTU = $mtu');
    } catch (e) {
      log('• MTU request skipped: $e');
    }

    log('→ discovering services');
    final services = await _device!.discoverServices();
    await _readBattery(services);
    for (final s in services) {
      for (final c in s.characteristics) {
        final u = c.uuid.str.toLowerCase();
        if (u == writeUuid) _write = c;
        if (u == notifyUuid) _notify = c;
        if (u == controlUuid) _control = c;
        if (u == dataUuid) _data = c;
        if (u.contains('2a37')) _hrChar = c;
      }
    }
    if (_write == null || _notify == null) {
      log('✗ chunked chars not found');
      return BandFailure.protocol;
    }
    log(
      'char resolution: write=${_write != null}, notify=${_notify != null}, control=${_control != null}, data=${_data != null}, hrChar=${_hrChar != null}',
    );
    log('✓ found chunked chars');

    _auth = DeviceHandshake(
      authKey: authKey,
      log: log,
      writeChunk: (chunk) async {
        await _write!.write(chunk, withoutResponse: true);
      },
      onSuccess: () {
        if (!done.isCompleted) done.complete(null);
      },
      onFailure: (r) {
        if (!done.isCompleted) {
          done.complete(_auth!.failure ?? BandFailure.protocol);
        }
      },
    );

    _notifyHandler = _auth!.onNotify;
    await _notify!.setNotifyValue(true);
    _notifySub = _notify!.onValueReceived.listen((v) {
      _notifyHandler?.call(Uint8List.fromList(v));
    });

    phaseTap?.call(BandConnectPhase.authenticating);
    log('→ starting handshake');
    await _auth!.start();

    final authFailure = await done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        log('✗ handshake timed out');
        return BandFailure.unreachable;
      },
    );
    final failure =
        authFailure ?? (await _postAuth() ? null : BandFailure.protocol);
    if (failure != null) {
      await disconnect();
      return failure;
    }
    _ready = true;
    return null;
  }

  Future<bool> _postAuth() async {
    _comms = EncryptedEndpoint(
      sessionKey: _auth!.sessionKey,
      sequence: _auth!.sequence ?? 0,
      log: log,
      writeChunk: (c) => _write!.write(c, withoutResponse: true),
      writeAck: (c) => _notify!.write(c, withoutResponse: true),
      onPayload: _handlePayload,
      // Already failing; a disconnect error adds nothing the sender can act on.
      onSendFailure: () => unawaited(disconnect().catchError((Object _) {})),
    );
    _notifyHandler = (v) => _comms?.onNotify(v);

    if (_control == null || _data == null) {
      log('✗ activity chars not found');
      return false;
    }

    _fetcher = TypeSyncEngine(
      (cmd) => _control!.write(cmd, withoutResponse: true),
      log: log,
    );
    await _control!.setNotifyValue(true);
    _controlSub = _control!.onValueReceived.listen((v) {
      _fetcher!.onControl(Uint8List.fromList(v));
    });
    await _data!.setNotifyValue(true);
    _dataSub = _data!.onValueReceived.listen((v) {
      _fetcher!.onData(Uint8List.fromList(v));
    });

    _liveHr = LiveHrStream(comms: _comms!, hrChar: _hrChar, log: log);
    if (_hrChar != null) {
      log('✓ live HR char found');
    } else {
      log('• live HR char not found — streaming unavailable');
    }

    await writeClock();
    log('✓ post-auth setup complete — ready to fetch');
    return true;
  }

  /// Writes the phone's local time and zone to the strap (ticket 131). A
  /// failure is logged and keeps the link up (decision 2026-12-10); the write
  /// is retried after the next finished sync.
  Future<bool> writeClock() async {
    try {
      final first = awaitEndpointPayload(strapClockEndpoint);
      await sendEndpointPayload(
        strapClockEndpoint,
        encodePhoneClockWrite(DateTime.now()),
        encrypt: false,
      );
      var reply = await first;
      // The strap may send `02 02` before the `06 01` acknowledgement.
      if (reply != null && reply.isNotEmpty && !isClockSetReply(reply)) {
        reply = await awaitEndpointPayload(strapClockEndpoint);
      }
      if (reply != null && isClockSetReply(reply)) {
        log('✓ strap clock set');
        return true;
      }
      log('• strap clock write: no 06 01 reply (link kept)');
      return false;
    } catch (e) {
      _cancelEndpointPayload(strapClockEndpoint);
      log('• strap clock write failed: $e (link kept)');
      return false;
    }
  }

  /// Fetches one production record type within its table budget.
  @override
  Future<TypeFetchResult> fetchCode(int code, DateTime since) {
    final type = strapRecordType(code);
    if (type == null) throw ArgumentError.value(code, 'code', 'unknown type');
    return _fetch(
      code,
      since,
      maxRounds: type.maxRounds,
      timeout: type.timeout,
    );
  }

  /// Fetches one exchange of [code] at [since] for the workout pair job.
  @override
  Future<TypeFetchResult> fetchExchange(int code, DateTime since) {
    final type = strapRecordType(code);
    if (type == null) throw ArgumentError.value(code, 'code', 'unknown type');
    return _fetch(
      code,
      since,
      maxRounds: 1,
      timeout: type.timeout,
      singleExchange: true,
    );
  }

  /// Fetches one type code for the raw dump diagnostic: no practical round
  /// limit, and a silent code ends after 10 minutes.
  Future<TypeFetchResult> dumpCode(int code, DateTime since) => _fetch(
    code,
    since,
    maxRounds: 9999,
    timeout: const Duration(minutes: 10),
  );

  Future<TypeFetchResult> _fetch(
    int code,
    DateTime since, {
    required int maxRounds,
    required Duration timeout,
    bool singleExchange = false,
  }) {
    final f = _fetcher;
    if (f == null) {
      throw StateError('fetch before the link finished connecting');
    }
    return f.fetchType(
      code,
      since,
      maxRounds: maxRounds,
      timeout: timeout,
      singleExchange: singleExchange,
    );
  }

  /// Starts live heart rate and returns the BPM stream. Throws when the strap
  /// is not connected or exposes no heart-rate characteristic.
  Future<Stream<int>> startLiveHeartRate() async {
    final live = _liveHr;
    if (live == null) throw StateError('Strap is not connected');
    await live.start();
    return live.bpmStream;
  }

  Future<void> stopLiveHeartRate() => _liveHr?.stop() ?? Future.value();

  /// True when post-auth encrypted comms are ready on an active GATT link.
  bool get isCommsReady => _comms != null && (_device?.isConnected ?? false);

  /// Sends the endpoint-list request once per connection and keeps the parsed
  /// reply on [endpointList]. Null on timeout, no reply or a reply that did
  /// not parse; every endpoint then counts as listed.
  Future<StrapEndpointList?> readEndpointList({
    Duration timeout = const Duration(seconds: 4),
  }) {
    final read = endpointList;
    if (read != null) return Future.value(read);
    return _endpointListRead ??= _readEndpointList(timeout);
  }

  Future<StrapEndpointList?> _readEndpointList(Duration timeout) async {
    final waiter = awaitEndpointPayload(
      strapEndpointListEndpoint,
      timeout: timeout,
    );
    await sendEndpointPayload(strapEndpointListEndpoint, const [
      strapEndpointListRequest,
    ], encrypt: false);
    final reply = await waiter;
    if (reply == null || reply.isEmpty) {
      log('• endpoint list: no reply; every endpoint counts as listed');
      return null;
    }
    final list = StrapEndpointList.fromReply(reply);
    if (list == null) {
      log(
        '• endpoint list: ${reply.length}B did not parse; '
        'every endpoint counts as listed',
      );
      return null;
    }
    endpointList = list;
    return list;
  }

  /// Waits for the next payload on [endpoint], or null on timeout. A second
  /// waiter on the same endpoint throws.
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (_endpointWaiters.containsKey(endpoint)) {
      throw StateError('endpoint 0x${endpoint.toRadixString(16)} is busy');
    }
    final waiter = Completer<Uint8List>();
    _endpointWaiters[endpoint] = waiter;
    try {
      return await waiter.future.timeout(timeout);
    } on TimeoutException {
      return null;
    } finally {
      if (_endpointWaiters[endpoint] == waiter) {
        _endpointWaiters.remove(endpoint);
      }
    }
  }

  void _cancelEndpointPayload(int endpoint) {
    final waiter = _endpointWaiters.remove(endpoint);
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete(Uint8List(0));
    }
  }

  /// Sends one payload on [endpoint]. Throws on every failure; a failed send
  /// also retires the link, so later commands need a fresh connection.
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    final c = _comms;
    if (c == null) {
      _cancelEndpointPayload(endpoint);
      log('✗ comms not ready');
      throw StateError('Strap is not connected');
    }
    try {
      await c.send(endpoint, Uint8List.fromList(payload), encrypt: encrypt);
    } catch (error) {
      // The endpoint has already closed its queue. Retire the GATT transport
      // as well so every later command requires authentication again.
      try {
        await disconnect();
      } catch (_) {
        // Preserve the original encoding or chunk-send failure.
      }
      log('✗ endpoint send failed: $error');
      rethrow;
    }
  }

  void _handlePayload(int endpoint, Uint8List payload) {
    final waiter = _endpointWaiters.remove(endpoint);
    if (waiter != null && !waiter.isCompleted) waiter.complete(payload);

    _liveHr?.onEndpointPayload(endpoint, payload);
    final hex = payload.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    log(
      '← endpoint 0x${endpoint.toRadixString(16).padLeft(4, '0')} '
      '(${payload.length}B): $hex',
    );
  }

  Future<void> _readBattery(List<BluetoothService> services) async {
    // Use substring match — the strap exposes 0x2A19 under a vendor service
    // UUID, not the standard 0x180F, so an exact service-level match fails.
    BluetoothCharacteristic? batteryChar;
    for (final s in services) {
      for (final c in s.characteristics) {
        if (c.uuid.str.toLowerCase().contains('2a19')) {
          batteryChar = c;
          break;
        }
      }
      if (batteryChar != null) break;
    }

    if (batteryChar == null) {
      log('• battery char (2A19) not found in any service');
      return;
    }

    try {
      final v = await batteryChar.read();
      if (v.isNotEmpty && v[0] >= 0 && v[0] <= 100) {
        batteryPercent = v[0];
        log('• battery $batteryPercent%');
      }
    } catch (e) {
      log('• battery read failed: $e');
    }
  }

  /// Every caller shares one teardown, so a second caller also waits for it.
  Future<void> disconnect() => _teardown ??= _disconnectOnce();

  Future<void> _disconnectOnce() async {
    _markLost();
    _notifyHandler = null;
    await _liveHr?.stop();
    _liveHr?.dispose();
    _liveHr = null;
    await _notifySub?.cancel();
    await _controlSub?.cancel();
    await _dataSub?.cancel();
    await _connSub?.cancel();
    _connSub = null;
    try {
      // An unfinished link cancels its in-flight connect only unqueued; a
      // queued disconnect waits behind the connect's BLE mutex.
      await _device?.disconnect(queue: _ready);
    } catch (_) {
      // The peer may already be gone; the link is being discarded either way.
    }
  }
}
