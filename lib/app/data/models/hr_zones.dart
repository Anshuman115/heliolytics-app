import 'package:heliolytics/app/core/utils/hr_zones.dart';

/// `GET /api/hr-zones`: the personal maximum heart rate, where it came from
/// and the five zone start percentages.
///
/// The server sends `{maxHrBpm, source, zoneStartsPct, profileRevision,
/// modelVersion, resolvedAt}`. A server that has not shipped that shape yet
/// sends `{maxHr, source}`; both read here. The old `profile` source is the
/// owner's own value, so it reads as `manual`.
class HrZones {
  const HrZones({
    this.maxHrBpm,
    this.source,
    this.zoneStartsPct,
    this.profileRevision,
    this.modelVersion,
    this.resolvedAt,
  });

  final int? maxHrBpm;
  final MaxHrSource? source;
  final List<double>? zoneStartsPct;
  final int? profileRevision;
  final String? modelVersion;
  final DateTime? resolvedAt;

  /// [maxHrBpm] when it can be used for zones (120 to 230 bpm), else null.
  int? get usableMaxHr {
    final value = maxHrBpm;
    return value != null && value >= minManualMaxHr && value <= maxManualMaxHr
        ? value
        : null;
  }

  /// [zoneStartsPct] when they pass validation, else the defaults.
  List<double> get usableZoneStarts {
    final starts = zoneStartsPct;
    return starts != null && validZoneStarts(starts)
        ? starts
        : defaultZoneStartsPct;
  }

  factory HrZones.fromJson(Map<String, dynamic> json) {
    final starts = json['zoneStartsPct'];
    return HrZones(
      maxHrBpm: _int(json['maxHrBpm'] ?? json['maxHr']),
      source: _source(json['source']),
      zoneStartsPct: starts is List
          ? [for (final value in starts) (value as num).toDouble()]
          : null,
      profileRevision: _int(json['profileRevision']),
      modelVersion: json['modelVersion'] as String?,
      resolvedAt: switch (json['resolvedAt']) {
        final String raw => DateTime.parse(raw).toUtc(),
        _ => null,
      },
    );
  }

  Map<String, dynamic> toJson() => {
    'maxHrBpm': ?maxHrBpm,
    'source': ?source?.name,
    'zoneStartsPct': ?zoneStartsPct,
    'profileRevision': ?profileRevision,
    'modelVersion': ?modelVersion,
    'resolvedAt': ?resolvedAt?.toUtc().toIso8601String(),
  };

  static int? _int(Object? raw) => raw is num ? raw.toInt() : null;

  static MaxHrSource? _source(Object? raw) => switch (raw) {
    'manual' || 'profile' => MaxHrSource.manual,
    'learned' => MaxHrSource.learned,
    'age' => MaxHrSource.age,
    'strap' => MaxHrSource.strap,
    'fallback' => MaxHrSource.fallback,
    _ => null,
  };
}

/// The maximum heart rate, zone starts and revision one screen or one workout
/// works from, resolved once.
class HrZoneProfile {
  const HrZoneProfile({
    required this.maxHr,
    required this.source,
    this.zoneStartsPct = defaultZoneStartsPct,
    this.revision,
    this.fromServer = false,
  });

  final int maxHr;
  final MaxHrSource source;
  final List<double> zoneStartsPct;

  /// The server's profile revision; null for a phone-side estimate.
  final int? revision;

  /// True when the server sent the maximum; false when the phone worked it
  /// out alone.
  final bool fromServer;

  /// True for a number the phone worked out itself and the owner did not set,
  /// so screens never show it as a measured limit.
  bool get isEstimate => !fromServer && source != MaxHrSource.manual;

  /// The zone calculator for this maximum.
  HrZoneModel get model => HrZoneModel(maxHr: maxHr, startsPct: zoneStartsPct);

  factory HrZoneProfile.fromJson(Map<String, dynamic> json) => HrZoneProfile(
    maxHr: json['maxHr'] as int,
    source: MaxHrSource.values.byName(json['source'] as String),
    zoneStartsPct: [
      for (final value in json['zoneStartsPct'] as List)
        (value as num).toDouble(),
    ],
    revision: json['revision'] as int?,
    fromServer: json['fromServer'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'maxHr': maxHr,
    'source': source.name,
    'zoneStartsPct': zoneStartsPct,
    'revision': ?revision,
    'fromServer': fromServer,
  };
}
