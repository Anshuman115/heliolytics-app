import 'package:heliolytics/strap/link/band_session_state.dart';

class BandSessionLock {
  BandSessionOp _holder = BandSessionOp.none;

  BandSessionOp get holder => _holder;

  /// Null when [op] now holds the link, else the user-facing reason it cannot.
  String? tryAcquire(BandSessionOp op) {
    if (_holder == BandSessionOp.none) {
      _holder = op;
      return null;
    }
    if (_holder == op) {
      return 'Wait for the current ${_label(op)} operation to finish';
    }
    return _blockedMessage(op, _holder);
  }

  void release(BandSessionOp op) {
    if (_holder == op) _holder = BandSessionOp.none;
  }

  String _blockedMessage(BandSessionOp requested, BandSessionOp active) {
    final activeLabel = _label(active);
    if (requested == BandSessionOp.sync && active == BandSessionOp.bandAlerts) {
      return 'Turn off band alerts before syncing';
    }
    if (requested == BandSessionOp.liveHr &&
        active == BandSessionOp.bandAlerts) {
      return 'Turn off band alerts before live HR';
    }
    if (requested == BandSessionOp.sync && active == BandSessionOp.liveHr) {
      return 'Stop live HR before syncing';
    }
    if (requested == BandSessionOp.liveHr && active == BandSessionOp.sync) {
      return 'Wait for sync to finish before live HR';
    }
    if (requested == BandSessionOp.motorProof) {
      return 'Wait for $activeLabel to finish';
    }
    return 'Strap busy ($activeLabel)';
  }

  String _label(BandSessionOp op) => switch (op) {
    BandSessionOp.sync => 'sync',
    BandSessionOp.liveHr => 'live HR',
    BandSessionOp.motorProof => 'test vibration',
    BandSessionOp.bandAlerts => 'band alerts',
    BandSessionOp.strapConfig => 'strap health settings',
    BandSessionOp.dump => 'raw dump',
    BandSessionOp.none => 'idle',
  };
}
