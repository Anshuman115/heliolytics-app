import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';

/// The strip of a live workout the server does not hold yet: offline, or an
/// upload that failed with its retry. Null while the workout is saved.
Widget? workoutSaveBanner({
  required bool paused,
  required bool offline,
  required bool notSaved,
  required bool retrying,
  required Object? error,
  required VoidCallback onRetry,
}) {
  if (offline) {
    return const TdBanner(
      icon: TdIcons.cloudOff,
      title: LiveDistanceCopy.offlineTitle,
      subtitle: LiveDistanceCopy.offlineBody,
      size: TdBannerSize.compact,
      radius: TdSize.r22,
    );
  }
  if (!notSaved) return null;
  return TdBanner(
    icon: TdIcons.triangleAlert,
    title: LiveDistanceCopy.notSavedTitle,
    subtitle: error != null
        ? LiveDistanceCopy.retryFailed(error)
        : paused
        ? LiveDistanceCopy.notSavedPaused
        : LiveDistanceCopy.notSavedBody,
    actionLabel: retrying ? LiveDistanceCopy.saving : LiveDistanceCopy.retry,
    onAction: retrying ? null : onRetry,
    size: TdBannerSize.compact,
    radius: TdSize.r22,
  );
}
