// ignore_for_file: deprecated_member_use

import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/modules/band_alerts/controllers/band_alerts_controller.dart';

/// The words the Band alerts and Allowed apps pages put around their rows.
abstract final class BandAlertsCopy {
  static const String chooseBuzz = 'Choose buzz pattern';
  static const String title = 'Band alerts';
  static const String appsTitle = 'Allowed apps';
  static const String alertOptions = 'Alert options';
  static const String masterSwitch = 'Master switch';
  static const String flipToStart = 'Flip to start forwarding';
  static const String waitingForSettings = 'Waiting for settings';
  static const String stillSwitchedOn = 'Still switched on';
  static String switchSubtitle(BandAlertsPageState state) => switch (state) {
    BandAlertsPageState.bootstrapping => waitingForSettings,
    BandAlertsPageState.offReady => flipToStart,
    BandAlertsPageState.disconnected ||
    BandAlertsPageState.paused => stillSwitchedOn,
    _ => masterSwitch,
  };
  static const String finishSetupFirst = 'Finish setup first';
  static const String setup = 'SETUP';
  static const String forwarding = 'FORWARDING';
  static const String linkingStrap = 'LINKING STRAP';
  static const String readingSettings = 'READING SETTINGS';
  static const String suggested = 'SUGGESTED';
  static const String forwardCalls = 'Forward calls';
  static const String callPattern = 'Call pattern';
  static const String allowedApps = 'Allowed apps';
  static const String on = 'On';
  static const String off = 'Off';
  static const String paused = 'Paused';
  static const String fix = 'Fix';
  static const String ellipsis = '\u00b7\u00b7\u00b7';
  static const String everythingGranted = 'Everything granted';
  static const String remindersHint =
      'Turn each reminder on or off in Android notification settings.';
  static const String notificationAccess = 'Notification access';
  static const String phonePermission = 'Phone permission';
  static const String notificationPermission = 'Notification permission';
  static const String callsOnlySelected = 'Calls only selected';
  static const String openingSession = 'Opening session.';
  static const String oneMoment = 'One moment.';
  static const String queuedUntilReady = 'Queued until ready';
  static const String noBuzzesYet = 'No buzzes yet';
  static const String callsAndAppsOff = 'Calls and apps are both off';
  static const String noAppCanBuzz = 'No app can buzz';
  static const String callsOnly = 'Calls only';
  static const String none = 'None';
  static const String strapOutOfReach = 'Strap out of reach';
  static const String reconnect = 'Reconnect';
  static const String pickingApps = 'Pick an app';
  static const String grantPermission = 'Grant permission';
  static const String grantPermissions = 'Grant permissions';
  static const String onlyChosenAppsBuzz = 'Only chosen apps can buzz';
  static const String everySuggestedAppBuzzes = 'Every suggested app can buzz';

  /// `At least one app`, OpenPencil's words for the rule that one app or calls only
  /// gives forwarding a target.
  static const String atLeastOneApp = 'At least one app';

  /// The one label the four setup gates take, in OpenPencil's words. The gates
  /// follow the service checklist; the last gate reads `Calls only
  /// selected` while calls only is on.
  static String gateLabel(String label, {required bool callsOnly}) {
    if (label == 'Notification access') return notificationAccess;
    if (label == 'Phone permission') return phonePermission;
    if (label == 'Notification permission') return notificationPermission;
    if (label == 'Calls only selected') return callsOnlySelected;
    return callsOnly ? callsOnlySelected : atLeastOneApp;
  }

  /// OpenPencil's four setup gates: every drawn state counts to four, except the
  /// forward-off state, which draws two rows (see the view).
  static const int gateTotal = 4;

  /// `2 selected`, or `1 selected`.
  static String selectedCount(int count) =>
      count == 1 ? '1 selected' : '$count selected';

  /// `2 / 4`, the granted drawn gates over OpenPencil's four gates. The drawn
  /// rows follow the view's padding of the service checklist to OpenPencil's
  /// four, so the count is read from the readiness the page draws: the
  /// three permission gates plus the forwarding target. The forward-off
  /// state draws two rows and counts to two.
  static String gateCount(BandAlertsController controller) {
    if (controller.pageState == BandAlertsPageState.forwardOffNoApps) {
      return '${controller.grantedGates} / 2';
    }
    final readiness = controller.alerts.readiness;
    final granted =
        (readiness.notificationListenerGranted ? 1 : 0) +
        (readiness.phoneStateGranted ? 1 : 0) +
        (readiness.postNotificationsGranted ? 1 : 0) +
        (controller.config.callsOnly || controller.selectedApps > 0 ? 1 : 0);
    return '$granted / $gateTotal';
  }

  /// `Opening session.` and the other lines under the linking progress.
  static const String linkingDots = '\u00b7\u00b7\u00b7';

  /// The accessibility label of the master switch row.
  static const String masterSwitchSemantics = 'Band alerts switch';

  /// The big word of the off hero.
  static const String heroOff = 'Off';

  /// The hero word while the service reads its saved state.
  static const String heroLoading = 'loading';

  /// The hero word of the calls only state.
  static const String heroCalls = 'Calls';

  /// The hero word of the on and forwarding state.
  static const String heroLive = 'Live';

  /// The hero word of the connecting state.
  static const String heroLink = 'Link';

  /// The hero word of the disconnected state.
  static const String heroLost = 'Lost';

  /// The chip beside the off hero in the setup state.
  static const String chipSetup = 'setup';

  /// The chip beside the off hero when every gate passes.
  static const String chipReady = 'ready';

  /// The chip beside the off hero when one gate still blocks it.
  static const String chipBlocked = 'blocked';

  /// The chip beside the live hero.
  static const String chipListening = 'listening';

  /// The chip beside the connecting hero.
  static const String chipConnecting = 'connecting';

  /// The chip beside the lost hero.
  static const String chipOffline = 'offline';

  /// The chip beside the paused hero.
  static const String chipWaiting = 'waiting';
  static const String pausedSubtitle = 'Resumes when the strap is free';

  /// The chip beside the calls only hero.
  static const String chipCallsOnly = 'calls only';

  /// The chip beside the off hero when nothing can forward.
  static const String chipNoTargets = 'no targets';

  /// The chip beside the loading hero.
  static const String chipLoading = 'loading';

  /// `Two steps before alerts can start`, from the missing gate count.
  static String setupStepSubtitle(int missing) {
    final word = switch (missing) {
      1 => 'One step',
      2 => 'Two steps',
      3 => 'Three steps',
      4 => 'Four steps',
      _ => '$missing steps',
    };
    return '$word before alerts can start';
  }

  /// `Ready to listen, switch still off`.
  static const String readySubtitle = 'Ready to listen, switch still off';
  static const String readingSubtitle = 'Reading switch and permissions';
  static const String connectingSubtitle = 'Handshake with Helio strap';
  static const String disconnectedSubtitle = 'Toggle off and on to recover';
  static const String blockedSubtitle = 'One gate still closed';
  static const String callsOnlySubtitle = 'Ringing forwards, apps muted';
  static const String noTargetsSubtitle = 'Nothing to forward';

  /// `Ready, listening, 2 apps`, or with the calls only target named.
  static String listeningSubtitle(int selectedApps, {bool calls = false}) {
    final apps = selectedApps == 1 ? '1 app' : '$selectedApps apps';
    return calls
        ? 'Ready, listening, $apps and calls'
        : 'Ready, listening, $apps';
  }

  /// The handwritten note for each Band alerts state.
  static String handNote(BandAlertsPageState state, int? missingGates) =>
      switch (state) {
        BandAlertsPageState.bootstrapping => '',
        BandAlertsPageState.offSetupRequired => switch (missingGates) {
          1 => 'one tap left',
          2 => 'two taps left',
          3 => 'three taps left',
          _ => 'four taps left',
        },
        BandAlertsPageState.offReady => 'flip it',
        BandAlertsPageState.onConnected => 'on air',
        BandAlertsPageState.onConnecting => 'hold still',
        BandAlertsPageState.disconnected => 'reset the switch',
        BandAlertsPageState.paused => '',
        BandAlertsPageState.enableBlocked => 'permission first',
        BandAlertsPageState.callsOnly => 'just calls',
        BandAlertsPageState.forwardOffNoApps => 'pick a target',
      };

  /// The handwritten note for each Allowed apps state.
  static String appsHandNote(AllowedAppsState state) => switch (state) {
    AllowedAppsState.none => 'nothing chosen yet',
    AllowedAppsState.some => 'tap waves to tune',
    AllowedAppsState.all => 'all buzz',
  };

  /// `300/600` for the stored app pattern, or `300/200/600/2000` for calls.
  static String patternText(VibrationPattern pattern) =>
      pattern.onOffMs.join('/');

  /// `WhatsApp, Telegram, Slack`, the selected suggested apps in OpenPencil order.
  static String selectedNames(BandAlertsController controller) => controller
      .suggestedPackages
      .where(controller.isSelected)
      .map((packageId) => bandAlertsSuggestedApps[packageId] ?? packageId)
      .join(', ');
}
