// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/bindings/ready_binding.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/fake_live_hr_strap.dart';
import '../../../../support/getx_test_helpers.dart';
import '../support/ready_fixture.dart';

/// A page behind Ready that watches the strap the way a Today chip does, and
/// records the scheduler phase of every strap write it hears.
class _StrapWatcher extends StatelessWidget {
  const _StrapWatcher({required this.band, required this.live});

  final BandSessionService band;
  final LiveHrService live;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Obx(() => Text('lease ${band.snapshot.value.activeOp.name}')),
      Obx(() => Text('hr ${live.state.value.phase.name}')),
      TextButton(
        onPressed: () => Get.toNamed<void>('/ready'),
        child: const Text('open ready'),
      ),
    ],
  );
}

class _Rig {
  _Rig(this.session, this.band, this.live);

  final FakeLiveHrSession session;
  final BandSessionService band;
  final LiveHrService live;

  /// The scheduler phase of each strap write, in order.
  final writePhases = <SchedulerPhase>[];
}

Future<_Rig> _openReady(WidgetTester tester, {int failConnects = 0}) async {
  final session = FakeLiveHrSession(failConnects: failConnects);
  final (band, live) = await liveHrRig(session);
  final rig = _Rig(session, band, live);
  void record(Object? _) =>
      rig.writePhases.add(SchedulerBinding.instance.schedulerPhase);
  band.snapshot.stream.listen(record);
  live.state.stream.listen(record);

  final harness = ReadyHarness();
  Get.put<ActivitiesService>(harness.readActivities);
  Get.put<WorkoutPlansService>(harness.readPlans);
  Get.put<WorkoutSetupStorage>(harness.storage);
  Get.put<NotesService>(harness.readNotes);
  Get.put<ConnectivityState>(harness.connectivity);
  Get.put<HrZonesService>(harness.hrZones);
  Get.put<BandSessionService>(band);
  Get.put<LiveHrService>(live);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  addTearDown(resetGetx);
  await tester.pumpWidget(
    GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage<void>(
          name: '/',
          page: () => Material(
            child: _StrapWatcher(band: band, live: live),
          ),
        ),
        GetPage<void>(
          name: '/ready',
          binding: ReadyBinding(),
          page: () => themeWithoutMaterial(
            TdMode.light,
            TdDayState.on,
            const ReadyView(),
          ),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.tap(find.text('open ready'));
  await tester.pumpAndSettle();
  return rig;
}

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  testWidgets('opening Ready with a connected strap reaches monitoring and '
      'writes no strap state during a build', (tester) async {
    final rig = await _openReady(tester);

    expect(tester.takeException(), isNull);
    expect(rig.live.state.value.isMonitoring, isTrue);
    expect(find.text('hr waiting', skipOffstage: false), findsOneWidget);
    expect(find.text('lease liveHr', skipOffstage: false), findsOneWidget);
    expect(find.text('Strap not connected'), findsNothing);
    expect(rig.writePhases, isNotEmpty);
    expect(
      rig.writePhases,
      isNot(contains(SchedulerPhase.persistentCallbacks)),
    );
    expect(rig.writePhases, isNot(contains(SchedulerPhase.postFrameCallbacks)));
  });

  testWidgets('Connect after a failed start reaches monitoring', (
    tester,
  ) async {
    final rig = await _openReady(tester, failConnects: 1);

    expect(rig.live.state.value.isMonitoring, isFalse);
    expect(rig.band.snapshot.value.activeOp, BandSessionOp.none);
    expect(find.text('Strap not connected'), findsOneWidget);

    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();

    expect(rig.live.state.value.isMonitoring, isTrue);
    expect(rig.band.snapshot.value.activeOp, BandSessionOp.liveHr);
    expect(find.text('Strap not connected'), findsNothing);
  });

  testWidgets('closing Ready frees the strap for a sync', (tester) async {
    final rig = await _openReady(tester);
    expect(rig.band.snapshot.value.activeOp, BandSessionOp.liveHr);

    Get.back<void>();
    await tester.pumpAndSettle();

    expect(rig.live.state.value.isMonitoring, isFalse);
    expect(rig.band.snapshot.value.activeOp, BandSessionOp.none);
    final lease = await rig.band.open(BandSessionOp.sync);
    lease.release();
  });
}
