import 'package:get/get.dart';

import 'package:heliolytics/modules/help/controllers/help_controller.dart';

/// Registers a Help controller on the frame a test wants.
class HelpViewFixture {
  HelpViewFixture._(this.controller, this.opened);

  final HelpController controller;

  /// The links the page asked the phone to open.
  final List<Uri> opened;

  HelpController put() {
    Get.put<HelpController>(controller);
    return controller;
  }

  /// The dots guide.
  static HelpViewFixture dots() {
    final opened = <Uri>[];
    final controller = HelpController(
      launch: (uri) async {
        opened.add(uri);
        return true;
      },
    );
    return HelpViewFixture._(controller, opened);
  }

  /// The FAQ list.
  static HelpViewFixture faq() => dots()..controller.openFaq();

  /// The answer for the ring question.
  static HelpViewFixture answer() => dots()..controller.openAnswer(0);
}
