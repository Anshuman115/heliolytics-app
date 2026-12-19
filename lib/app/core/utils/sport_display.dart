import 'package:flutter/widgets.dart' show IconData;

import 'package:heliolytics/app/core/utils/sport_labels.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';

/// The display title of an activity row or detail: the server's sport name
/// when it sent one, else the phone catalog sport named by [sportId], else
/// the strap sport label for [sportType].
String activityTitle({
  required int sportType,
  String? sportName,
  String? sportId,
}) {
  final name = sportName?.trim() ?? '';
  if (name.isNotEmpty) return name;
  final sport = sportId == null ? null : sportById(sportId);
  if (sport != null) return sport.name;
  return sportLabel(sportType);
}

/// The catalog sport behind an activity: the phone sport named by [sportId]
/// when set, otherwise the strap sport of [sportType].
Sport? activitySport({required int sportType, String? sportId}) =>
    sportId == null ? sportForStrapType(sportType) : sportById(sportId);

/// The sport family of an activity, preferring the phone catalog [sportId].
SportFamily? activitySportFamily({required int sportType, String? sportId}) =>
    activitySport(sportType: sportType, sportId: sportId)?.family;

/// True for a mind and body activity. With a phone [sportId] the catalog
/// family decides; without one the strap type or the title is used.
bool activityIsMind({
  required String title,
  required int sportType,
  String? sportId,
}) {
  if (sportId != null) {
    return sportById(sportId)?.family == SportFamily.mindBody;
  }
  if (sportForStrapType(sportType)?.family == SportFamily.mindBody) {
    return true;
  }
  final name = title.toLowerCase();
  const mindWords = [
    'yoga',
    'pilates',
    'stretch',
    'medit',
    'breath',
    'tai chi',
  ];
  return mindWords.any(name.contains);
}

/// The glyph OpenPencil draws for a catalog sport id, or null when the sport
/// has none and its family decides.
IconData? _sportGlyph(String id) => switch (id) {
  'run' || 'walk' || 'treadmill' || 'indoor_walk' => TdIcons.footprints,
  'trail_run' => TdIcons.trees,
  'hike' => TdIcons.mountain,
  'mountain_hike' || 'skiing' || 'rock_climbing' => TdIcons.mountainSnow,
  'outdoor_cycling' || 'indoor_cycling' || 'spin_bike' => TdIcons.bike,
  'open_water_swim' || 'pool_swim' || 'battle_rope' => TdIcons.waves,
  'rucking' => TdIcons.backpack,
  'dog_walking' => TdIcons.dog,
  'elliptical' || 'stretching' => TdIcons.activity,
  'rowing_machine' || 'cross_training' => TdIcons.repeat,
  'hiit' => TdIcons.flame,
  'stairs' || 'stepper' => TdIcons.trendingUp,
  'jump_rope' || 'martial_arts' => TdIcons.zap,
  'aerobics' => TdIcons.heartPulse,
  'dance' => TdIcons.music,
  'strength' || 'free_training' => TdIcons.dumbbell,
  'core' || 'cricket' => TdIcons.target,
  'climbing' => TdIcons.mountain,
  'yoga' => TdIcons.flower2,
  'pilates' => TdIcons.personStanding,
  'tai_chi' => TdIcons.leaf,
  'football' ||
  'basketball' ||
  'tennis' ||
  'table_tennis' ||
  'volleyball' ||
  'squash' => TdIcons.circle,
  'badminton' || 'skating' => TdIcons.wind,
  'golf' => TdIcons.flag,
  _ => null,
};

/// The sport tile icon for an activity: the per-sport glyph of the catalog
/// sport when it has one, else its family, with name heuristics for the rest.
/// Every surface uses this one mapping.
IconData sportIconFor({
  required String title,
  String? sportId,
  int? sportType,
}) {
  final sport = sportId != null
      ? sportById(sportId)
      : (sportType == null ? null : sportForStrapType(sportType));
  final family = sport?.family;
  final id = sportId ?? sport?.id ?? '';
  final name = title.toLowerCase();

  final glyph = sport == null ? null : _sportGlyph(sport.id);
  if (glyph != null) return glyph;
  if (family == SportFamily.mindBody) return TdIcons.flower2;
  if (family == SportFamily.strengthIntervals) {
    if (id == 'hiit' ||
        name.contains('hiit') ||
        name.contains('interval') ||
        name.contains('jump rope')) {
      return TdIcons.zap;
    }
    return TdIcons.dumbbell;
  }
  if (family == SportFamily.games) return TdIcons.trophy;

  if (id.contains('cycling') ||
      id == 'spin_bike' ||
      name.contains('cycling') ||
      name.contains('cycl') ||
      name.contains('spin') ||
      name.contains('bike') ||
      name.contains('ride')) {
    return TdIcons.bike;
  }
  if (id.contains('swim') || name.contains('swim')) return TdIcons.waves;
  if (id.contains('walk') || name.contains('walk')) {
    return TdIcons.personStanding;
  }

  if (name.contains('hiit') ||
      name.contains('interval') ||
      name.contains('jump rope')) {
    return TdIcons.zap;
  }
  if (name.contains('strength') || name.contains('weight')) {
    return TdIcons.dumbbell;
  }
  if (name.contains('yoga') ||
      name.contains('pilates') ||
      name.contains('stretch') ||
      name.contains('medit') ||
      name.contains('breath')) {
    return TdIcons.flower2;
  }
  if (family == SportFamily.indoorCardio || family == SportFamily.other) {
    return TdIcons.activity;
  }
  return TdIcons.footprints;
}
