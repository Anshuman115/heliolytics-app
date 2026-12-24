import 'package:heliolytics/core/utils/activity_origin.dart';

/// The words each origin shows. The id rule above is the only place origin is
/// decided; these getters are the only place it becomes copy.
extension ActivityOriginCopy on ActivityOrigin {
  /// The Summary page's header word, or null when the span stands alone.
  String? get summaryWord => switch (this) {
    ActivityOrigin.manual => 'Manual',
    ActivityOrigin.phone => 'Phone',
    _ => null,
  };

  /// True only when the strap recorded the session, so strap-specific copy is
  /// true. A kept auto session is not a strap recording.
  bool get isStrap => this == ActivityOrigin.strap;

  /// The Summary no-heart-rate banner's subtitle.
  String get noHrBanner =>
      isStrap ? 'Strap off or out of range' : 'No readings for this workout';
}
