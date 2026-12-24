import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/data/services/strap/band_link_when_free.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_settings_codec.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_exchange.dart';

/// The keys of the health group `08` (Reference §4.2).
enum StrapHealthSetting {
  interval(0x01, strapHealthTypeByte),
  highAlert(0x02, strapHealthTypeByte),
  lowAlert(0x03, strapHealthTypeByte),
  activityHr(0x04, strapHealthTypeBool),
  detailedSleep(0x11, strapHealthTypeBool),
  sleepBreathing(strapHealthKeySleepBreathing, strapHealthTypeBool),
  stress(0x13, strapHealthTypeBool),
  stressBuzz(0x14, strapHealthTypeBool),
  allDaySpo2(strapHealthKeyAllDay, strapHealthTypeBool),
  lowSpo2Alert(strapHealthKeyLowAlert, strapHealthTypeByte),
  broadcast(0x83, strapHealthTypeBool);

  const StrapHealthSetting(this.key, this.type);

  final int key;
  final int type;
}

/// The interval values that are not a number of minutes above one.
const int strapHrIntervalEveryMinute = 0x01;
const int strapHrIntervalContinuous = 0xfe;

/// Gadgetbridge calls this automatic; our Reference does not list it.
const int strapHrIntervalAutomatic = 0xff;

/// What the strap reports for one setting.
sealed class StrapHealthReading {
  const StrapHealthReading();
}

final class StrapHealthNotReported extends StrapHealthReading {
  const StrapHealthNotReported();
}

final class StrapHealthOff extends StrapHealthReading {
  const StrapHealthOff();
}

final class StrapHealthOn extends StrapHealthReading {
  const StrapHealthOn();
}

/// A choice other than off: bpm, percent or an interval.
final class StrapHealthAt extends StrapHealthReading {
  const StrapHealthAt(this.value);

  final int value;
}

/// A written value the strap does not hold on read-back.
class StrapHealthUnconfirmed {
  const StrapHealthUnconfirmed(this.setting, this.requested, this.actual);

  final StrapHealthSetting setting;
  final int requested;

  /// Null when the strap no longer reports the setting.
  final int? actual;
}

class StrapHealthSettingsFailure implements Exception {
  const StrapHealthSettingsFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every setting of the strap's health group. Nothing is written unless a
/// setter is called, and never a key the strap did not report.
class StrapHealthSettingsService extends GetxService {
  StrapHealthSettingsService({
    required BandSessionService band,
    required StrapHealthPreferencesStorage preferences,
  }) : _band = band,
       _preferences = preferences {
    _pushes = band.settingsPushes.listen(_onPush);
    _link = band.snapshot.listen((next) {
      if (!next.isConnected) group.value = null;
    });
  }

  final BandSessionService _band;
  final StrapHealthPreferencesStorage _preferences;
  late final StreamSubscription<Uint8List> _pushes;
  late final StreamSubscription<BandSessionSnapshot> _link;

  /// The group as last read or pushed; null before a read and after the link
  /// drops.
  final Rxn<StrapSettingsGroup> group = Rxn();

  StrapHealthReading reading(StrapHealthSetting setting) {
    final entry = _entry(group.value, setting);
    if (entry == null) return const StrapHealthNotReported();
    final value = entry.number!;
    if (value == 0) return const StrapHealthOff();
    return entry.type == strapHealthTypeBool
        ? const StrapHealthOn()
        : StrapHealthAt(value);
  }

  /// The strap's own nonzero choices; empty when it gave none.
  List<int> choices(StrapHealthSetting setting) =>
      _choices(_entry(group.value, setting));

  Future<void> refresh() => _withStrap(_read);

  /// Turns [setting] on or off. A high alert turns on at the strap's last
  /// choice, a low alert at its first.
  Future<List<StrapHealthUnconfirmed>> setSwitch(
    StrapHealthSetting setting,
    bool on,
  ) => _change((before) {
    final entry = _reported(before, setting);
    if (entry.type == strapHealthTypeBool) return {setting: on ? 1 : 0};
    if (!on) return {setting: 0};
    final offered = _choices(entry);
    final value = switch (setting) {
      StrapHealthSetting.highAlert => offered.lastOrNull,
      StrapHealthSetting.lowAlert => offered.firstOrNull,
      _ => null,
    };
    if (value == null) {
      throw const StrapHealthSettingsFailure('Choose a value to turn this on.');
    }
    return {setting: value};
  });

  /// Writes one of the strap's [choices], or 0 for off.
  Future<List<StrapHealthUnconfirmed>> setValue(
    StrapHealthSetting setting,
    int value,
  ) => setValues({setting: value});

  /// [setValue] for several settings in one message.
  Future<List<StrapHealthUnconfirmed>> setValues(
    Map<StrapHealthSetting, int> values,
  ) => _change((before) {
    for (final MapEntry(key: setting, :value) in values.entries) {
      final entry = _reported(before, setting);
      if (value != 0 &&
          value != entry.number &&
          !_choices(entry).contains(value)) {
        throw const StrapHealthSettingsFailure(
          'The strap does not offer that value.',
        );
      }
    }
    return values;
  });

  Future<List<StrapHealthUnconfirmed>> _change(
    Map<StrapHealthSetting, int> Function(StrapSettingsGroup before) valuesFor,
  ) => _withStrap(byHand: true, (link, protocolVersion) async {
    final before = await _read(link, protocolVersion);
    final requested = valuesFor(before);
    final target = _coupled(before, requested);
    for (final MapEntry(key: setting, :value) in target.entries) {
      _requireAllowed(before, target, setting, value);
    }
    final wanted = {...target}
      ..removeWhere((key, value) => _entry(before, key)!.number == value);
    Future<void> rememberWhere(
      bool Function(StrapHealthSetting setting) held,
    ) async {
      for (final setting in requested.keys) {
        if (held(setting)) await _rememberChoice(setting, target[setting]!);
      }
    }

    if (wanted.isEmpty) {
      await rememberWhere((_) => true);
      return const [];
    }
    _requireChangeable(before, wanted.keys);
    final accepted = await _write(link, before, wanted);
    if (accepted) await rememberWhere((_) => true);
    final after = await _read(link, protocolVersion);
    if (!accepted) {
      await rememberWhere(
        (setting) => _entry(after, setting)?.number == target[setting],
      );
    }
    return [
      for (final MapEntry(key: written, value: requested) in wanted.entries)
        if (_entry(after, written)?.number != requested)
          StrapHealthUnconfirmed(
            written,
            requested,
            _entry(after, written)?.number,
          ),
    ];
  });

  static StrapSettingEntry _reported(
    StrapSettingsGroup group,
    StrapHealthSetting setting,
  ) =>
      _entry(group, setting) ??
      (throw const StrapHealthSettingsFailure(
        'The strap does not report this setting.',
      ));

  void _requireAllowed(
    StrapSettingsGroup group,
    Map<StrapHealthSetting, int> target,
    StrapHealthSetting setting,
    int value,
  ) {
    if (value == 0) return;
    switch (setting) {
      case StrapHealthSetting.highAlert || StrapHealthSetting.lowAlert:
        final interval =
            target[StrapHealthSetting.interval] ??
            _entry(group, StrapHealthSetting.interval)?.number;
        if (interval != null && !allowsHrAlerts(interval)) {
          throw const StrapHealthSettingsFailure(
            'Heart rate alerts need continuous or every-minute measurement.',
          );
        }
      case StrapHealthSetting.lowSpo2Alert:
        if (_entry(group, StrapHealthSetting.allDaySpo2)?.number == 0) {
          throw const StrapHealthSettingsFailure(
            'Turn on automatic SpO2 first.',
          );
        }
      default:
    }
  }

  void _requireChangeable(
    StrapSettingsGroup group,
    Iterable<StrapHealthSetting> settings,
  ) {
    for (final setting in settings) {
      final entry = _entry(group, setting)!;
      if (entry.disabled == true || entry.locked == true) {
        throw const StrapHealthSettingsFailure(
          'The strap does not allow changing this.',
        );
      }
    }
  }

  /// Whether the high and low alerts can buzz at [interval]. Automatic is not
  /// known to stop them, so nothing is turned off for it.
  static bool allowsHrAlerts(int interval) =>
      interval == strapHrIntervalEveryMinute ||
      interval == strapHrIntervalContinuous ||
      interval == strapHrIntervalAutomatic;

  /// [requested] and what has to change with it (Reference §4.3).
  Map<StrapHealthSetting, int> _coupled(
    StrapSettingsGroup group,
    Map<StrapHealthSetting, int> requested,
  ) {
    final wanted = {...requested};
    final interval = requested[StrapHealthSetting.interval];
    if (interval == null) return wanted;
    if (!allowsHrAlerts(interval)) {
      for (final alert in const [
        StrapHealthSetting.highAlert,
        StrapHealthSetting.lowAlert,
      ]) {
        if (_entry(group, alert) != null) wanted[alert] = 0;
      }
    }
    if (interval == strapHrIntervalContinuous &&
        _entry(group, StrapHealthSetting.activityHr) != null) {
      wanted[StrapHealthSetting.activityHr] = 1;
    }
    return wanted;
  }

  /// A sync re-applies the saved SpO2 choices, so they follow this one.
  Future<void> _rememberChoice(StrapHealthSetting setting, int value) async {
    if (setting == StrapHealthSetting.allDaySpo2) {
      await _preferences.saveAllDay(value != 0);
    } else if (setting == StrapHealthSetting.lowSpo2Alert) {
      await _preferences.saveLowAlert(value);
    }
  }

  /// The reported entry, when it has a type this setting can be read as.
  /// Stress keeps whichever of the two the strap reports.
  static StrapSettingEntry? _entry(
    StrapSettingsGroup? group,
    StrapHealthSetting setting,
  ) {
    final entry = group?[setting.key];
    final usable =
        entry?.type == setting.type ||
        setting == StrapHealthSetting.stress &&
            entry?.type == strapHealthTypeByte;
    return usable ? entry : null;
  }

  static List<int> _choices(StrapSettingEntry? entry) => [
    if (entry?.type == strapHealthTypeByte)
      for (final value in entry?.options ?? const <int>[])
        if (value != 0) value,
  ];

  Future<T> _withStrap<T>(
    Future<T> Function(BandLink link, int protocolVersion) body, {
    bool byHand = false,
  }) async {
    if (byHand) _band.endOwnerHold();
    try {
      return await _band.withLinkWhenFree(
        BandSessionOp.strapConfig,
        (link) async => body(link, await _askProtocolVersion(link)),
      );
    } on BandUnavailable catch (e) {
      throw StrapHealthSettingsFailure(e.message);
    }
  }

  /// It controls how the entries of a read are framed (Reference §4.1).
  Future<int> _askProtocolVersion(BandLink link) async {
    final reply = await strapExchange(link, strapHealthConfigEndpoint, const [
      0x01,
    ], isReply: (reply) => reply.length >= 2 && reply[0] == 0x02);
    if (reply == null) throw _noAnswer;
    return reply[1];
  }

  static const _noAnswer = StrapHealthSettingsFailure(
    'The strap did not answer.',
  );

  Future<StrapSettingsGroup> _read(BandLink link, int protocolVersion) async {
    final reply = await strapExchange(
      link,
      strapHealthConfigEndpoint,
      const [strapHealthConfigRequest, 0x01, strapHealthGroup, 0x00],
      // A failure may carry no group.
      isReply: (reply) =>
          reply.length >= 3 &&
          reply[0] == strapHealthConfigResponse &&
          (reply[1] != 0x01 || reply[2] == strapHealthGroup),
    );
    if (reply == null) throw _noAnswer;
    final read = parseSettingsGroup(reply, protocolVersion: protocolVersion);
    if (read == null) {
      throw const StrapHealthSettingsFailure(
        'The strap did not send its health settings.',
      );
    }
    return group.value = read;
  }

  /// True when the strap accepted the write, false when it did not answer.
  Future<bool> _write(
    BandLink link,
    StrapSettingsGroup before,
    Map<StrapHealthSetting, int> wanted,
  ) async {
    final reply = await strapExchange(
      link,
      strapHealthConfigEndpoint,
      encodeSettingsWrite(strapHealthGroup, before.version, [
        for (final MapEntry(key: setting, :value) in wanted.entries)
          (key: setting.key, type: before[setting.key]!.type, value: value),
      ]),
      isReply: (reply) => reply.length >= 2 && reply[0] == strapHealthConfigAck,
    );
    // Without an answer the strap may still have taken it: the read-back says.
    if (reply == null) return false;
    if (reply[1] != 0x01) {
      throw const StrapHealthSettingsFailure(
        'The strap did not accept the change.',
      );
    }
    return true;
  }

  void _onPush(Uint8List payload) {
    final current = group.value;
    final push = parseSettingsGroup(payload);
    if (current == null || push?.group != strapHealthGroup) return;
    group.value = current.merge(push!);
  }

  @override
  void onClose() {
    _pushes.cancel();
    _link.cancel();
    super.onClose();
  }
}
