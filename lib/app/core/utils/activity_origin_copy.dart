import 'package:heliolytics/app/core/utils/activity_origin.dart';

/// The words each origin shows. The id rule above is the only place origin is
/// decided; these getters are the only place it becomes copy.
extension ActivityOriginCopy on ActivityOrigin {
  /// The Activity page's header word.
  String get activityWord => switch (this) {
    ActivityOrigin.manual => 'Manual',
    ActivityOrigin.phone => 'Phone',
    ActivityOrigin.strap => 'Workout',
    ActivityOrigin.auto => 'Auto session',
    ActivityOrigin.generic => 'Workout',
  };

  /// The Summary page's header word, or null when the span stands alone.
  String? get summaryWord => switch (this) {
    ActivityOrigin.manual => 'Manual',
    ActivityOrigin.phone => 'Phone',
    _ => null,
  };

  /// True only when the strap recorded the session, so strap-specific copy is
  /// true. A kept auto session is not a strap recording.
  bool get isStrap => this == ActivityOrigin.strap;

  /// The no-detail block's body.
  String get noDetailBody => switch (this) {
    ActivityOrigin.manual => 'No trace for a manual entry.',
    ActivityOrigin.strap => 'The strap logged a session, not a trace.',
    _ => 'Only the session summary was saved.',
  };

  /// The no-heart-rate block's body.
  String get noHrBody =>
      isStrap ? 'The strap skipped this one.' : 'No readings for this workout.';

  /// The Summary no-heart-rate banner's subtitle.
  String get noHrBanner =>
      isStrap ? 'Strap off or out of range' : 'No readings for this workout';
}
