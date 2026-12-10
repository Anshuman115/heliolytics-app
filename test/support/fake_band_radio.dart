import 'dart:async';

import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';

class FakeBandRadio implements BandRadio {
  FakeBandRadio([this.state = BandRadioState.ready]);

  BandRadioState state;
  int checks = 0;
  int listeners = 0;
  final _changes = StreamController<BandRadioState>.broadcast();

  @override
  Future<BandRadioState> check() async {
    checks++;
    return state;
  }

  @override
  Stream<BandRadioState> get changes => Stream<BandRadioState>.multi((
    controller,
  ) {
    listeners++;
    final sub = _changes.stream.listen(
      controller.add,
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.onCancel = () {
      listeners--;
      return sub.cancel();
    };
  });

  /// Publishes an adapter change and updates [state].
  void emit(BandRadioState next) {
    state = next;
    _changes.add(next);
  }
}
