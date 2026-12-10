import 'package:heliolytics/app/core/widgets/components/td_grab_handle.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_grab_handle', {
    'kind bar': () => const TdGrabHandle(),
  });

  penCaptureTests('grab-handle', {
    'kind-bar': () => const TdGrabHandle(),
  });
}
