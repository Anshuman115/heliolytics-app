import 'package:heliolytics/app/core/widgets/components/td_dot.dart';

/// The 30-dot strip's phase on the Updates screen.
enum UpdateDotsMode {
  /// The APK downloads: the finished dots fill, the current one rings.
  downloading,

  /// The install runs: the whole strip is filled.
  installing,

  /// The download or install stopped: the strip fills to where it stopped
  /// and the next dot rings.
  failed,

  /// A check runs: the strip is drawn low and still.
  checking,
}

/// How many dots of the strip are filled: 30 dots are 100 %, so each one is
/// 3.33 %. A null progress is no download, so none fill.
int updateFilledDots(double? progress) {
  if (progress == null) return 0;
  return (progress * updateDotCount).floor().clamp(0, updateDotCount);
}

/// The strip's dot count, as OpenPencil draws it.
const int updateDotCount = 30;

/// The 30 dots of [mode] at [progress], left to right.
///
/// The download fills [updateFilledDots] dots and rings the next one; the
/// install fills all 30; a stopped run fills to where it stopped and rings
/// the next one; a check draws all 30 low.
List<DotKind> updateDotKinds(UpdateDotsMode mode, double? progress) {
  if (mode == UpdateDotsMode.installing) {
    return List<DotKind>.filled(updateDotCount, DotKind.good);
  }
  if (mode == UpdateDotsMode.checking) {
    return List<DotKind>.filled(updateDotCount, DotKind.low);
  }
  final filled = updateFilledDots(progress);
  return [
    for (var index = 0; index < updateDotCount; index++)
      if (index < filled)
        DotKind.good
      else if (index == filled)
        DotKind.pending
      else
        DotKind.empty,
  ];
}
