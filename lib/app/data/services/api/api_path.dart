import 'package:heliolytics/app/core/day_key.dart';

/// The dynamic segments of API paths, validated and encoded before a request
/// is built or signed.
abstract final class ApiPath {
  /// The longest opaque record id the API accepts.
  static const int maxIdLength = 128;

  /// True for an opaque id the API can carry in one path segment: non-empty,
  /// at most [maxIdLength] characters, not `.` or `..`, and no control
  /// characters.
  static bool isValidId(String id) {
    if (id.isEmpty || id.length > maxIdLength) return false;
    if (id == '.' || id == '..') return false;
    for (final unit in id.codeUnits) {
      if (unit < 0x20 || unit == 0x7F) return false;
    }
    return true;
  }

  /// [id] as one encoded path segment. Throws [ArgumentError] before any
  /// request is built when [isValidId] is false.
  static String segment(String id) {
    if (!isValidId(id)) {
      throw ArgumentError.value(id, 'id', 'Invalid API id');
    }
    return Uri.encodeComponent(id);
  }

  /// [dayKey] as a path segment. Throws [FormatException] before any request
  /// is built when it is not a real calendar day.
  static String day(String dayKey) {
    dayKeyToDate(dayKey);
    return dayKey;
  }
}
