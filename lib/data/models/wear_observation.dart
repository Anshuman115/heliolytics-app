/// What the strap last said about wear: [worn] true on the wrist, false off
/// body, null unknown (never read, not reported or the link is down). [at] is
/// when that was observed; null before any observation.
class WearObservation {
  const WearObservation({this.worn, this.at});

  final bool? worn;
  final DateTime? at;
}
