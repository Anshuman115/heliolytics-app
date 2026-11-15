abstract final class HelioSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Tab navigation floats over shell pages, so the final card must scroll
  /// clear of it instead of ending underneath the overlay.
  static const double shellContentBottomPadding = 220;
}
