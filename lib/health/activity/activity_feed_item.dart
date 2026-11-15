import 'package:heliolytics/health/activity/activity_detail_payload.dart';
import 'package:heliolytics/health/data/activity_metric.dart';
import 'package:heliolytics/health/activity/sport_labels.dart';

class ActivityFeedItem {
  const ActivityFeedItem(this.activity);

  final ActivityMetric activity;

  String get title => activity.sportName.isEmpty
      ? sportLabel(activity.sportType)
      : activity.sportName;
  DateTime get startedAt => activity.startedAt;
  int get durationSec => activity.durationSec;
  int get sportType => activity.sportType;
  ActivityDetailPayload get payload => ActivityDetailPayload(activity);

}
