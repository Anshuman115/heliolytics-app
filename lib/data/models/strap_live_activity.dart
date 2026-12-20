import 'dart:typed_data';

/// Today's live-activity totals decoded from endpoint 0x0016 (`04` / `07`).
class StrapLiveActivity {
  const StrapLiveActivity({
    required this.flags,
    required this.steps,
    this.running,
    this.walking,
    this.distanceMeters,
    this.caloriesKcal,
    this.gaitRaw,
  });

  final int flags;
  final int steps;
  final int? running;
  final int? walking;
  final int? distanceMeters;
  final int? caloriesKcal;
  final Uint8List? gaitRaw;
}
