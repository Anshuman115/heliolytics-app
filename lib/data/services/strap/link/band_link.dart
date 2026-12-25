import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:heliolytics/data/models/strap_auth_info.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/strap_live_activity.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_protocol.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/data/services/strap/clock/strap_clock_write.dart';
import 'package:heliolytics/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/channel_job.dart';
import 'package:heliolytics/data/services/strap/fetch/pushed_types.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/type_sync_engine.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/modules/strap_auth_info_module.dart';
import 'package:heliolytics/data/services/strap/modules/strap_battery_module.dart';
import 'package:heliolytics/data/services/strap/modules/strap_connection_size_module.dart';
import 'package:heliolytics/data/services/strap/modules/strap_health_event_module.dart';
import 'package:heliolytics/data/services/strap/modules/strap_live_activity_module.dart';
import 'package:heliolytics/data/services/strap/modules/strap_sport_list_module.dart';
import 'package:heliolytics/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/data/services/strap/workout/strap_workout_protocol.dart';
import 'package:heliolytics/data/services/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/data/services/strap/link/device_handshake.dart';
import 'package:heliolytics/data/services/strap/link/live_hr_stream.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// The steady vibration (Find) endpoint.
const int findDeviceEndpoint = 0x001a;

class BandLink implements BandLinkPort {
  static const String writeUuid = '00000016-0000-3512-2118-0009af100700';
  static const String notifyUuid = '00000017-0000-3512-2118-0009af100700';
  static const String controlUuid = '00000004-0000-3512-2118-0009af100700';
  static const String dataUuid = '00000005-0000-3512-2118-0009af100700';

  /// Pacing the strap needs between consecutive endpoint commands.
  static const int endpointWriteGapMs = 250;

  /// How long the GATT connect may take before the attempt fails.
  static const Duration gattConnectTimeout = Duration(seconds: 30);

  /// The disconnect reason Android gives when the strap stopped answering
  /// (link supervision timeout), and not when either side closed the link.
  static const int _supervisionTimeout = 8;

  BandLink(
    this._log, {
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
  }) : _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed;

  @visibleForTesting
  BandLink.withEndpoint(
    this._log,
    EncryptedEndpoint endpoint, {
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
  }) : _comms = endpoint,
       _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed;

  final void Function(String) _log;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;

  /// Also receives every transport line while set; the raw dump uses it so its
  /// exported log carries auth, paging and timeout details.
  void Function(String)? logTap;

  /// Called for every page the fetch accepts: type code, round and bytes. The
  /// data dump sets it for its progress and clears it when it ends.
  void Function(int code, int round, int bytes)? onPageAccepted;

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
  BluetoothCharacteristic? _hrControl;
  BluetoothCharacteristic? _batteryChar;

  DeviceHandshake? _auth;
  EncryptedEndpoint? _comms;
  TypeSyncEngine? _fetcher;
  LiveHrStream? _liveHr;
  final _endpointWaiters = <int, Completer<Uint8List>>{};
  final _lost = Completer<void>();

  /// Completes once when the link drops or is disconnected. Created per
  /// connection attempt, so a lost link is never reused.
  Future<void> get lost => _lost.future;

  /// Gets every payload on the find-device endpoint that no waiter took, such
  /// as the strap's own stopped/found event `07`.
  void Function(Uint8List payload)? onFindDevicePayload;

  /// The strap's service list, read once per connection. Null until the first
  /// read and when the read failed.
  StrapEndpointList? endpointList;
  Future<StrapEndpointList?>? _endpointListRead;

  /// The feature bits the strap last reported, from the ask or an unsolicited
  /// push. Null until one arrives and when the ask failed.
  @override
  StrapFeatureBits? featureBits;

  /// The record types the strap advertises for this connection. Null until the
  /// query succeeds; a failed query is never cached.
  StrapAdvertisedTypes? advertisedTypes;

  final List<ProbeEntry> _probe = [];

  /// Every query reply of this connection in receipt order, kept for the
  /// probe upload (ticket 125). A query without a reply is an entry with no
  /// bytes.
  @override
  List<ProbeEntry> get probeEntries => List.unmodifiable(_probe);

  /// Keeps [bytes] (empty for a failed query) as a probe entry received now.
  void recordProbe(String kind, Uint8List? bytes, {int? endpoint}) {
    _probe.add(
      ProbeEntry(
        kind: kind,
        receivedAt: _now().toUtc(),
        bytes: bytes ?? Uint8List(0),
        endpoint: endpoint,
      ),
    );
  }

  final PushedTypeQueue _pushed = PushedTypeQueue();
  final Map<int, int> _moduleVersions = {};

  /// How long a channel job waits for its single reply.
  static const Duration channelJobTimeout = Duration(seconds: 20);

  @override
  List<int> takePushedTypes() => _pushed.take();

  void _onPush(Uint8List message) {
    final reason = _pushed.offer(
      message[1],
      bits: featureBits,
      advertised: advertisedTypes,
    );
    log(
      reason == null
          ? '• push for ${strapRecordKey(message[1])} queued'
          : '• $reason',
    );
  }

  @override
  bool offersEndpoint(int endpoint) =>
      endpointListAllows(endpointList, endpoint);

  @override
  Future<int> moduleVersion(int endpoint) async {
    final cached = _moduleVersions[endpoint];
    if (cached != null) return cached;
    if (!endpointListAllows(endpointList, endpoint)) {
      log('• module 0x${endpoint.toRadixString(16)} is not listed: version 0');
      return 0;
    }
    final sleep = endpoint == sleepEndpoint;
    final kind = switch (endpoint) {
      sleepEndpoint => ProbeKind.sleepVersion,
      readinessEndpoint => ProbeKind.readinessVersion,
      _ => ProbeKind.paiVersion,
    };
    final Uint8List? reply;
    try {
      final waiter = awaitEndpointPayload(endpoint);
      await sendEndpointPayload(endpoint, [sleep ? 0x01 : 0x00]);
      reply = await waiter;
    } catch (e) {
      _cancelEndpointPayload(endpoint);
      recordProbe(kind, null, endpoint: endpoint);
      log('• module 0x${endpoint.toRadixString(16)} version unknown: $e');
      return 0;
    }
    recordProbe(kind, reply, endpoint: endpoint);
    // PAI and readiness: `01 xx version`; sleep: `02 version ...`.
    final version = reply == null
        ? 0
        : sleep
        ? (reply.length >= 2 && reply[0] == 0x02 ? reply[1] : 0)
        : (reply.length >= 3 && reply[0] == 0x01 ? reply[2] : 0);
    if (version > 0) _moduleVersions[endpoint] = version;
    log('• module 0x${endpoint.toRadixString(16)} version $version');
    return version;
  }

  @override
  Future<ChannelJobResult> runChannelJob(
    int endpoint,
    int op,
    DateTime since,
  ) async {
    final Uint8List? reply;
    try {
      final waiter = awaitEndpointPayload(endpoint, timeout: channelJobTimeout);
      await sendEndpointPayload(endpoint, encodeChannelRequest(op, since));
      reply = await waiter;
    } catch (e) {
      _cancelEndpointPayload(endpoint);
      log('• channel job 0x${endpoint.toRadixString(16)}/$op failed: $e');
      return (
        reply: Uint8List(0),
        outcome: _comms == null
            ? TypeFetchOutcome.disconnected
            : TypeFetchOutcome.writeFailed,
      );
    }
    if (reply == null) {
      return (reply: Uint8List(0), outcome: TypeFetchOutcome.timedOut);
    }
    if (reply.isEmpty && _comms == null) {
      return (reply: Uint8List(0), outcome: TypeFetchOutcome.disconnected);
    }
    if (ChannelReply.parse(reply, op) == null) {
      log('• channel job reply did not parse: ${_hex(reply)}');
      return (reply: Uint8List(0), outcome: TypeFetchOutcome.malformed);
    }
    return (reply: reply, outcome: TypeFetchOutcome.complete);
  }

  /// Completed by the control notification that answers the history version
  /// query when the strap does not list endpoint 0x004b.
  Completer<Uint8List>? _historyVersionReply;

  void _markLost() {
    _fetcher?.abortDisconnected();
    _comms?.close();
    _comms = null;
    for (final waiter in _endpointWaiters.values) {
      if (!waiter.isCompleted) waiter.complete(Uint8List(0));
    }
    _endpointWaiters.clear();
    final historyWaiter = _historyVersionReply;
    _historyVersionReply = null;
    if (historyWaiter != null && !historyWaiter.isCompleted) {
      historyWaiter.complete(Uint8List(0));
    }
    if (!_lost.isCompleted) _lost.complete();
  }

  @override
  int? batteryPercent;

  /// Battery module version decoded from endpoint 0x0029 (`02`).
  StrapBatteryVersion? batteryVersion;

  /// Latest battery status decoded from endpoint 0x0029 (`04` / `05`).
  StrapBatteryStatus? batteryStatus;

  /// Negotiated channel payload size from endpoint 0x0015 (`ATT MTU - 3`).
  int channelPayloadSize = 244;

  /// Latest today's live-activity totals decoded from endpoint 0x0016.
  StrapLiveActivity? liveActivity;

  /// Authorization info decoded from unencrypted `10 00 01` on endpoint 0x0082.
  StrapAuthInfo? authInfo;

  /// Raw reply bytes from endpoint 0x004d command `04`.
  Uint8List? sportListRaw;

  void Function(StrapBatteryStatus)? onBatteryUpdate;
  void Function(StrapLiveActivity)? onLiveActivityUpdate;

  /// Runs when the strap pushes `0F` on the alarm endpoint: its alarm list
  /// changed, so a reader must read it again. The push never answers a
  /// waiting alarm command.
  void Function()? onAlarmsChanged;

  /// An unsolicited `04` settings message on endpoint 0x000A.
  void Function(Uint8List)? onSettingsPush;

  /// A `0D` health alert on endpoint 0x001D.
  void Function(Uint8List)? onHealthEvent;

  /// True once the post-auth encrypted channel is open on this link.
  bool get hasModuleChannel => _comms != null;

  void Function(Uint8List)? _notifyHandler;
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<List<int>>? _controlSub;
  StreamSubscription<List<int>>? _dataSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;

  bool _ready = false;
  Future<void>? _teardown;

  /// Reports how far the current attempt has got, for the setup screens.
  void Function(BandConnectPhase)? phaseTap;

  /// While set, [connectAndAuth] waits without a time limit in the phone's
  /// low-power mode until the strap is in range, runs this, then sets the
  /// link up as usual. [disconnect] ends the wait.
  void Function()? onInRange;

  /// True once the strap accepted the Bluetooth connection.
  bool get strapAnswered => _strapAnswered;
  bool _strapAnswered = false;

  /// True when the connection ended because the strap went out of range.
  bool get wentSilent =>
      _strapAnswered && _device?.disconnectReason?.code == _supervisionTimeout;

  /// Connects and authenticates; null means the link is ready, otherwise the
  /// reason setup failed.
  Future<BandFailure?> connectAndAuth({
    required String mac,
    required Uint8List authKey,
  }) async {
    final done = Completer<BandFailure?>();
    _device = BluetoothDevice.fromId(mac);
    // One link instance serves one connection; it starts with no replies so
    // a repeated setup never keeps stale ones.
    _probe.clear();

    final lowPower = onInRange != null;
    final inRange = Completer<void>();
    _connSub = _device!.connectionState.listen((s) {
      log('• connection: ${s.name}');
      if (s == BluetoothConnectionState.connected) {
        _strapAnswered = true;
        if (!inRange.isCompleted) inRange.complete();
      }
      if (s == BluetoothConnectionState.disconnected &&
          _strapAnswered &&
          !done.isCompleted) {
        log('• disconnected before auth completed');
        _auth?.cancelAuthInfo();
        done.complete(BandFailure.unreachable);
      }
      if (s == BluetoothConnectionState.disconnected && _strapAnswered) {
        log('• link lost');
        _markLost();
        // The phone would reconnect a low-power link by itself, with no
        // handshake and no owner; this link is spent, so switch that off.
        if (lowPower) unawaited(disconnect().catchError((Object _) {}));
      }
    });

    log(lowPower ? '→ waiting for $mac in range' : '→ connecting to $mac');
    try {
      if (lowPower) {
        // Returns at once; the connection arrives on [connectionState].
        await _device!.connect(autoConnect: true, mtu: null);
      } else {
        await _device!.connect(timeout: gattConnectTimeout, autoConnect: false);
      }
    } catch (e) {
      log('✗ connect failed: $e');
      return BandFailure.unreachable;
    }
    if (lowPower) {
      await Future.any([inRange.future, lost]);
      if (_lost.isCompleted) {
        return _strapAnswered
            ? BandFailure.unreachable
            : BandFailure.interrupted;
      }
      onInRange?.call();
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
    _batteryChar = _findBatteryCharacteristic(services);
    for (final s in services) {
      for (final c in s.characteristics) {
        final u = c.uuid.str.toLowerCase();
        if (u == writeUuid) _write = c;
        if (u == notifyUuid) _notify = c;
        if (u == controlUuid) _control = c;
        if (u == dataUuid) _data = c;
        if (u.contains('2a37')) _hrChar = c;
        if (u.contains('2a39')) _hrControl = c;
      }
    }
    if (_write == null || _notify == null) {
      log('✗ chunked chars not found');
      return BandFailure.protocol;
    }
    log(
      'char resolution: write=${_write != null}, notify=${_notify != null}, control=${_control != null}, data=${_data != null}, hrChar=${_hrChar != null}, hrControl=${_hrControl != null}',
    );
    log('✓ found chunked chars');

    _auth = DeviceHandshake(
      authKey: authKey,
      log: log,
      writeChunk: (chunk) async {
        await _write!.write(chunk, withoutResponse: true);
      },
      onUnknownFrame: (payload) => recordProbe(
        ProbeKind.authInfo,
        payload,
        endpoint: DeviceHandshake.endpoint,
      ),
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

    await _requestAuthInfo();
    if (!done.isCompleted) {
      phaseTap?.call(BandConnectPhase.authenticating);
      log('→ starting handshake');
      await _auth!.start();
    }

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
    featureBits = null;
    advertisedTypes = null;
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
      onPageAccepted: (code, round, bytes) =>
          onPageAccepted?.call(code, round, bytes),
    );
    await _control!.setNotifyValue(true);
    _controlSub = _control!.onValueReceived.listen((v) {
      onControlValue(Uint8List.fromList(v));
    });
    await _data!.setNotifyValue(true);
    _dataSub = _data!.onValueReceived.listen((v) {
      _fetcher!.onData(Uint8List.fromList(v));
    });

    _liveHr = LiveHrStream(
      comms: _comms!,
      hrChar: _hrChar,
      log: log,
      usesSampleEndpoint: () =>
          endpointList?.isListed(liveHrSampleEndpoint) == true,
    );
    if (_hrChar != null) {
      log('✓ live HR char found');
    } else {
      log('• live HR char not found — streaming unavailable');
    }

    await _readEndpointListSafely();
    await readConnectionSize();
    await writeClock();
    await readFeatureBits();
    await readBattery();
    await readLiveActivity();
    await readSportList();
    if (_comms == null) return false;
    log('✓ post-auth setup complete — ready to fetch');
    return true;
  }

  Future<void> _readEndpointListSafely() async {
    try {
      await readEndpointList();
    } catch (e) {
      log('• endpoint list read failed: $e');
    }
  }

  Future<StrapAuthInfo?> _requestAuthInfo() async {
    final auth = _auth;
    if (auth == null) return null;
    final Uint8List? reply;
    try {
      reply = await auth.requestAuthInfo();
    } catch (e) {
      recordProbe(ProbeKind.authInfo, null, endpoint: strapAuthInfoEndpoint);
      log('• auth info failed: $e');
      return null;
    }
    recordProbe(ProbeKind.authInfo, reply, endpoint: strapAuthInfoEndpoint);
    if (reply == null || reply.isEmpty) {
      log('• auth info unavailable');
      return null;
    }
    final parsed = parseStrapAuthInfo(reply);
    authInfo = parsed;
    if (parsed != null) {
      log('✓ auth info v${parsed.version} api=${parsed.apiLevel}');
    } else {
      log('• auth info reply did not parse (${reply.length}B)');
    }
    return parsed;
  }

  /// Reads battery from endpoint 0x0029 when listed, or falls back to the
  /// standard 0x2A19 characteristic only when 0x0029 is omitted.
  Future<StrapBatteryStatus?> readBattery() async {
    if (!endpointListAllows(endpointList, strapBatteryEndpoint)) {
      await readBatteryCharacteristic();
      return null;
    }
    return readBatteryModule();
  }

  /// Queries battery module version (`01`) and status (`03`) on 0x0029,
  /// retrying the status query once after 2 seconds when absent or invalid.
  Future<StrapBatteryStatus?> readBatteryModule() async {
    if (!endpointListAllows(endpointList, strapBatteryEndpoint)) {
      return null;
    }
    final versionReply = await _queryEndpoint(
      strapBatteryEndpoint,
      strapBatteryVersionRequest,
      ProbeKind.battery,
    );
    if (versionReply != null) {
      final version = parseStrapBatteryVersion(versionReply);
      if (version != null) {
        batteryVersion = version;
        log('✓ battery module v${version.version}');
      } else {
        final status = parseStrapBatteryStatus(versionReply);
        if (status != null) _applyBatteryStatus(status);
      }
    }

    var status = await _queryBatteryStatus();
    if (status == null) {
      await _delay(strapBatteryRetryDelay);
      status = await _queryBatteryStatus();
    }
    return status;
  }

  Future<StrapBatteryStatus?> _queryBatteryStatus() async {
    final reply = await _queryEndpoint(
      strapBatteryEndpoint,
      strapBatteryStatusRequest,
      ProbeKind.battery,
    );
    if (reply == null || reply.isEmpty) return null;
    final status = parseStrapBatteryStatus(reply);
    if (status == null) {
      log('• battery reply did not parse (${reply.length}B)');
      return null;
    }
    _applyBatteryStatus(status);
    return status;
  }

  void _applyBatteryStatus(StrapBatteryStatus status) {
    batteryStatus = status;
    batteryPercent = status.level;
    onBatteryUpdate?.call(status);
  }

  /// Queries channel payload size (`01`) on endpoint 0x0015 and updates MTU
  /// when `n + 3` is within 23..247.
  Future<int?> readConnectionSize() async {
    if (!endpointListAllows(endpointList, strapConnectionSizeEndpoint)) {
      return null;
    }
    final reply = await _queryEndpoint(
      strapConnectionSizeEndpoint,
      strapConnectionSizeRequest,
      ProbeKind.connectionSize,
    );
    if (reply == null || reply.isEmpty) return null;
    final size = parseConnectionPayloadSize(reply);
    if (size != null) {
      _applyConnectionPayloadSize(size);
      return size;
    }
    log('• connection size ignored (${reply.length}B)');
    return null;
  }

  void _applyConnectionPayloadSize(int size) {
    channelPayloadSize = size;
    _comms?.setMtu(size + 3);
    log('✓ connection payload size $size (MTU ${size + 3})');
  }

  /// Queries today's live-activity totals (`03`) on endpoint 0x0016.
  Future<StrapLiveActivity?> readLiveActivity() async {
    if (!endpointListAllows(endpointList, strapLiveActivityEndpoint)) {
      return null;
    }
    final reply = await _queryEndpoint(
      strapLiveActivityEndpoint,
      strapLiveActivityQueryRequest,
      ProbeKind.liveActivity,
    );
    if (reply == null || reply.isEmpty) return null;
    final activity = parseStrapLiveActivity(reply);
    if (activity == null) {
      log('• live activity reply did not parse (${reply.length}B)');
      return null;
    }
    _applyLiveActivity(activity);
    return activity;
  }

  void _applyLiveActivity(StrapLiveActivity activity) {
    liveActivity = activity;
    onLiveActivityUpdate?.call(activity);
  }

  /// Enables (`05 01`) or disables (`05 00`) live-activity pushes on 0x0016.
  Future<bool> setLiveActivityNotifications(
    bool enabled, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (!endpointListAllows(endpointList, strapLiveActivityEndpoint)) {
      return false;
    }
    if (_endpointWaiters.containsKey(strapLiveActivityEndpoint)) {
      return false;
    }
    final reply = await _queryEndpoint(
      strapLiveActivityEndpoint,
      enabled
          ? strapLiveActivityNotifyOnRequest
          : strapLiveActivityNotifyOffRequest,
      ProbeKind.liveActivity,
      timeout: timeout,
    );
    if (reply == null || reply.isEmpty || reply[0] != 0x06) return false;
    if (reply.length >= 3) return reply[2] == 0x01;
    return reply.length >= 2 && reply[1] == 0x01;
  }

  /// Sends encrypted `04` on endpoint 0x004d and keeps the raw sport list
  /// reply in [sportListRaw] and the probe log.
  Future<Uint8List?> readSportList() async {
    if (!endpointListAllows(endpointList, strapSportListEndpoint)) {
      return null;
    }
    final reply = await _queryEndpoint(
      strapSportListEndpoint,
      strapSportListRequest,
      ProbeKind.sportList,
      encrypt: true,
    );
    if (reply == null || reply.isEmpty) return null;
    sportListRaw = reply;
    log('✓ sport list (${reply.length}B)');
    return reply;
  }

  Future<Uint8List?> _queryEndpoint(
    int endpoint,
    List<int> request,
    String probeKind, {
    bool encrypt = false,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    try {
      final waiter = awaitEndpointPayload(endpoint, timeout: timeout);
      await sendEndpointPayload(endpoint, request, encrypt: encrypt);
      final reply = await waiter;
      recordProbe(probeKind, reply, endpoint: endpoint);
      return reply;
    } catch (e) {
      _cancelEndpointPayload(endpoint);
      recordProbe(probeKind, null, endpoint: endpoint);
      log('• endpoint 0x${endpoint.toRadixString(16)} query failed: $e');
      return null;
    }
  }

  Future<void> _onConnectionSizePing() async {
    try {
      await sendEndpointPayload(
        strapConnectionSizeEndpoint,
        strapConnectionSizePong,
      );
    } catch (e) {
      log('• connection size pong failed: $e');
      return;
    }
    if (endpointListAllows(endpointList, strapLiveActivityEndpoint) &&
        !_endpointWaiters.containsKey(strapLiveActivityEndpoint)) {
      await readLiveActivity();
    }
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
      recordProbe(ProbeKind.clockWrite, reply);
      // The strap may send `02 02` before the `06 01` acknowledgement.
      if (reply != null && reply.isNotEmpty && !isClockSetReply(reply)) {
        reply = await awaitEndpointPayload(strapClockEndpoint);
        recordProbe(ProbeKind.clockWrite, reply);
      }
      if (reply != null && isClockSetReply(reply)) {
        log('✓ strap clock set');
        return true;
      }
      log('• strap clock write: no 06 01 reply (link kept)');
      return false;
    } catch (e) {
      _cancelEndpointPayload(strapClockEndpoint);
      recordProbe(ProbeKind.clockWrite, null);
      log('• strap clock write failed: $e (link kept)');
      return false;
    }
  }

  /// Turns irregular rhythm monitoring on or off with `15 03 01` or `15 03 00`
  /// on the heart-rate control point. Every attempt is kept as a probe entry
  /// with the written bytes. True only when the strap accepted the write; a
  /// missing characteristic or a failed write is false and the link stays up.
  Future<bool> writeAfMonitoring(bool on) async {
    final command = <int>[0x15, 0x03, on ? 0x01 : 0x00];
    var accepted = false;
    try {
      accepted = await writeHrControlPoint(command);
    } catch (e) {
      log('• AF monitoring write failed: $e');
    }
    recordProbe(
      accepted
          ? ProbeKind.afMonitoringWrite
          : ProbeKind.afMonitoringWriteFailed,
      Uint8List.fromList(command),
    );
    log(
      '• AF monitoring ${on ? 'on' : 'off'}: ${accepted ? 'sent' : 'failed'}',
    );
    return accepted;
  }

  /// Writes [command] on the heart-rate control point (0x2A39) as a write
  /// request, so the strap answers at the GATT level. False when the strap
  /// has no such characteristic. Tests override it to run without GATT.
  @visibleForTesting
  Future<bool> writeHrControlPoint(List<int> command) async {
    final control = _hrControl;
    if (control == null) {
      log('• heart-rate control point (2A39) not found');
      return false;
    }
    await control.write(command, withoutResponse: false);
    return true;
  }

  /// Fetches one production record type while the sync has time left.
  @override
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
    void Function(DateTime cursor)? onCursor,
  }) {
    if (strapRecordType(code) == null) {
      throw ArgumentError.value(code, 'code', 'unknown type');
    }
    return _fetch(code, since, timeout: timeLeft, onCursor: onCursor);
  }

  /// Fetches one exchange of [code] at [since] for the workout pair job.
  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) {
    if (strapRecordType(code) == null) {
      throw ArgumentError.value(code, 'code', 'unknown type');
    }
    return _fetch(code, since, timeout: timeLeft, singleExchange: true);
  }

  Future<TypeFetchResult> _fetch(
    int code,
    DateTime since, {
    required Duration timeout,
    bool singleExchange = false,
    void Function(DateTime cursor)? onCursor,
  }) {
    final f = _fetcher;
    if (f == null) {
      throw StateError('fetch before the link finished connecting');
    }
    return f.fetchType(
      code,
      since,
      timeout: timeout,
      singleExchange: singleExchange,
      onRound: onCursor,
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
    final Uint8List? reply;
    try {
      await sendEndpointPayload(strapEndpointListEndpoint, const [
        strapEndpointListRequest,
      ], encrypt: false);
      reply = await waiter;
    } catch (_) {
      _cancelEndpointPayload(strapEndpointListEndpoint);
      recordProbe(ProbeKind.endpointList, null);
      rethrow;
    }
    recordProbe(ProbeKind.endpointList, reply);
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

  /// Asks the strap for its feature bits on [strapFeatureEndpoint]. Skips the
  /// ask when the endpoint list positively leaves that endpoint out. A failed
  /// or unparsed ask logs and returns null; it never fails the connection.
  Future<StrapFeatureBits?> readFeatureBits({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!endpointListAllows(endpointList, strapFeatureEndpoint)) {
      log('• feature bits: endpoint 0x0028 is not listed, skipped');
      return null;
    }
    try {
      final waiter = awaitEndpointPayload(
        strapFeatureEndpoint,
        timeout: timeout,
      );
      await sendEndpointPayload(strapFeatureEndpoint, const [
        0x01,
      ], encrypt: false);
      final reply = await waiter;
      recordProbe(ProbeKind.featureBlob, reply);
      if (reply == null || reply.isEmpty || reply[0] != 0x02) {
        log('• feature bits unknown');
        return null;
      }
      final bits = StrapFeatureBits.fromBlob(Uint8List.sublistView(reply, 1));
      if (bits == null) {
        log('• feature bits unknown');
        return null;
      }
      featureBits = bits;
      log(
        '✓ feature bits: version ${bits.version}, groups ${_groupList(bits)}',
      );
      return bits;
    } catch (e) {
      _cancelEndpointPayload(strapFeatureEndpoint);
      recordProbe(ProbeKind.featureBlob, null);
      log('• feature bits unknown: $e');
      return null;
    }
  }

  /// Asks the strap which record types it advertises. Returns the cached value
  /// when one is set. Uses endpoint 0x004b when the endpoint list names it,
  /// otherwise the control characteristic. A failure is logged, returned as
  /// null and not cached, so the caller asks every known type.
  @override
  Future<StrapAdvertisedTypes?> readAdvertisedTypes({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final cached = advertisedTypes;
    if (cached != null) return cached;

    Uint8List? reply;
    try {
      if (endpointList?.isListed(historyVersionEndpoint) == true) {
        final waiter = awaitEndpointPayload(
          historyVersionEndpoint,
          timeout: timeout,
        );
        await sendEndpointPayload(
          historyVersionEndpoint,
          historyVersionRequest,
          encrypt: false,
        );
        reply = await waiter;
      } else {
        reply = await _askHistoryVersionOverControl(timeout);
      }
    } catch (e) {
      _cancelEndpointPayload(historyVersionEndpoint);
      recordProbe(ProbeKind.historyVersion, null);
      log('• history version unknown: $e');
      return null;
    }

    recordProbe(ProbeKind.historyVersion, reply);
    if (reply == null || reply.isEmpty) {
      log('• history version unknown');
      return null;
    }
    log('history version reply: ${_hex(reply)}');
    final types = StrapAdvertisedTypes.fromReply(reply);
    if (types == null) {
      log('• history version unknown');
      return null;
    }
    advertisedTypes = types;
    return types;
  }

  /// Sends the history version request on the control characteristic and
  /// waits for the `10 00` reply.
  Future<Uint8List?> _askHistoryVersionOverControl(Duration timeout) async {
    final waiter = Completer<Uint8List>();
    _historyVersionReply = waiter;
    try {
      await writeControlCommand(historyVersionRequest);
      return await waiter.future.timeout(timeout);
    } on TimeoutException {
      return null;
    } finally {
      if (identical(_historyVersionReply, waiter)) {
        _historyVersionReply = null;
      }
    }
  }

  /// Writes one command on the control characteristic. Tests override it to
  /// serve the history version reply without a GATT link.
  @visibleForTesting
  Future<void> writeControlCommand(List<int> command) async {
    final control = _control;
    if (control == null) {
      throw StateError('control characteristic is missing');
    }
    await control.write(command, withoutResponse: true);
  }

  /// Routes one control notification. A `10 00` reply completes the history
  /// version waiter; every other notification goes to the fetch engine.
  @visibleForTesting
  void onControlValue(Uint8List value) {
    if (isTypePush(value)) {
      _onPush(value);
      return;
    }
    final waiter = _historyVersionReply;
    if (waiter != null &&
        !waiter.isCompleted &&
        value.length >= 2 &&
        value[0] == 0x10 &&
        value[1] == 0x00) {
      _historyVersionReply = null;
      waiter.complete(value);
      return;
    }
    _fetcher?.onControl(value);
  }

  @visibleForTesting
  set liveHr(LiveHrStream stream) => _liveHr = stream;

  /// Feeds one endpoint payload to the link as the comms layer would.
  @visibleForTesting
  void handleEndpointPayload(int endpoint, Uint8List payload) {
    _handlePayload(endpoint, payload);
  }

  String _groupList(StrapFeatureBits bits) {
    final groups = [
      for (var group = 1; group <= 5; group++)
        if (bits.hasGroup(group)) group,
    ];
    return groups.isEmpty ? 'none' : groups.join(', ');
  }

  String _hex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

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
    if (endpoint == strapAlarmEndpoint &&
        payload.isNotEmpty &&
        payload[0] == strapAlarmChangedPush) {
      log(
        '← endpoint 0x000f (${payload.length}B): ${_hex(payload)} (alarms changed)',
      );
      onAlarmsChanged?.call();
      return;
    }
    // Kept from the live HR control traffic that shares the endpoint.
    if (endpoint == liveHrControlEndpoint &&
        payload.isNotEmpty &&
        payload[0] == strapHealthEventPush) {
      log(
        '← endpoint 0x001d (${payload.length}B): ${_hex(payload)} (health alert)',
      );
      onHealthEvent?.call(payload);
      return;
    }
    final waiter = _endpointWaiters.remove(endpoint);
    if (waiter != null && !waiter.isCompleted) waiter.complete(payload);

    if (waiter == null &&
        endpoint == historyVersionEndpoint &&
        isTypePush(payload)) {
      _onPush(payload);
      return;
    }

    // A reply a waiter took is kept by the query that waited; every other
    // message on a kept endpoint is kept here, in receipt order.
    if (waiter == null) {
      _recordUnsolicited(endpoint, payload);
      if (endpoint == strapBatteryEndpoint) {
        final status = parseStrapBatteryStatus(payload);
        if (status != null) _applyBatteryStatus(status);
      } else if (endpoint == strapConnectionSizeEndpoint) {
        if (isConnectionSizePing(payload)) {
          unawaited(_onConnectionSizePing());
        } else {
          final size = parseConnectionPayloadSize(payload);
          if (size != null) _applyConnectionPayloadSize(size);
        }
      } else if (endpoint == strapLiveActivityEndpoint) {
        final activity = parseStrapLiveActivity(payload);
        if (activity != null) _applyLiveActivity(activity);
      } else if (endpoint == findDeviceEndpoint) {
        onFindDevicePayload?.call(payload);
      } else if (endpoint == strapHealthConfigEndpoint &&
          payload.isNotEmpty &&
          payload[0] == strapHealthConfigResponse) {
        onSettingsPush?.call(payload);
      }
    }

    // An unsolicited `03 <blob>` push replaces the stored feature bits.
    if (endpoint == strapFeatureEndpoint &&
        payload.isNotEmpty &&
        payload[0] == 0x03) {
      final bits = payload.length < 2
          ? null
          : StrapFeatureBits.fromBlob(Uint8List.sublistView(payload, 1));
      if (bits == null) {
        log('• feature bits push did not parse');
      } else {
        featureBits = bits;
        log(
          '✓ feature bits: version ${bits.version}, '
          'groups ${_groupList(bits)}',
        );
      }
    }

    _liveHr?.onEndpointPayload(endpoint, payload);
    if (endpoint == liveHrSampleEndpoint ||
        (endpoint == strapWorkoutEndpoint && isStrapWorkoutFrame(payload))) {
      return;
    }
    final hex = payload.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    log(
      '← endpoint 0x${endpoint.toRadixString(16).padLeft(4, '0')} '
      '(${payload.length}B): $hex',
    );
  }

  void _recordUnsolicited(int endpoint, Uint8List payload) {
    if (endpoint == strapFeatureEndpoint) {
      recordProbe(ProbeKind.featureBlob, payload);
    } else if (endpoint == strapClockEndpoint) {
      recordProbe(ProbeKind.clockWrite, payload);
    } else if (endpoint == liveHrControlEndpoint) {
      // The live HR stream decodes its own acks.
    } else if (endpoint == strapWorkoutEndpoint) {
      // One frame a second for the whole workout.
    } else {
      final kind =
          probeEndpointKinds[endpoint] ??
          'endpoint_${endpoint.toRadixString(16).padLeft(4, '0')}';
      recordProbe(kind, payload, endpoint: endpoint);
    }
  }

  BluetoothCharacteristic? _findBatteryCharacteristic(
    List<BluetoothService> services,
  ) {
    // Use substring match: the strap exposes 0x2A19 under a non-standard
    // service UUID, not 0x180F, so an exact service-level match fails.
    for (final s in services) {
      for (final c in s.characteristics) {
        if (c.uuid.str.toLowerCase().contains('2a19')) {
          return c;
        }
      }
    }
    return null;
  }

  /// Reads the standard 0x2A19 battery level characteristic when 0x0029 is
  /// absent from the strap's endpoint list.
  @visibleForTesting
  Future<int?> readBatteryCharacteristic() async {
    final batteryChar = _batteryChar;
    if (batteryChar == null) {
      log('• battery char (2A19) not found in any service');
      return null;
    }

    try {
      final v = await batteryChar.read();
      if (v.isNotEmpty && v[0] >= 0 && v[0] <= 100) {
        batteryPercent = v[0];
        log('• battery $batteryPercent%');
        return batteryPercent;
      }
    } catch (e) {
      log('• battery read failed: $e');
    }
    return null;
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
