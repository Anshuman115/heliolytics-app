import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The number style kept on the phone: plain digits or dots for the big
/// numbers. It starts on Plain, as the Appearance screen draws it; the
/// theme choice lives in ThemeService.
class NumberStyleStorage extends GetxService {
  NumberStyleStorage(this._store)
    : _style = Rx(
        NumberStyle.fromWire(_store.getString(storageKey)) ?? defaultStyle,
      );

  final SettingsStore _store;

  static const String storageKey = 'number_style';

  /// The style the screen draws before the user picks one.
  static const NumberStyle defaultStyle = NumberStyle.plain;

  final Rx<NumberStyle> _style;

  /// The style as stored (a missing or unknown value is the default),
  /// reactive for the view that draws the chips.
  Rx<NumberStyle> get style => _style;

  /// Stores the style and updates the value the chips draw.
  Future<void> setStyle(NumberStyle value) async {
    await _store.set(storageKey, value.wireName);
    _style.value = value;
  }
}
