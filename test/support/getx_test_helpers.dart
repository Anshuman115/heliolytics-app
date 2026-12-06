import 'package:get/get.dart';

/// Clears GetX's global container between tests.
///
/// Call it in `tearDown`: registrations made with `Get.put` inside a test body
/// would otherwise leak into the next test as stale fakes or double puts.
void resetGetx() {
  Get.deleteAll(force: true);
  Get.reset();
}
