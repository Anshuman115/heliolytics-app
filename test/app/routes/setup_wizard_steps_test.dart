import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('each setup screen shows its own increasing step of the real total', () {
    // Screens in the order a fresh install walks them.
    const screens = [
      Routes.setupAboutYou,
      Routes.auth,
      Routes.setupBluetooth,
      Routes.setupPermission,
      Routes.setupScan,
      Routes.setupConnect,
      Routes.setupFirstSync,
    ];
    final labels = [for (final r in screens) setupStepLabel(r)];

    // Scan and Connect are one "find your strap" step.
    final numbers = [for (final r in screens) SetupWizard.stepNumber(r)];
    expect(numbers, [1, 2, 3, 4, 5, 5, 6]);
    expect(labels[4], labels[5]);
    expect(labels.toSet(), hasLength(6));
    expect(labels, [for (final n in numbers) 'STEP $n OF 6']);
    expect(SetupWizard.stepCount, 6);
    // Walking Next from the first strap step visits the rest in this order.
    var route = SetupWizard.first;
    for (final expected in screens.skip(2)) {
      expect(route, expected);
      route = SetupWizard.after(route);
    }
    expect(route, Routes.home);
  });
}
