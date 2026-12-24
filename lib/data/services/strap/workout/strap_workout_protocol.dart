import 'dart:typed_data';

const int strapWorkoutEndpoint = 0x0019;

const List<int> strapWorkoutStateQuery = [0x06, 0x00];

enum StrapWorkoutAction {
  start(0x01),
  pause(0x02),
  resume(0x03),
  end(0x04);

  const StrapWorkoutAction(this.code);

  final int code;
}

List<int> strapWorkoutRequest(int sport) => [0x02, sport, 0x00, 0x00, 0x01];

/// [startSec] is the workout's start in Unix seconds.
Uint8List strapWorkoutStarted(int startSec) => _lifecycle(
  StrapWorkoutAction.start,
  0x06,
  [..._u32(startSec), 0x00, 0x00, 0x00, 0x00],
);

/// Pause, resume or end after [activeSec] seconds of exercise.
Uint8List strapWorkoutChange(StrapWorkoutAction action, int activeSec) =>
    _lifecycle(action, 0x04, _u32(activeSec));

Uint8List _lifecycle(StrapWorkoutAction action, int kind, List<int> value) =>
    Uint8List.fromList([0x03, action.code, kind, 0x00, 0x00, 0x00, ...value]);

List<int> _u32(int value) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.little);

/// The once-a-second progress message of a running workout.
bool isStrapWorkoutFrame(Uint8List payload) =>
    payload.isNotEmpty && payload[0] == 0x14;

/// `10 opcode status`: the answer to the message that began with [opcode].
bool Function(Uint8List) isStrapWorkoutReply(int opcode) =>
    (reply) => reply.length >= 3 && reply[0] == 0x10 && reply[1] == opcode;

bool strapWorkoutAccepted(Uint8List reply) => reply[2] == 0x01;

class StrapWorkoutState {
  const StrapWorkoutState.idle()
    : startSec = null,
      sport = null,
      paused = false;

  const StrapWorkoutState.active({
    required int this.startSec,
    required int this.sport,
    required this.paused,
  });

  final int? startSec;
  final int? sport;
  final bool paused;

  bool get isActive => startSec != null;
}

/// Decodes the answer to [strapWorkoutStateQuery]; null when it is not one.
StrapWorkoutState? parseStrapWorkoutState(Uint8List reply) {
  if (reply.length < 5 ||
      !isStrapWorkoutReply(0x06)(reply) ||
      !strapWorkoutAccepted(reply)) {
    return null;
  }
  if (reply[4] == 0x00) return const StrapWorkoutState.idle();
  final paused = reply[4] == 0x03;
  if (!paused && reply[4] != 0x01 || reply.length < 10) return null;
  return StrapWorkoutState.active(
    startSec: ByteData.sublistView(reply).getUint32(5, Endian.little),
    sport: reply[9],
    paused: paused,
  );
}
