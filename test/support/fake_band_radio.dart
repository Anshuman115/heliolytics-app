import 'dart:async';

import 'package:heliolytics/strap/link/band_radio.dart';

class FakeBandRadio implements BandRadio {
  FakeBandRadio([this.state = BandRadioState.ready]);

  BandRadioState state;
  int checks = 0;
  final _changes = StreamController<BandRadioState>.broadcast();

  @override
  Future<BandRadioState> check() async {
    checks++;
    return state;
  }

  @override
  Stream<BandRadioState> get changes => _changes.stream;
}
