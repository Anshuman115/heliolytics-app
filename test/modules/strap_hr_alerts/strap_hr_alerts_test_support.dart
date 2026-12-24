import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';

import '../../support/memory_settings.dart';
import '../../support/scripted_strap.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

/// A link whose AF write the test scripts and whose settings frames go to
/// the scripted strap.
class HrLink extends ScriptedLink {
  HrLink(this.fixture) : super(fixture._reply);

  final HrAlertsFixture fixture;

  @override
  Future<bool> writeAfMonitoring(bool on) async {
    fixture.afWrites.add(on);
    final gate = fixture.afGate;
    if (gate != null) await gate.future;
    return fixture.afAccepts;
  }
}

class HrBand extends ScriptedBand with _ServiceLifecycle {
  HrBand(HrLink super.link, {super.connected});

  final pushes = StreamController<Uint8List>.broadcast(sync: true);

  @override
  Stream<Uint8List> get settingsPushes => pushes.stream;

  @override
  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) async {
    final fixture = (link as HrLink).fixture;
    if (fixture.busy) throw const BandUnavailable('Strap busy');
    await fixture.gate?.future;
    return super.withLink(op, body);
  }
}

/// 14:30 IST on 11 December 2026.
final DateTime hrAlertsNow = DateTime.utc(2026, 12, 11, 9);

const int interval = 0x01;
const int highKey = 0x02;
const int lowKey = 0x03;
const int stressBuzzKey = 0x14;

/// The strap one Heart-rate alerts test runs against: the real settings
/// service over scripted frames, holding what was written to it.
class HrAlertsFixture {
  HrAlertsFixture({
    bool connected = true,
    Map<int, int>? values,
    DateTime? readAt,
  }) : values = values ?? {interval: 0xfe, highKey: 150, lowKey: 45},
       readAt = readAt ?? hrAlertsNow {
    link = HrLink(this);
    band = HrBand(link, connected: connected);
    when(() => sync.manualSync()).thenAnswer((call) async {
      connectCalls++;
      return const SyncNothingNew();
    });
  }

  /// What the strap holds; a missing key is not reported.
  final Map<int, int> values;
  final DateTime readAt;

  final Map<int, List<int>> choices = {
    interval: [0x00, 0x01, 0x05, 0x0a, 0x1e, 0xfe],
    highKey: [0, 100, 120, 140, 150, 160, 200],
    lowKey: [0, 40, 45, 50, 60],
  };

  /// Keys whose writes the strap takes and then does not hold.
  final Set<int> ignored = {};
  final Set<int> locked = {};
  bool refuses = false;
  bool silent = false;
  bool busy = false;
  Completer<void>? gate;

  late final HrLink link;
  late final HrBand band;
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  int connectCalls = 0;

  List<String> get writes =>
      link.sent.where((frame) => frame.startsWith('05')).toList();

  List<int> report() => [
    0x04,
    0x01,
    0x08,
    0x01,
    0x01,
    values.length,
    for (final MapEntry(:key, :value) in values.entries) ...[
      ..._entry(key, value),
      if (locked.isNotEmpty) ...[0, 0, locked.contains(key) ? 1 : 0],
    ],
  ];

  List<int> _entry(int key, int value) {
    final offered = choices[key];
    return offered == null
        ? [key, 0x0b, value]
        : [key, 0x10, value, offered.length, ...offered];
  }

  List<List<int>>? _reply(List<int> payload) {
    if (silent) return null;
    switch (payload.first) {
      case 0x01:
        return [
          [0x02, 0x05],
        ];
      case 0x03:
        return [report()];
      default:
        if (refuses) {
          return [
            [0x06, 0x02],
          ];
        }
        for (var at = 5; at + 2 < payload.length; at += 3) {
          if (!ignored.contains(payload[at])) {
            values[payload[at]] = payload[at + 2];
          }
        }
        return [
          [0x06, 0x01],
        ];
    }
  }

  /// Sends the strap's current values as a push.
  void push() => band.pushes.add(Uint8List.fromList(report()));

  /// The phone's AF switch store, shared with [afMonitoring].
  late final SettingsStore afStore = testSettings;
  final List<bool> afWrites = [];
  bool afAccepts = true;
  Completer<void>? afGate;
  late final AfMonitoringService afMonitoring = AfMonitoringService(
    afStore,
    band,
  );

  late final StrapHealthSettingsService settings = StrapHealthSettingsService(
    band: band,
    preferences: StrapHealthPreferencesStorage(testSettings),
  );

  late final StrapHrAlertsController controller = StrapHrAlertsController(
    settings: settings,
    band: band,
    sync: sync,
    afMonitoring: afMonitoring,
    now: () => readAt,
  );

  /// Registers this fixture's controller over its services.
  StrapHrAlertsController put() {
    Get.put(controller);
    return controller;
  }
}
