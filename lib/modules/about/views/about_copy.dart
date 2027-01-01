import 'package:heliolytics/modules/about/controllers/about_controller.dart';

/// The words and figures the About page draws for its one OpenPencil state.
abstract final class AboutCopy {
  static const String title = 'About';

  static const String tagline = 'A quieter read on recovery.';

  static const String versionRow = 'Version';
  static const String platformRow = 'Platform';
  static const String strapRow = 'Strap';

  static const String updatesEntry = 'Updates';
  static String updateAvailable(String version) => '$version available';

  static const String usageTitle = 'Share app usage';
  static const String usageNote =
      'Screens, sync results, errors and app version. '
      'Never your health data.';

  static const String creditsCaption = 'MADE WITH';
  static const String creditsYear = '2026';
  static const String creditsTitle = 'Thirty Dots concept.';
  static const String creditsSub = 'Flutter · Lucide · Space Grotesk';

  static const String note = 'made for one strap';

  /// `v1.0.2` for the accent pill; empty while no version is known.
  static String versionPill(AboutController controller) =>
      controller.version.isEmpty ? '' : 'v${controller.version}';

  /// `Build 3` beside the pill; empty when no build number is known.
  static String buildLabel(AboutController controller) =>
      controller.buildNumber.isEmpty ? '' : 'Build ${controller.buildNumber}';

  /// `1.0.2 (3)` for the Version row; the bare version when no build is
  /// known, and empty while no version is known.
  static String versionValue(AboutController controller) {
    if (controller.version.isEmpty) return '';
    if (controller.buildNumber.isEmpty) return controller.version;
    return '${controller.version} (${controller.buildNumber})';
  }
}
