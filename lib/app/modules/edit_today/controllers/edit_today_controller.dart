import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';

/// The Edit Today states OpenPencil draws, named after its frames.
///
/// The getter picks them in this order: [saving], [saveFailed],
/// [thirdPinRefused], [longPressMenu], [editMode] while the sheet is open,
/// [allHidden], [savedToast], then [editMode]. Saving and a failed save own the
/// sheet until they finish; a refused third pin and the hold menu own the
/// page; an all-hidden layout is the page's own state, so it wins over the
/// saved-toast message.
enum EditTodayPageState {
  editMode,
  longPressMenu,
  thirdPinRefused,
  allHidden,
  savedToast,
  saving,
  saveFailed,
}

/// Today › Edit Today: the phone layout draft, the sheet actions and the
/// saved or failed result.
///
/// Pin and hide changes stay in the draft until Done writes them. The Today
/// page behind the sheet keeps showing the stored layout, as OpenPencil draws it.
class EditTodayController extends GetxController {
  EditTodayController({
    required TodayLayoutStorage storage,
    required NotesService notes,
    this.dayKey,
    DateTime Function()? now,
  }) : _storage = storage,
       _notes = notes,
       _now = now ?? DateTime.now,
       draft = storage.layout.obs {
    sheetOpen = (!storage.layout.allHidden).obs;
  }

  /// The hand note slot the row reads from the notes route.
  static const String noteSlot = 'today.edit-today';

  final TodayLayoutStorage _storage;
  final NotesService _notes;
  final String? dayKey;
  final DateTime Function() _now;

  /// The layout being edited; it only reaches the phone on Done.
  final Rx<TodayLayout> draft;

  late final RxBool sheetOpen;
  final Rxn<TodayCardId> menuCard = Rxn<TodayCardId>();
  final RxBool thirdPinRefused = false.obs;
  final RxBool savedToast = false.obs;
  final RxBool saving = false.obs;
  final RxBool saveFailed = false.obs;
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  String get selectedDayKey => dayKey ?? todayDayKey(now: _now());

  String? get note => dayNotes.value?.text(noteSlot);

  /// True while Done is writing the draft.
  bool get isSaving => saving.value;

  /// True while the sheet reads its save error.
  bool get hasSaveError => saveFailed.value;

  EditTodayPageState get pageState {
    if (saving.value) return EditTodayPageState.saving;
    if (saveFailed.value) return EditTodayPageState.saveFailed;
    if (thirdPinRefused.value) return EditTodayPageState.thirdPinRefused;
    if (menuCard.value != null) return EditTodayPageState.longPressMenu;
    if (sheetOpen.value) return EditTodayPageState.editMode;
    if (draft.value.allHidden) return EditTodayPageState.allHidden;
    if (savedToast.value) return EditTodayPageState.savedToast;
    return EditTodayPageState.editMode;
  }

  List<TodayCardId> get pinnedCards => draft.value.pinned;

  /// The cards not under the top card, in time-of-day order, hidden or not.
  List<TodayCardId> get restCards => [
    for (final id in TodayCardId.values)
      if (!draft.value.isPinned(id)) id,
  ];

  /// The empty pinned places OpenPencil draws as `Pin a card here`.
  int get emptySlots => TodayLayout.maxPinned - draft.value.pinned.length;

  bool isPinned(TodayCardId id) => draft.value.isPinned(id);

  bool isHidden(TodayCardId id) => draft.value.isHidden(id);

  /// True when the card can take a pin now.
  bool canPin(TodayCardId id) =>
      isPinned(id) || draft.value.pinned.length < TodayLayout.maxPinned;

  /// True when both places are taken and this card is not one of them.
  bool isFull(TodayCardId id) => !isPinned(id) && !canPin(id);

  @override
  void onInit() {
    super.onInit();
    unawaited(loadNotes());
  }

  /// Reopens the sheet on the stored layout.
  void startEdit() {
    draft.value = _storage.layout;
    sheetOpen.value = true;
    menuCard.value = null;
    thirdPinRefused.value = false;
    savedToast.value = false;
    saveFailed.value = false;
  }

  /// Closes the sheet and drops the draft.
  void cancel() {
    draft.value = _storage.layout;
    sheetOpen.value = false;
    menuCard.value = null;
    thirdPinRefused.value = false;
    saveFailed.value = false;
  }

  /// Writes the draft to the phone. Success closes the sheet and shows the
  /// toast; failure keeps the sheet open over the error banner. Returns true
  /// when the layout was saved.
  Future<bool> done() async {
    if (saving.value) return false;
    saving.value = true;
    saveFailed.value = false;
    thirdPinRefused.value = false;
    try {
      await _storage.write(draft.value);
      sheetOpen.value = false;
      savedToast.value = true;
      saveFailed.value = false;
      return true;
    } catch (error) {
      AppLogger.instance.log(
        'Today layout save failed',
        tag: 'edit-today',
        error: error,
      );
      saveFailed.value = true;
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// The failed banner's Retry.
  Future<bool> retry() => done();

  /// Pins a card under the top card. A third card is refused with the toast.
  bool pin(TodayCardId id) {
    final current = draft.value;
    if (!current.isPinned(id) &&
        current.pinned.length >= TodayLayout.maxPinned) {
      thirdPinRefused.value = true;
      return false;
    }
    draft.value = TodayLayout(
      pinned: [
        for (final card in current.pinned)
          if (card != id) card,
        id,
      ],
      hidden: [
        for (final card in current.hidden)
          if (card != id) card,
      ],
    ).normalized();
    thirdPinRefused.value = false;
    return true;
  }

  void unpin(TodayCardId id) {
    final current = draft.value;
    draft.value = TodayLayout(
      pinned: [
        for (final card in current.pinned)
          if (card != id) card,
      ],
      hidden: current.hidden,
    ).normalized();
  }

  /// Moves a pinned card within the two places the drag handle controls.
  void movePinned(int from, int to) {
    final pinned = [...draft.value.pinned];
    if (from < 0 || from >= pinned.length) return;
    var target = to;
    if (target > from) target -= 1;
    if (target < 0 || target >= pinned.length) return;
    final card = pinned.removeAt(from);
    pinned.insert(target, card);
    draft.value = TodayLayout(
      pinned: pinned,
      hidden: draft.value.hidden,
    ).normalized();
  }

  /// Shows or hides a card in the draft. Hiding a pinned card unpins it.
  void setHidden(TodayCardId id, {required bool hidden}) {
    final current = draft.value;
    draft.value = TodayLayout(
      pinned: hidden
          ? [
              for (final card in current.pinned)
                if (card != id) card,
            ]
          : current.pinned,
      hidden: hidden
          ? [
              for (final card in current.hidden)
                if (card != id) card,
              id,
            ]
          : [
              for (final card in current.hidden)
                if (card != id) card,
            ],
    ).normalized();
  }

  /// The all-hidden card's Show cards button: show every card and reopen the
  /// sheet so the user can arrange them.
  Future<void> showCards() async {
    await _storage.showAll();
    draft.value = _storage.layout;
    savedToast.value = false;
    sheetOpen.value = true;
    saveFailed.value = false;
  }

  /// Opens the hold menu on a card.
  void openMenu(TodayCardId id) {
    sheetOpen.value = false;
    menuCard.value = id;
    savedToast.value = false;
  }

  void closeMenu() {
    menuCard.value = null;
    sheetOpen.value = true;
  }

  /// The hold menu's Pin under top card, applied to the phone at once.
  Future<void> menuPin() async {
    final id = menuCard.value;
    if (id == null) return;
    menuCard.value = null;
    if (!pin(id)) {
      sheetOpen.value = true;
      return;
    }
    await _storage.write(draft.value);
    sheetOpen.value = false;
    savedToast.value = true;
  }

  /// The hold menu's Hide from Today, applied at once.
  Future<void> menuHide() async {
    final id = menuCard.value;
    if (id == null) return;
    menuCard.value = null;
    setHidden(id, hidden: true);
    await _storage.write(draft.value);
    sheetOpen.value = false;
    savedToast.value = true;
  }

  /// The hold menu's Edit Today.
  void menuEdit() {
    menuCard.value = null;
    startEdit();
  }

  /// Reads the hand note; a failure leaves it absent.
  Future<void> loadNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(selectedDayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Edit Today notes failed',
        tag: 'edit-today',
        error: error,
      );
    }
  }
}
