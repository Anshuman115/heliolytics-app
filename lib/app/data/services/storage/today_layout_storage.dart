import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The Today page's layout kept on the phone: which cards are pinned under
/// the top card, in what order, and which are hidden.
///
/// The recovery hero is never part of this layout. Two keys hold the two
/// lists as comma-separated card ids, so a restart keeps the page as the user
/// left it. Unknown ids are dropped on read.
class TodayLayoutStorage extends GetxService {
  TodayLayoutStorage(this._store);

  final AuthKeyStore _store;

  static const String pinnedKey = 'today_pinned_cards';
  static const String hiddenKey = 'today_hidden_cards';

  final RxList<TodayCardId> pinned = <TodayCardId>[].obs;
  final RxList<TodayCardId> hidden = <TodayCardId>[].obs;

  TodayLayout get layout =>
      TodayLayout(pinned: pinned, hidden: hidden).normalized();

  /// Reads the stored layout once at startup.
  Future<TodayLayoutStorage> init() async {
    _apply(await read());
    return this;
  }

  /// The stored layout; a fresh install shows every card in its usual order.
  Future<TodayLayout> read() async => TodayLayout.decode(
    pinned: await _store.read(pinnedKey),
    hidden: await _store.read(hiddenKey),
  );

  /// Stores [value] after dropping anything the page cannot draw.
  Future<void> write(TodayLayout value) async {
    final clean = value.normalized();
    await _store.write(pinnedKey, clean.pinnedValue);
    await _store.write(hiddenKey, clean.hiddenValue);
    _apply(clean);
  }

  /// Pins [id] under the top card. Returns false when two cards are already
  /// pinned and [id] is a third; the frame says to unpin one first.
  Future<bool> pin(TodayCardId id) async {
    final current = layout;
    if (current.isPinned(id)) return true;
    if (current.pinned.length >= TodayLayout.maxPinned) return false;
    await write(
      TodayLayout(
        pinned: [...current.pinned.where((card) => card != id), id],
        hidden: current.hidden,
      ),
    );
    return true;
  }

  Future<void> unpin(TodayCardId id) async {
    final current = layout;
    await write(
      TodayLayout(
        pinned: current.pinned.where((card) => card != id).toList(),
        hidden: current.hidden,
      ),
    );
  }

  /// Shows or hides one card. Hiding a pinned card unpins it; showing a card
  /// leaves the pins as they are.
  Future<void> setHidden(TodayCardId id, {required bool hidden}) async {
    final current = layout;
    await write(
      TodayLayout(
        pinned: hidden
            ? current.pinned.where((card) => card != id).toList()
            : current.pinned,
        hidden: hidden
            ? [...current.hidden.where((card) => card != id), id]
            : current.hidden.where((card) => card != id).toList(),
      ),
    );
  }

  /// Shows every card again and keeps the pins; the all-hidden frame's Show
  /// cards button.
  Future<void> showAll() async => write(TodayLayout(pinned: layout.pinned));

  void _apply(TodayLayout value) {
    pinned.assignAll(value.pinned);
    hidden.assignAll(value.hidden);
  }
}
