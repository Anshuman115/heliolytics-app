import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/notifications/notification_response.dart';

/// The frame the lock-screen glance draws.
enum WorkoutGlanceMode { recording, paused, stillQuestion }

/// What a tap on the glance's actions asks the recorder to do.
enum WorkoutGlanceAction { pause, resume, endAtStill, keepGoing }

extension WorkoutGlanceActionWire on WorkoutGlanceAction {
  String get id => switch (this) {
    WorkoutGlanceAction.pause => 'pause',
    WorkoutGlanceAction.resume => 'resume',
    WorkoutGlanceAction.endAtStill => 'end_at_still',
    WorkoutGlanceAction.keepGoing => 'keep_going',
  };

  static WorkoutGlanceAction? fromId(String? raw) => switch (raw) {
    'pause' => WorkoutGlanceAction.pause,
    'resume' => WorkoutGlanceAction.resume,
    'end_at_still' => WorkoutGlanceAction.endAtStill,
    'keep_going' => WorkoutGlanceAction.keepGoing,
    _ => null,
  };
}

/// The strings and mode of one ongoing notification update.
class WorkoutGlanceSnapshot {
  const WorkoutGlanceSnapshot({
    required this.mode,
    required this.sportName,
    required this.signals,
    this.clock,
    this.runningSince,
  });

  final WorkoutGlanceMode mode;
  final String sportName;
  final String signals;

  /// The frozen time of a paused workout; null while it runs.
  final String? clock;

  /// Where a running workout's clock counts from, pauses left out. Android
  /// draws that clock itself, so a new second needs no new notification.
  final DateTime? runningSince;

  /// Whether both draw the same words and actions.
  bool sameAs(WorkoutGlanceSnapshot? other) =>
      mode == other?.mode &&
      sportName == other?.sportName &&
      clock == other?.clock &&
      signals == other?.signals;
}

/// The lock-screen glance: one ongoing notification with the live workout
/// and its actions.
///
/// This runs beside geolocator's Android foreground notification, which keeps
/// the location stream alive with the screen off but cannot carry a Pause
/// action. The two notifications are separate on purpose: geolocator
/// owns the location foreground service, and this one owns the actions.
abstract interface class WorkoutLiveGlanceService {
  Future<void> initialize();

  Future<void> show(WorkoutGlanceSnapshot snapshot);

  Future<void> cancel();

  /// An action tapped while no handler could take it, consumed once.
  Future<WorkoutGlanceAction?> consumePending();

  void setActionHandler(Future<void> Function(WorkoutGlanceAction)? handler);
}

class LocalWorkoutGlance implements WorkoutLiveGlanceService {
  LocalWorkoutGlance({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int notificationId = 3402;
  static const String channelId = 'workout_live_glance';
  static const String channelName = 'Live workout';
  static const String channelDescription = 'The workout in progress';
  static const String categoryId = 'workout_live';
  static const String pendingKey = 'workout_glance_pending_action';

  /// The name the app isolate listens under for taps the background isolate
  /// receives.
  static const String portName = 'workout_glance_actions';

  static Future<void> Function(WorkoutGlanceAction)? _handler;
  static ReceivePort? _port;

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _askedNotifications = false;

  @override
  void setActionHandler(Future<void> Function(WorkoutGlanceAction)? handler) {
    _handler = handler;
    // A mapping outlives its isolate, so an earlier one is always replaced.
    IsolateNameServer.removePortNameMapping(portName);
    _port?.close();
    _port = null;
    if (handler == null) return;
    final port = _port = ReceivePort()..listen(_onBackgroundTap);
    IsolateNameServer.registerPortWithName(port.sendPort, portName);
  }

  /// A tap relayed by [workoutGlanceBackgroundResponse]: the action id and
  /// the port that waits to hear it was taken.
  static void _onBackgroundTap(Object? message) {
    final [id as String, reply as SendPort] = message! as List<Object?>;
    reply.send(true);
    final action = WorkoutGlanceActionWire.fromId(id);
    if (action != null) _handler?.call(action);
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _plugin.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('ic_stat_heliolytics'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                categoryId,
                actions: [
                  DarwinNotificationAction.plain('pause', 'Pause'),
                  DarwinNotificationAction.plain('resume', 'Resume'),
                  DarwinNotificationAction.plain('end_at_still', 'End'),
                  DarwinNotificationAction.plain('keep_going', 'Keep going'),
                ],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: onNotificationResponse,
        onDidReceiveBackgroundNotificationResponse: workoutGlanceBackgroundResponse,
      );
      _initialized = true;
    } catch (error) {
      AppLogger.instance.log(
        'Live glance init failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  @override
  Future<void> show(WorkoutGlanceSnapshot snapshot) async {
    await initialize();
    try {
      if (!_askedNotifications) {
        _askedNotifications = true;
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (android != null && await android.areNotificationsEnabled() != true) {
          await android.requestNotificationsPermission();
        }
      }
      // A tap must not remove the ongoing notification.
      final actions = switch (snapshot.mode) {
        WorkoutGlanceMode.recording => const [
          AndroidNotificationAction(
            'pause',
            'Pause',
            cancelNotification: false,
          ),
        ],
        WorkoutGlanceMode.paused => const [
          AndroidNotificationAction(
            'resume',
            'Resume',
            cancelNotification: false,
          ),
        ],
        WorkoutGlanceMode.stillQuestion => const [
          AndroidNotificationAction(
            'end_at_still',
            'End',
            cancelNotification: false,
          ),
          AndroidNotificationAction(
            'keep_going',
            'Keep going',
            cancelNotification: false,
          ),
        ],
      };
      final clock = snapshot.clock;
      final since = snapshot.runningSince;
      final body = [
        clock == null
            ? snapshot.sportName
            : '${snapshot.sportName} · $clock',
        if (snapshot.signals.isNotEmpty) snapshot.signals,
      ].join('\n');
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          icon: 'ic_stat_heliolytics',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          silent: true,
          showWhen: since != null,
          when: since?.millisecondsSinceEpoch,
          usesChronometer: since != null,
          visibility: NotificationVisibility.public,
          category: AndroidNotificationCategory.workout,
          actions: actions,
        ),
        iOS: const DarwinNotificationDetails(
          categoryIdentifier: categoryId,
          presentAlert: true,
          presentBadge: false,
          presentSound: false,
        ),
      );
      await _plugin.show(
        id: notificationId,
        title: 'Thirty Dots · live',
        body: body,
        notificationDetails: details,
      );
    } catch (error) {
      AppLogger.instance.log(
        'Live glance update failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _plugin.cancel(id: notificationId);
    } catch (error) {
      AppLogger.instance.log(
        'Live glance cancel failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  @override
  Future<WorkoutGlanceAction?> consumePending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // The background isolate writes the value past this isolate's cache.
      await prefs.reload();
      final raw = prefs.getString(pendingKey);
      if (raw == null) return null;
      await prefs.remove(pendingKey);
      return WorkoutGlanceActionWire.fromId(raw);
    } catch (_) {
      return null;
    }
  }

  /// Takes the workout's own taps out of every tap the app receives.
  static void onResponse(NotificationResponse response) {
    final action = WorkoutGlanceActionWire.fromId(
      response.actionId ?? response.payload,
    );
    if (action == null) return;
    final handler = _handler;
    if (handler != null) {
      handler(action);
      return;
    }
    _savePending(action);
  }

  static Future<void> _savePending(WorkoutGlanceAction action) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(pendingKey, action.id);
    } catch (error) {
      AppLogger.instance.log(
        'Live glance action save failed',
        tag: 'workouts',
        error: error,
      );
    }
  }
}

/// Where Android delivers every action tap: `flutter_local_notifications` runs
/// it in its own isolate, even while the app is running.
///
/// The app isolate holds the workout, so the tap is handed to it. It is saved
/// for the next start only when the app does not answer within [replyWait]:
/// nothing listens, or the listening isolate has gone.
@pragma('vm:entry-point')
Future<void> workoutGlanceBackgroundResponse(
  NotificationResponse response, {
  Duration replyWait = const Duration(seconds: 5),
}) async {
  final action = WorkoutGlanceActionWire.fromId(
    response.actionId ?? response.payload,
  );
  if (action == null) return;
  final app = IsolateNameServer.lookupPortByName(LocalWorkoutGlance.portName);
  if (app != null) {
    final reply = ReceivePort();
    app.send([action.id, reply.sendPort]);
    final taken = await reply.first
        .then((_) => true)
        .timeout(replyWait, onTimeout: () => false);
    reply.close();
    if (taken) return;
  }
  await LocalWorkoutGlance._savePending(action);
}

/// True on platforms where the ongoing glance is drawn.
bool get glanceSupported => defaultTargetPlatform == TargetPlatform.android;
