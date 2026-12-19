import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

/// Null when [requested] may take the link from [holder], else the
/// user-facing reason it cannot.
String? blockedReason(BandSessionOp requested, BandSessionOp holder) {
  if (holder == BandSessionOp.none) return null;
  if (holder == requested) {
    return 'Wait for the current ${_label(requested)} operation to finish';
  }
  if (requested == BandSessionOp.sync && holder == BandSessionOp.bandAlerts) {
    return 'Turn off band alerts before syncing';
  }
  if (requested == BandSessionOp.liveHr && holder == BandSessionOp.bandAlerts) {
    return 'Turn off band alerts before live HR';
  }
  if (requested == BandSessionOp.sync && holder == BandSessionOp.liveHr) {
    return 'Stop live HR before syncing';
  }
  if (requested == BandSessionOp.liveHr && holder == BandSessionOp.sync) {
    return 'Wait for sync to finish before live HR';
  }
  if (requested == BandSessionOp.motorProof) {
    return 'Wait for ${_label(holder)} to finish';
  }
  return 'Strap busy (${_label(holder)})';
}

String _label(BandSessionOp op) => switch (op) {
  BandSessionOp.sync => 'sync',
  BandSessionOp.liveHr => 'live HR',
  BandSessionOp.motorProof => 'test vibration',
  BandSessionOp.bandAlerts => 'band alerts',
  BandSessionOp.strapConfig => 'strap health settings',
  BandSessionOp.alarms => 'alarms',
  BandSessionOp.dump => 'raw dump',
  BandSessionOp.restart => 'strap restart',
  BandSessionOp.wearCheck => 'wear check',
  BandSessionOp.none => 'idle',
};
