import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';

/// The frame the lock-screen glance draws.
enum WorkoutGlanceMode { recording, paused, stillQuestion }

/// What a tap on the glance's actions asks the recorder to do.
enum WorkoutGlanceAction { pause, resume, lap, endAtStill, keepGoing }

extension WorkoutGlanceActionWire on WorkoutGlanceAction {
  String get id => switch (this) {
    WorkoutGlanceAction.pause => 'pause',
    WorkoutGlanceAction.resume => 'resume',
    WorkoutGlanceAction.lap => 'lap',
    WorkoutGlanceAction.endAtStill => 'end_at_still',
    WorkoutGlanceAction.keepGoing => 'keep_going',
  };

  static WorkoutGlanceAction? fromId(String? raw) => switch (raw) {
    'pause' => WorkoutGlanceAction.pause,
    'resume' => WorkoutGlanceAction.resume,
    'lap' => WorkoutGlanceAction.lap,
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
    required this.clock,
    required this.signals,
  });

  final WorkoutGlanceMode mode;
  final String sportName;
  final String clock;
  final String signals;
}

/// The lock-screen glance: one ongoing notification with the live workout
/// and its actions.
///
/// This runs beside geolocator's Android foreground notification, which keeps
/// the location stream alive with the screen off but cannot carry Pause and
/// Lap actions. The two notifications are separate on purpose: geolocator
/// owns the location foreground service, and this one owns the actions.
abstract interface class WorkoutLiveGlanceService {
  Future<void> initialize();

  Future<void> show(WorkoutGlanceSnapshot snapshot);

  Future<void> cancel();

  /// An action tapped while the app was not running, consumed once.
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

  static Future<void> Function(WorkoutGlanceAction)? _handler;

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _askedNotifications = false;

  @override
  void setActionHandler(
    Future<void> Function(WorkoutGlanceAction)? handler,
  ) => _handler = handler;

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
                  DarwinNotificationAction.plain('lap', 'Lap'),
                  DarwinNotificationAction.plain('end_at_still', 'End'),
                  DarwinNotificationAction.plain('keep_going', 'Keep going'),
                ],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: _onResponse,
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
      final actions = switch (snapshot.mode) {
        WorkoutGlanceMode.recording => const [
          AndroidNotificationAction('pause', 'Pause'),
          AndroidNotificationAction('lap', 'Lap'),
        ],
        WorkoutGlanceMode.paused => const [
          AndroidNotificationAction('resume', 'Resume'),
          AndroidNotificationAction('lap', 'Lap'),
        ],
        WorkoutGlanceMode.stillQuestion => const [
          AndroidNotificationAction('end_at_still', 'End'),
          AndroidNotificationAction('keep_going', 'Keep going'),
        ],
      };
      final body = snapshot.signals.isEmpty
          ? '${snapshot.sportName} · ${snapshot.clock}'
          : '${snapshot.sportName} · ${snapshot.clock}\n${snapshot.signals}';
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
          showWhen: false,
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
      final raw = prefs.getString(pendingKey);
      if (raw == null) return null;
      await prefs.remove(pendingKey);
      return WorkoutGlanceActionWire.fromId(raw);
    } catch (_) {
      return null;
    }
  }

  static void _onResponse(NotificationResponse response) {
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

/// The background isolate callback `flutter_local_notifications` needs for
/// action taps while the app is not in foreground.
@pragma('vm:entry-point')
void workoutGlanceBackgroundResponse(NotificationResponse response) {
  final action = WorkoutGlanceActionWire.fromId(
    response.actionId ?? response.payload,
  );
  if (action != null) LocalWorkoutGlance._savePending(action);
}

/// True on platforms where the ongoing glance is drawn.
bool get glanceSupported => defaultTargetPlatform == TargetPlatform.android;
