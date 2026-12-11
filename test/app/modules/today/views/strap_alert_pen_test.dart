// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_moments.dart';

import '../../../core/support/screen_harness.dart';
import '../today_test_support.dart';

class MockNudges extends Mock implements NudgesService {}

Nudge _alert(
  String id,
  String type, {
  int? value,
  String? unit,
  bool? atRest,
  int hour = 11,
  int minute = 42,
}) => Nudge(
  id: id,
  type: type,
  at: istAt(hour, minute),
  value: value,
  unit: unit,
  atRest: atRest,
  link: NudgeLink(dayKey: todayKey, metric: 'heartRate'),
);

final Nudge _heartRate = _alert(
  'ndg_hr',
  'highHeartRate',
  value: 128,
  unit: 'bpm',
  atRest: true,
);
final Nudge _stress = _alert('ndg_stress', 'highStress', value: 82);
final Nudge _oxygen = _alert(
  'ndg_oxygen',
  'spo2Dip',
  value: 86,
  unit: '%',
  hour: 3,
  minute: 40,
);
final Nudge _rhythm = _alert(
  'ndg_rhythm',
  'irregularRhythm',
  hour: 2,
  minute: 15,
);

/// The midday Today page with the strap alert row over [alerts].
Widget _page(List<Nudge> alerts, {DateTime? now}) {
  final clock = now ?? istAt(11, 42);
  final fixture =
      penMomentsFixture(now: clock, steps: 6120, readiness: 78, energyNow: 40)
        ..notes = DayNotes(
          dayKey: todayKey,
          notes: const {'today.moments.midday': 'plenty left'},
        );
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  final nudges = MockNudges();
  when(
    () => nudges.fetchHealthDay(any()),
  ).thenAnswer((_) async => Nudges(items: alerts, unread: alerts.length));
  final controller = StrapAlertController(
    nudges: nudges,
    notes: fixture.notesService,
    now: () => clock,
  );
  Get.put<StrapAlertController>(controller);
  addTearDown(() => Get.delete<StrapAlertController>(force: true));
  return const TodayMomentsView(forceMoment: TodayMoment.midday);
}

/// The same page with the all alerts sheet open, once the day's alerts have
/// loaded.
Widget _sheet(List<Nudge> alerts) => _OpenSheet(child: _page(alerts));

class _OpenSheet extends StatefulWidget {
  const _OpenSheet({required this.child});

  final Widget child;

  @override
  State<_OpenSheet> createState() => _OpenSheetState();
}

class _OpenSheetState extends State<_OpenSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.find<StrapAlertController>().openSheet();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
    registerFallbackValue(const Nudges());
  });
  screenCaptureTests('today/strap-alert', {
    '00-high-heart-rate': () => _page([_heartRate, _stress]),
    '01-low-blood-oxygen': () => _page([_oxygen]),
    '02-high-stress': () => _page([_stress]),
    '03-irregular-rhythm': () => _page([_rhythm]),
    '04-none-today': () => _page(const []),
    '05-all-alerts-sheet': () => _sheet([_heartRate, _stress]),
  });
}
