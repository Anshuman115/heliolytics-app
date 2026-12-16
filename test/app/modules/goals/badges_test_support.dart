import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';

class MockBadgeSeenStorage extends Mock implements BadgeSeenStorage {}

/// One badge as the server sends it.
Badge badge(
  String id, {
  BadgeGroup? group = BadgeGroup.firsts,
  DateTime? earnedAt,
  int? have,
  int? need,
  String? unit,
}) => Badge(
  id: id,
  group: group,
  earnedAt: earnedAt,
  have: have,
  need: need,
  unit: unit,
);

/// The eight badges the OpenPencil frames draw: six earned in firsts, two started in
/// milestones, one earned and three locked in streaks.
Badges openPencilBadges() => Badges(
  badges: [
    badge('activity', earnedAt: DateTime.utc(2026, 9, 1)),
    badge('footprints', earnedAt: DateTime.utc(2026, 9, 2)),
    badge('flag', earnedAt: DateTime.utc(2026, 9, 3)),
    badge('house', earnedAt: DateTime.utc(2026, 9, 4)),
    badge('dumbbell', earnedAt: DateTime.utc(2026, 9, 5)),
    badge('target', earnedAt: DateTime.utc(2026, 9, 6)),
    badge('route', group: BadgeGroup.milestones, have: 2, need: 5),
    badge('trending', group: BadgeGroup.milestones, have: 0, need: 5),
    badge('4w', group: BadgeGroup.streaks, earnedAt: DateTime.utc(2026, 8, 1)),
    badge('12w', group: BadgeGroup.streaks, have: 7, need: 12),
  ],
);
