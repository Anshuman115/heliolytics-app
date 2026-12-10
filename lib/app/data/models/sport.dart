/// The six sport families of the sport chooser, in display order.
enum SportFamily {
  distance,
  indoorCardio,
  strengthIntervals,
  mindBody,
  games,
  other,
}

/// One sport the phone records and sends as `sportId` in
/// `PUT /api/workouts/{clientId}`.
class Sport {
  const Sport({
    required this.id,
    required this.name,
    required this.family,
    this.strapType,
    this.gps = false,
  });

  /// The phone sport id, for example `run`.
  final String id;

  /// The name the chooser shows and search matches.
  final String name;

  /// The family the sport is grouped under.
  final SportFamily family;

  /// The strap sport type that maps to this sport, when the strap has one.
  final int? strapType;

  /// True when the phone records a route: every Distance sport except Swim.
  final bool gps;
}

/// The 45 sports, in chooser order.
const List<Sport> sportCatalog = [
  Sport(
    id: 'run',
    name: 'Run',
    family: SportFamily.distance,
    strapType: 1,
    gps: true,
  ),
  Sport(
    id: 'trail_run',
    name: 'Trail run',
    family: SportFamily.distance,
    strapType: 11,
    gps: true,
  ),
  Sport(
    id: 'walk',
    name: 'Walk',
    family: SportFamily.distance,
    strapType: 3,
    gps: true,
  ),
  Sport(
    id: 'hike',
    name: 'Hike',
    family: SportFamily.distance,
    strapType: 15,
    gps: true,
  ),
  Sport(
    id: 'mountain_hike',
    name: 'Mountain hike',
    family: SportFamily.distance,
    strapType: 10,
    gps: true,
  ),
  Sport(
    id: 'outdoor_cycling',
    name: 'Outdoor cycling',
    family: SportFamily.distance,
    strapType: 4,
    gps: true,
  ),
  Sport(
    id: 'open_water_swim',
    name: 'Swim',
    family: SportFamily.distance,
    strapType: 7,
  ),
  Sport(
    id: 'skiing',
    name: 'Skiing',
    family: SportFamily.distance,
    strapType: 46,
    gps: true,
  ),
  Sport(
    id: 'rucking',
    name: 'Rucking',
    family: SportFamily.distance,
    gps: true,
  ),
  Sport(
    id: 'dog_walking',
    name: 'Dog walking',
    family: SportFamily.distance,
    gps: true,
  ),
  Sport(
    id: 'treadmill',
    name: 'Treadmill',
    family: SportFamily.indoorCardio,
    strapType: 2,
  ),
  Sport(
    id: 'indoor_walk',
    name: 'Indoor walk',
    family: SportFamily.indoorCardio,
    strapType: 40,
  ),
  Sport(
    id: 'indoor_cycling',
    name: 'Indoor cycling',
    family: SportFamily.indoorCardio,
    strapType: 8,
  ),
  Sport(
    id: 'spin_bike',
    name: 'Spin bike',
    family: SportFamily.indoorCardio,
    strapType: 143,
  ),
  Sport(
    id: 'elliptical',
    name: 'Elliptical',
    family: SportFamily.indoorCardio,
    strapType: 9,
  ),
  Sport(
    id: 'rowing_machine',
    name: 'Rowing machine',
    family: SportFamily.indoorCardio,
    strapType: 23,
  ),
  Sport(
    id: 'stairs',
    name: 'Stairs',
    family: SportFamily.indoorCardio,
    strapType: 108,
  ),
  Sport(
    id: 'stepper',
    name: 'Stepper',
    family: SportFamily.indoorCardio,
    strapType: 58,
  ),
  Sport(
    id: 'jump_rope',
    name: 'Jump rope',
    family: SportFamily.indoorCardio,
    strapType: 21,
  ),
  Sport(
    id: 'pool_swim',
    name: 'Pool swim',
    family: SportFamily.indoorCardio,
    strapType: 6,
  ),
  Sport(
    id: 'aerobics',
    name: 'Aerobics',
    family: SportFamily.indoorCardio,
    strapType: 51,
  ),
  Sport(
    id: 'dance',
    name: 'Dance',
    family: SportFamily.indoorCardio,
    strapType: 76,
  ),
  Sport(
    id: 'strength',
    name: 'Strength',
    family: SportFamily.strengthIntervals,
    strapType: 52,
  ),
  Sport(
    id: 'hiit',
    name: 'HIIT',
    family: SportFamily.strengthIntervals,
    strapType: 49,
  ),
  Sport(
    id: 'core',
    name: 'Core',
    family: SportFamily.strengthIntervals,
    strapType: 50,
  ),
  Sport(
    id: 'cross_training',
    name: 'Cross training',
    family: SportFamily.strengthIntervals,
    strapType: 130,
  ),
  Sport(
    id: 'climbing',
    name: 'Climbing',
    family: SportFamily.strengthIntervals,
    strapType: 194,
  ),
  Sport(
    id: 'rock_climbing',
    name: 'Rock climbing',
    family: SportFamily.strengthIntervals,
    strapType: 70,
  ),
  Sport(
    id: 'battle_rope',
    name: 'Battle rope',
    family: SportFamily.strengthIntervals,
    strapType: 167,
  ),
  Sport(
    id: 'free_training',
    name: 'Free training',
    family: SportFamily.strengthIntervals,
    strapType: 5,
  ),
  Sport(id: 'yoga', name: 'Yoga', family: SportFamily.mindBody, strapType: 60),
  Sport(
    id: 'pilates',
    name: 'Pilates',
    family: SportFamily.mindBody,
    strapType: 61,
  ),
  Sport(
    id: 'stretching',
    name: 'Stretching',
    family: SportFamily.mindBody,
    strapType: 53,
  ),
  Sport(
    id: 'tai_chi',
    name: 'Tai chi',
    family: SportFamily.mindBody,
    strapType: 100,
  ),
  Sport(
    id: 'football',
    name: 'Football',
    family: SportFamily.games,
    strapType: 18,
  ),
  Sport(
    id: 'cricket',
    name: 'Cricket',
    family: SportFamily.games,
    strapType: 78,
  ),
  Sport(
    id: 'basketball',
    name: 'Basketball',
    family: SportFamily.games,
    strapType: 85,
  ),
  Sport(
    id: 'badminton',
    name: 'Badminton',
    family: SportFamily.games,
    strapType: 92,
  ),
  Sport(id: 'tennis', name: 'Tennis', family: SportFamily.games, strapType: 17),
  Sport(
    id: 'table_tennis',
    name: 'Table tennis',
    family: SportFamily.games,
    strapType: 89,
  ),
  Sport(
    id: 'volleyball',
    name: 'Volleyball',
    family: SportFamily.games,
    strapType: 88,
  ),
  Sport(id: 'squash', name: 'Squash', family: SportFamily.games, strapType: 81),
  Sport(id: 'golf', name: 'Golf', family: SportFamily.games, strapType: 83),
  Sport(
    id: 'martial_arts',
    name: 'Martial arts',
    family: SportFamily.other,
    strapType: 103,
  ),
  Sport(
    id: 'skating',
    name: 'Skating',
    family: SportFamily.other,
    strapType: 44,
  ),
];

/// The sport with [id], or null when the catalog has none.
Sport? sportById(String id) {
  for (final sport in sportCatalog) {
    if (sport.id == id) return sport;
  }
  return null;
}

/// The sport whose strap sport type is [type], or null when the catalog has
/// none.
Sport? sportForStrapType(int type) {
  for (final sport in sportCatalog) {
    if (sport.strapType == type) return sport;
  }
  return null;
}

/// The sports of [family], in catalog order.
List<Sport> sportsIn(SportFamily family) =>
    sportCatalog.where((sport) => sport.family == family).toList();

/// The sports whose name contains [text], ignoring case. A name that starts
/// with [text] comes before the rest; each group keeps catalog order. Empty
/// text returns no sports.
List<Sport> searchSports(String text) {
  final query = text.trim().toLowerCase();
  if (query.isEmpty) return const [];
  final startsWith = <Sport>[];
  final contains = <Sport>[];
  for (final sport in sportCatalog) {
    final name = sport.name.toLowerCase();
    if (name.startsWith(query)) {
      startsWith.add(sport);
    } else if (name.contains(query)) {
      contains.add(sport);
    }
  }
  return [...startsWith, ...contains];
}
