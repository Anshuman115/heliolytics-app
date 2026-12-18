import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The one provider of the personal maximum heart rate and the five zones.
///
/// Ready, Live distance, Live modes and the recorder all read it, so every
/// screen classifies a reading against the same maximum. [resolve] works down
/// this list and stops at the first answer:
///
/// 1. the `GET /api/hr-zones` reply, unless its profile revision is older
///    than the cached one;
/// 2. the cached reply, when the server cannot be reached;
/// 3. the phone's own figure: a manual maximum (120 to 230), else
///    `208 - 0.7 x age` for an age of 10 to 100, else a strap PAI maximum
///    (140 to 225), else 190. These are estimates, never shown as read from
///    the server.
class HrZonesService extends GetxService {
  HrZonesService({
    required ApiService api,
    required ProfileService profile,
    required SettingsStore settings,
    DateTime Function()? now,
  }) : _api = api,
       _profile = profile,
       _settings = settings,
       _now = now ?? DateTime.now;

  static const String path = '/api/hr-zones';

  /// The last server reply, kept with its revision.
  static const String cacheKey = 'heliolytics.hr_zones_cache';

  /// The owner's own tested maximum, in bpm.
  static const String manualKey = 'heliolytics.profile_max_hr';

  /// The strap's PAI profile maximum, in bpm.
  static const String strapKey = 'heliolytics.strap_pai_max_hr';

  final ApiService _api;
  final ProfileService _profile;
  final SettingsStore _settings;
  final DateTime Function() _now;

  /// The newest resolved profile; null until the first [resolve] finishes.
  final Rxn<HrZoneProfile> current = Rxn<HrZoneProfile>();

  Future<HrZoneProfile>? _resolving;

  /// Resolves the profile now. A call while one is running joins it.
  Future<HrZoneProfile> resolve() =>
      _resolving ??= _resolve().whenComplete(() => _resolving = null);

  /// Saves the manual maximum and the five zone starts to
  /// `PUT /api/hr-zones`, then updates [current] so Ready, Live and the
  /// recorder use them at once.
  ///
  /// [maxHrBpm] null clears the owner's manual maximum; a manual maximum is
  /// 120 to 230 bpm. [zoneStartsPct] null stores the usual 50 to 90 zones;
  /// otherwise it must be five whole, rising percentages, the first at least
  /// 30 and the last below 100, with adjacent zone starts at least 2 bpm
  /// apart and the last start below the maximum. A rejected save throws
  /// [ApiException] with the server's message and leaves [current] as it was.
  Future<HrZoneProfile> save({
    int? maxHrBpm,
    List<double>? zoneStartsPct,
  }) async {
    if (maxHrBpm != null &&
        (maxHrBpm < minManualMaxHr || maxHrBpm > maxManualMaxHr)) {
      throw ArgumentError.value(maxHrBpm, 'maxHrBpm', 'must be 120 to 230');
    }
    final starts = zoneStartsPct;
    if (starts != null) {
      final maxHr = maxHrBpm ?? current.value?.maxHr ?? defaultMaxHrFallback;
      if (!validZoneStartsForMax(starts, maxHr)) {
        throw ArgumentError.value(
          starts,
          'zoneStartsPct',
          'must be five whole, rising percentages that fit maxHr',
        );
      }
    }
    final startsPayload =
        starts == null || isDefaultZoneStarts(starts)
        ? null
        : [for (final pct in starts) pct.round()];
    final request = await _api.buildJsonPut(path, {
      'maxHrBpm': maxHrBpm,
      'zoneStartsPct': startsPayload,
    });
    final response = await _api.send(request);
    final status = response.statusCode;
    if (status == null || status < 200 || status >= 300) {
      throw ApiException.forResponse(path: path, response: response);
    }
    return _applySaved(
      maxHrBpm: maxHrBpm,
      zoneStartsPct: starts == null || startsPayload == null
          ? defaultZoneStartsPct
          : [for (final pct in starts) pct.toDouble()],
    );
  }

  Future<HrZoneProfile> _applySaved({
    required int? maxHrBpm,
    required List<double> zoneStartsPct,
  }) async {
    final existing = current.value;
    final HrZoneProfile next;
    if (maxHrBpm != null) {
      await _settings.set(manualKey, maxHrBpm);
      next = HrZoneProfile(
        maxHr: maxHrBpm,
        source: MaxHrSource.manual,
        zoneStartsPct: zoneStartsPct,
        revision: existing?.revision,
        fromServer: true,
      );
    } else {
      await _settings.remove(manualKey);
      if (existing != null && existing.source != MaxHrSource.manual) {
        next = HrZoneProfile(
          maxHr: existing.maxHr,
          source: existing.source,
          zoneStartsPct: zoneStartsPct,
          revision: existing.revision,
          fromServer: existing.fromServer,
        );
      } else {
        final local = await _local();
        next = HrZoneProfile(
          maxHr: local.maxHr,
          source: local.source,
          zoneStartsPct: zoneStartsPct,
          revision: existing?.revision,
        );
      }
    }
    if (next.fromServer) {
      await _settings.set(cacheKey, jsonEncode(next.toJson()));
    } else {
      await _settings.remove(cacheKey);
    }
    current.value = next;
    return next;
  }

  Future<HrZoneProfile> _resolve() async {
    final cached = _readCache();
    var result = await _fromServer(cached);
    result ??= cached;
    result ??= await _local();
    current.value = result;
    return result;
  }

  /// The profile from the server, or [cached] when the reply is older than
  /// it; null when there is no usable reply.
  Future<HrZoneProfile?> _fromServer(HrZoneProfile? cached) async {
    if (_api.demo) return null;
    final HrZones reply;
    try {
      final data = await _api.getJsonObject(path);
      reply = HrZones.fromJson(data);
    } catch (error) {
      AppLogger.instance.log(
        'Max heart rate read failed',
        tag: 'hr_zones',
        error: error,
      );
      return null;
    }
    final bpm = reply.usableMaxHr;
    if (bpm == null) return null;
    final revision = reply.profileRevision;
    if (cached != null && (revision ?? 0) < (cached.revision ?? 0)) {
      return cached;
    }
    final profile = HrZoneProfile(
      maxHr: bpm,
      source: reply.source ?? MaxHrSource.manual,
      zoneStartsPct: reply.usableZoneStarts,
      revision: revision,
      fromServer: true,
    );
    await _settings.set(cacheKey, jsonEncode(profile.toJson()));
    return profile;
  }

  HrZoneProfile? _readCache() {
    final raw = _settings.getString(cacheKey);
    if (raw == null) return null;
    try {
      return HrZoneProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<HrZoneProfile> _local() async {
    int? age;
    try {
      final birthDate = (await _profile.fetchProfile()).birthDate;
      if (birthDate != null) age = ageOn(birthDate, today: _now());
    } catch (error) {
      AppLogger.instance.log(
        'Profile read for max heart rate failed',
        tag: 'hr_zones',
        error: error,
      );
    }
    final max = resolveLocalMaxHr(
      manual: _settings.getInt(manualKey),
      age: age,
      strapMax: _settings.getInt(strapKey),
    );
    return HrZoneProfile(maxHr: max.bpm, source: max.source);
  }
}
