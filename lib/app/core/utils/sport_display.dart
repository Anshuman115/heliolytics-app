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
SportFamily? activitySportFamily({
  required int sportType,
  String? sportId,
}) => activitySport(sportType: sportType, sportId: sportId)?.family;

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

/// The sport tile icon for an activity, preferring the family of [sportId]
/// over the strap type; name and id heuristics fill the rest.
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
