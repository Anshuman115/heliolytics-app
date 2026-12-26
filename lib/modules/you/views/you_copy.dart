import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/unit_formatters.dart';

/// The words the You screen puts around its numbers.
abstract final class YouCopy {
  static const String editProfile = 'Edit profile';
  static const String title = 'You';
  static const String percent = '%';
  static const String empty = '\u2014';
  static const String notLoaded = 'Not loaded';

  // Profile hero.
  static const String profileFallback = 'Your profile';
  static const String addDetails = 'Add details to start';
  static const String add = 'Add';
  static const String separator = ' \u00b7 ';
  static const String centimetres = ' cm';
  static const String kilograms = ' kg';
  static const String recovery = 'RECOVERY';
  static const String sleep = 'SLEEP';

  // Baselines.
  static const String baselines = 'BASELINES';
  static const String baselineWindow = '30-day';
  static const String hrv = 'HRV';
  static const String rhr = 'RHR';
  static const String breath = 'Breath';
  static const String temp = 'Temp';
  static const String plusMinus = '\u00b1';

  // Records.
  static const String records = 'RECORDS';
  static const String recordWindow = '30 days';
  static const String bestSleep = 'BEST SLEEP';
  static const String maxLoad = 'MAX LOAD';
  static const String peak = 'Peak';
  static const String active = 'Active';
  static const String steps = 'Steps';
  static const String thousand = 'k';
  static const String noRecords = 'No records yet';
  static const String keepWearing = 'Keep wearing the strap';
  static const String loadingRecords = 'Loading records';
  static const String recordsUnavailable = 'Records unavailable';
  static const String cloudDidNotAnswer = 'Cloud did not answer';
  static const String retry = 'Retry';

  // Saved copy and failed profile read.
  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';
  static const String profileCaption = 'PROFILE';
  static const String noProfile = 'No profile';
  static const String profileDidNotLoad = "Profile didn't load.";
  static const String tryAgain = 'Try again';

  // Entries.
  static const String goals = 'Goals';
  static const String habitAge = 'Habit Age';

  // Strap card.
  static const String syncedJustNow = 'Synced just now';
  static const String battery = 'battery';
  static const String batteryLastRead = 'last read';
  static const String strap = 'Strap';
  static const String strapPrefix = ' ..';

  // Banners.
  static const String alertsNeedSetup = 'Alerts need setup';
  static const String grantNotifications = 'Grant notification access';
  static const String open = 'Open';

  // Menu.
  static const String bandAlerts = 'Band alerts';
  static const String authKey = 'Auth key';
  static const String server = 'Server';
  static const String signedIn = 'Signed in';
  static const String signedOut = 'Signed out';
  static const String ai = 'AI';
  static const String aiNotSetUp = 'Not enabled';
  static const String aiOff = 'Turned off';
  static const String aiAttention = 'Needs attention';
  static const String diagnostics = 'Diagnostics';
  static const String logs = 'Logs';
  static const String about = 'About';
  static String updateAvailable(String version) => '$version available';
  static const String forwarding = 'Forwarding';
  static const String connecting = 'Connecting';
  static const String setupRequired = 'Setup required';
  static const String off = 'Off';
  static const String disconnected = 'Disconnected';
  static const String paused = 'Paused';
  static const String required = 'Required';
  static const String saved = 'Saved';
  static const String rejected = 'Rejected';

  static final DateFormat _dayMonth = DateFormat('d MMM');

  static String batteryPercent(int? value) =>
      value == null ? empty : '$value$percent';

  /// The name the hero leads with: the first word of the profile name.
  static String shortName(String name) =>
      name.trim().split(RegExp(r'\s+')).first;

  /// The detail line under the name, e.g. `34 · 178 cm · 72 kg`.
  static String identity({int? age, double? heightCm, double? weightKg}) {
    final imperial = displayImperial();
    return [
      if (age != null) '$age',
      if (heightCm != null)
        imperial
            ? formatHeight(heightCm, imperial: true)
            : '${number(heightCm)}$centimetres',
      if (weightKg != null)
        imperial
            ? formatWeight(weightKg, imperial: true)
            : '${number(weightKg)}$kilograms',
    ].join(separator);
  }

  /// A number without a trailing `.0`, so 178.0 reads as `178`.
  static String number(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  /// A baseline band, e.g. `38–48`.
  static String band(double? low, double? high) => low == null || high == null
      ? empty
      : '${number(low)}\u2013${number(high)}';

  /// A band that sits either side of zero reads as `±0.3`.
  static String symmetricBand(double? low, double? high) {
    if (low == null || high == null) return empty;
    if (low < 0 && high > 0 && (low + high).abs() < 0.000001) {
      return '$plusMinus${number(high)}';
    }
    return band(low, high);
  }

  static String sleepLength(int? mins) => formatSleepMins(mins);

  static String sleepScorePercent(int? score) =>
      score == null ? empty : '$score$percent';

  static String load(double? value) => formatLoad(value);

  /// The peak recovery day, e.g. `Peak · 12 Oct`.
  static String peakDay(String dayKey) => '$peak$separator${dayMonth(dayKey)}';

  static String dayMonth(String dayKey) {
    try {
      return _dayMonth.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  /// `Active 24/30`.
  static String activeDays(int activeCount, int window) =>
      '$active $activeCount/$window';

  /// The 30-day step total, shortened the way OpenPencil draws it: `271k`.
  static String stepsTotal(int total) {
    if (total < 1000) return '$steps $total';
    return '$steps ${(total / 1000).round()}$thousand';
  }

  /// `Synced 12m ago`, `Synced 3h ago`, `Synced 2d ago`, `Synced just now`.
  static String syncedLabel(DateTime at, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(at);
    if (diff.inMinutes < 1) return syncedJustNow;
    if (diff.inHours < 1) return 'Synced ${diff.inMinutes}m ago';
    if (diff.inDays < 1) return 'Synced ${diff.inHours}h ago';
    return 'Synced ${diff.inDays}d ago';
  }

  /// A model id without the provider before it, e.g. `deepseek-v4.1-flash`.
  static String aiModel(String model) => model.split('/').last;

  static String strapName(String name, String? suffix) =>
      suffix == null || suffix.isEmpty ? name : '$name$strapPrefix$suffix';
}
