import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';

/// The words the Body screen puts around its numbers. Copy lives in the
/// views; the controller only supplies numbers and states.
abstract final class BodyCopy {
  static const String back = 'Back';
  static const String heartRateChart = 'Heart rate chart';
  static const String heartRate = 'HEART RATE';
  static const String startLive = 'Start live';
  static const String live = 'Live';
  static const String connecting = 'Connecting';
  static const String waiting = 'Waiting for first beat';
  static const String bpm = 'bpm';

  static const String noteSteady = 'steady';
  static const String noteNow = 'now';
  static const String noteOneSec = 'one sec';
  static const String noteResting = 'resting';
  static const String noteNoBeats = 'no beats';
  static const String noteLearningYou = 'learning you';
  static const String noteNoSpo2 = 'no SpO2';

  static const String vitals = 'VITALS';
  static const String allNormal = 'All normal';
  static const String building = 'Building';
  static const String offSuffix = ' off';
  static const String of = ' of ';

  static const String minuteHeartRate = 'MINUTE HEART RATE';
  static const String avg = 'Avg';
  static const String min = 'Min';
  static const String max = 'Max';
  static const String points = 'Pts';
  static const List<String> hourAxis = ['00', '06', '12', '18', '23'];

  static const String everySecond = 'EVERY SECOND';
  static const String backToDay = 'Back to day';
  static const String notSyncedYet = 'Not synced yet';

  static const String nothingMeasured = 'Nothing measured today.';
  static const String noMinuteBeats = 'No minute beats.';
  static const String noHeartRateToday = 'No heart rate today.';
  static const String strapRecordedNothing = 'Strap recorded nothing.';

  static const String spotReadings = 'SPOT READINGS';
  static const String spotReadingsShort = 'Spot readings';
  static const String noneToday = 'None today';
  static const String stressPrefix = 'Stress ';

  static const String baseline = 'BASELINE';
  static const String baselineHint = 'Tiers settle at 14 nights.';
  static const String overnightBaseline = 'OVERNIGHT BASELINE';

  static const String noBodyData = 'No body data';
  static const String hasNoReadings = ' has no readings.';
  static const String syncNow = 'Sync now';

  static const String couldNotLoad = 'Could not load';
  static const String bodyDidNotArrive = "Body data didn't arrive.";
  static const String retry = 'Retry';

  static const String loading = 'Loading';
  static const String linking = 'Linking';
  static const String liveSession = 'Live session';
  static const String streamingNow = 'Streaming now';
  static const String synced = 'Synced ';
  static const String ago = ' ago';
  static const String syncedNow = 'Synced now';
  static const String notSynced = 'Not synced';
  static const String noSpo2Tonight = 'No SpO2 tonight';
  static const String liveCouldNotStart = 'Live HR could not start';
  static const String liveStopped = 'Strap disconnected. Live stopped';

  static const String deviceName = 'Helio strap';

  static String label(BodyVital vital) => switch (vital) {
    BodyVital.breath => 'Breath',
    BodyVital.spo2 => 'SpO2',
    BodyVital.rhr => 'RHR',
    BodyVital.hrv => 'HRV',
    BodyVital.temp => 'Temp',
    BodyVital.stress => 'Stress',
  };

  static String? unit(BodyVital vital) => switch (vital) {
    BodyVital.breath => 'rpm',
    BodyVital.spo2 => '%',
    BodyVital.rhr => 'bpm',
    BodyVital.hrv => 'ms',
    BodyVital.temp => '\u00b0',
    BodyVital.stress => null,
  };

  static String status(BodyVitalStatus status) => switch (status) {
    BodyVitalStatus.within => 'within',
    BodyVitalStatus.high => 'high',
    BodyVitalStatus.low => 'low',
    BodyVitalStatus.missing => 'no reading',
    BodyVitalStatus.baseline => 'baseline',
  };

  static String stressCaption(StressZone zone) => switch (zone) {
    StressZone.low => 'Low \u00b7 open',
    StressZone.medium => 'Medium \u00b7 open',
    StressZone.high => 'High \u00b7 open',
  };
}
