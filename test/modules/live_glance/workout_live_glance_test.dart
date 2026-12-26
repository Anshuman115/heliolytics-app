import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

import '../../support/display_prefs.dart';
import '../../support/haptics_support.dart';
import 'live_glance_test_support.dart';

class FakeNotificationsPlugin extends Fake implements FlutterLocalNotificationsPlugin {
  InitializationSettings? settings;
  DidReceiveNotificationResponseCallback? onResponse;
  DidReceiveBackgroundNotificationResponseCallback? onBackground;
  int? shownId;
  String? shownTitle;
  String? shownBody;
  NotificationDetails? shownDetails;
  int? cancelledId;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback? onDidReceiveBackgroundNotificationResponse,
  }) async {
    this.settings = settings;
    onResponse = onDidReceiveNotificationResponse;
    onBackground = onDidReceiveBackgroundNotificationResponse;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shownId = id;
    shownTitle = title;
    shownBody = body;
    shownDetails = notificationDetails;
  }

  @override
  Future<void> cancel({required int id, String? tag}) async {
    cancelledId = id;
  }

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => null;
}

class FakeGlanceService implements WorkoutLiveGlanceService {
  final List<WorkoutGlanceSnapshot> shown = [];
  int initialized = 0;
  int cancelled = 0;
  WorkoutGlanceAction? pending;
  Future<void> Function(WorkoutGlanceAction)? handler;

  @override
  void setActionHandler(Future<void> Function(WorkoutGlanceAction)? value) =>
      handler = value;

  @override
  Future<void> initialize() async => initialized++;

  @override
  Future<void> show(WorkoutGlanceSnapshot snapshot) async => shown.add(snapshot);

  @override
  Future<void> cancel() async => cancelled++;

  @override
  Future<WorkoutGlanceAction?> consumePending() async {
    final action = pending;
    pending = null;
    return action;
  }
}

const WorkoutGlanceSnapshot _recordingSnapshot = WorkoutGlanceSnapshot(
  mode: WorkoutGlanceMode.recording,
  sportName: 'Run',
  signals: '5:42 /km · 152 bpm',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('LocalWorkoutGlance', () {
    test('shows one ongoing notification with the Pause action', () async {
      final plugin = FakeNotificationsPlugin();
      final glance = LocalWorkoutGlance(plugin: plugin);

      final since = DateTime.utc(2026, 12, 11, 8, 35, 24);
      await glance.show(
        WorkoutGlanceSnapshot(
          mode: _recordingSnapshot.mode,
          sportName: _recordingSnapshot.sportName,
          signals: _recordingSnapshot.signals,
          runningSince: since,
        ),
      );

      expect(plugin.shownId, LocalWorkoutGlance.notificationId);
      expect(plugin.shownTitle, 'Heliolytics · live');
      expect(plugin.shownBody, 'Run\n5:42 /km · 152 bpm');
      final android = plugin.shownDetails!.android!;
      expect(android.usesChronometer, isTrue);
      expect(android.when, since.millisecondsSinceEpoch);
      expect(android.channelId, LocalWorkoutGlance.channelId);
      expect(android.ongoing, isTrue);
      expect(android.autoCancel, isFalse);
      expect(android.silent, isTrue);
      expect(android.importance, Importance.low);
      expect(android.actions!.map((action) => action.title), ['Pause']);
    });

    test('a stored lap action from an older version is ignored', () async {
      SharedPreferences.setMockInitialValues({
        LocalWorkoutGlance.pendingKey: 'lap',
      });
      final plugin = FakeNotificationsPlugin();
      final glance = LocalWorkoutGlance(plugin: plugin);

      expect(await glance.consumePending(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocalWorkoutGlance.pendingKey), isNull);
    });

    test('a foreground action tap reaches the registered handler', () async {
      final plugin = FakeNotificationsPlugin();
      final glance = LocalWorkoutGlance(plugin: plugin);
      await glance.initialize();
      WorkoutGlanceAction? received;
      glance.setActionHandler((action) async => received = action);

      plugin.onResponse!(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          actionId: 'pause',
          payload: 'pause',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(received, WorkoutGlanceAction.pause);
    });

    test('paused shows only Resume', () async {
      final plugin = FakeNotificationsPlugin();
      final glance = LocalWorkoutGlance(plugin: plugin);

      await glance.show(
        const WorkoutGlanceSnapshot(
          mode: WorkoutGlanceMode.paused,
          sportName: 'Run',
          clock: '24:36',
          signals: '152 bpm',
        ),
      );

      expect(plugin.shownBody, 'Run · 24:36\n152 bpm');
      expect(plugin.shownDetails!.android!.usesChronometer, isFalse);
      expect(
        plugin.shownDetails!.android!.actions!.map((action) => action.title),
        ['Resume'],
      );
    });

    test('cancel removes the same notification id', () async {
      final plugin = FakeNotificationsPlugin();
      final glance = LocalWorkoutGlance(plugin: plugin);

      await glance.cancel();

      expect(plugin.cancelledId, LocalWorkoutGlance.notificationId);
    });
  });

  group('button taps from the background isolate', () {
    const tap = NotificationResponse(
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
      actionId: 'pause',
    );

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('a tap reaches the running app exactly once', () async {
      final glance = LocalWorkoutGlance(plugin: FakeNotificationsPlugin());
      final received = <WorkoutGlanceAction>[];
      glance.setActionHandler((action) async => received.add(action));
      addTearDown(() => glance.setActionHandler(null));

      await workoutGlanceBackgroundResponse(tap);
      await pumpEventQueue();

      expect(received, [WorkoutGlanceAction.pause]);
      expect(await glance.consumePending(), isNull);
    });

    test('a tap with no app listening is kept for one start', () async {
      final glance = LocalWorkoutGlance(plugin: FakeNotificationsPlugin());
      glance.setActionHandler(null);

      await workoutGlanceBackgroundResponse(tap);

      expect(await glance.consumePending(), WorkoutGlanceAction.pause);
      expect(await glance.consumePending(), isNull);
    });

    test('a tap the gone app never takes is kept', () async {
      final gone = ReceivePort();
      IsolateNameServer.removePortNameMapping(LocalWorkoutGlance.portName);
      IsolateNameServer.registerPortWithName(
        gone.sendPort,
        LocalWorkoutGlance.portName,
      );
      gone.close();
      addTearDown(
        () => IsolateNameServer.removePortNameMapping(
          LocalWorkoutGlance.portName,
        ),
      );

      await workoutGlanceBackgroundResponse(
        tap,
        replyWait: const Duration(milliseconds: 20),
      );

      final glance = LocalWorkoutGlance(plugin: FakeNotificationsPlugin());
      expect(await glance.consumePending(), WorkoutGlanceAction.pause);
    });

    test('the notification reads pace per mile under miles', () async {
      addTearDown(Get.reset);
      await chooseDisplayPrefs(units: 'imperial');
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(),
        glance: glance,
      );
      fixture.init();
      addTearDown(fixture.dispose);
      await pumpEventQueue();

      expect(glance.shown.last.signals, '9:10 /mi · 152 bpm');
    });
  });

  group('controller glance sync', () {
    test('draws the design 02 lock screen text and actions', () async {
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(),
        glance: glance,
      );
      fixture.init();
      await pumpEventQueue();

      expect(glance.initialized, 1);
      expect(glance.shown, isNotEmpty);
      final snapshot = glance.shown.last;
      expect(snapshot.mode, WorkoutGlanceMode.recording);
      expect(snapshot.sportName, 'Run');
      expect(snapshot.clock, isNull);
      expect(snapshot.runningSince, DateTime.utc(2026, 12, 11, 8, 35, 24));
      expect(snapshot.signals, '5:42 /km · 152 bpm');
      expect(glance.handler, isNotNull);
      fixture.dispose();
    });

    test('a second that changes nothing posts no notification', () async {
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(),
        glance: glance,
      );
      fixture.init();
      addTearDown(fixture.dispose);
      await pumpEventQueue();
      final before = glance.shown.length;

      Future<void> seconds(int count, int Function(int) bpm) async {
        for (var second = 0; second < count; second++) {
          fixture.clock.advance(const Duration(seconds: 1));
          fixture.live.value = LiveHrState(
            phase: LiveHrPhase.fresh,
            bpm: bpm(second),
            sampledAt: fixture.clock.now,
          );
          fixture.recording.refresh();
          await pumpEventQueue();
        }
      }

      await seconds(30, (_) => 152);
      expect(glance.shown, hasLength(before));

      await seconds(30, (second) => 120 + second);
      expect(glance.shown.length - before, inInclusiveRange(5, 7));
    });

    test('in-app actions are felt and notification ones are not', () async {
      final felt = recordHaptics();
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(),
        glance: glance,
      );
      void moves(
        Future<WorkoutRecording?> Function() call,
        WorkoutSessionState state,
      ) => when(call).thenAnswer((_) async {
        return fixture.recording.value = glanceRecording(state: state);
      });
      moves(fixture.recorder.pause, WorkoutSessionState.paused);
      moves(fixture.recorder.resume, WorkoutSessionState.recording);
      moves(fixture.recorder.stopAtStill, WorkoutSessionState.finished);
      fixture.init();
      addTearDown(fixture.dispose);
      await pumpEventQueue();

      await glance.handler!(WorkoutGlanceAction.pause);
      await glance.handler!(WorkoutGlanceAction.resume);
      await glance.handler!(WorkoutGlanceAction.endAtStill);
      expect(
        fixture.recording.value!.session.state,
        WorkoutSessionState.finished,
      );
      expect(felt, isEmpty);

      fixture.recording.value = glanceRecording();
      await fixture.controller.pause();
      await fixture.controller.resume();
      await fixture.controller.endAtStill();
      expect(felt, [actionTick, lightTick, successTick]);

      await fixture.controller.endAtStill();
      expect(felt, hasLength(3), reason: 'it had already ended');
    });

    test('notification actions pause and resume', () async {
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(),
        glance: glance,
      );
      fixture.init();
      await pumpEventQueue();

      await glance.handler!(WorkoutGlanceAction.pause);
      verify(() => fixture.recorder.pause()).called(1);
      await glance.handler!(WorkoutGlanceAction.resume);
      verify(() => fixture.recorder.resume()).called(1);
      fixture.dispose();
    });

    test('pending action on launch is applied once', () async {
      final glance = FakeGlanceService()
        ..pending = WorkoutGlanceAction.pause;
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(),
        glance: glance,
      );
      fixture.init();
      await pumpEventQueue();

      verify(() => fixture.recorder.pause()).called(1);
      expect(glance.pending, isNull);
      fixture.dispose();
    });

    test('finished workout cancels the notification', () async {
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(
          state: WorkoutSessionState.finished,
          pauses: const [],
        ),
        glance: glance,
      );
      fixture.init();
      await pumpEventQueue();

      expect(glance.shown, isEmpty);
      expect(glance.cancelled, greaterThan(0));
      fixture.dispose();
    });

    test('a paused workout shows the paused glance mode', () async {
      final glance = FakeGlanceService();
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(
          state: WorkoutSessionState.paused,
          pauses: [
            WorkoutPause(startedAt: DateTime.utc(2026, 12, 11, 8, 55)),
          ],
        ),
        glance: glance,
      );
      fixture.init();
      await pumpEventQueue();

      expect(glance.shown.last.mode, WorkoutGlanceMode.paused);
      fixture.dispose();
    });
  });
}
