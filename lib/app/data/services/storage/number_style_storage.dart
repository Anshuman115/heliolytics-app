import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The number style kept on the phone: plain digits or dots for the big
/// numbers. It starts on Plain, as the Appearance screen draws it; the
/// theme choice lives in ThemeService.
class NumberStyleStorage extends GetxService {
  NumberStyleStorage(this._store);

  final AuthKeyStore _store;

  static const String storageKey = 'number_style';

  /// The style the screen draws before the user picks one.
  static const NumberStyle defaultStyle = NumberStyle.plain;

  final Rx<NumberStyle> _style = defaultStyle.obs;

  /// The style as stored, reactive for the view that draws the chips.
  Rx<NumberStyle> get style => _style;

  /// Reads the stored style once at startup.
  Future<NumberStyleStorage> init() async {
    _style.value = await read();
    return this;
  }

  /// The stored style; a missing or unknown value is the default.
  Future<NumberStyle> read() async =>
      NumberStyle.fromWire(await _store.read(storageKey)) ?? defaultStyle;

  /// Stores the style and updates the value the chips draw.
  Future<void> setStyle(NumberStyle value) async {
    await _store.write(storageKey, value.wireName);
    _style.value = value;
  }
}
