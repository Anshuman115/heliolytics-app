/// An operation that holds the strap for a whole session and can step aside
/// for a sync, then take the strap back.
abstract interface class StrapYielder {
  /// False while stepping aside would cut off something the user is waiting
  /// on, such as a ringing call.
  bool get canYieldNow;

  /// Runs [op] with the strap released, then takes the strap back. Runs [op]
  /// alone when nothing is held.
  Future<T> yieldFor<T>(Future<T> Function() op);
}
