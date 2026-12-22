import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

void main() {
  test('each setup screen shows its own increasing step of the real total', () {
    // Screens in the order a fresh install walks them.
    const screens = [
      Routes.setupServer,
      Routes.setupPassword,
      Routes.setupAboutYou,
      Routes.auth,
      Routes.setupBluetooth,
      Routes.setupPermission,
      Routes.setupScan,
      Routes.setupConnect,
      Routes.setupFirstSync,
    ];
    final labels = [for (final r in screens) setupStepLabel(r)];

    // Server and password are one step; so are Scan and Connect.
    final numbers = [for (final r in screens) SetupWizard.stepNumber(r)];
    expect(numbers, [1, 1, 2, 3, 4, 5, 6, 6, 7]);
    expect(labels[6], labels[7]);
    expect(labels.toSet(), hasLength(7));
    expect(labels, [for (final n in numbers) 'STEP $n OF 7']);
    expect(SetupWizard.stepCount, 7);
    // Walking Next from the first strap step visits the rest in this order.
    var route = SetupWizard.first;
    for (final expected in screens.skip(4)) {
      expect(route, expected);
      route = SetupWizard.after(route);
    }
    expect(route, Routes.home);
  });
}
