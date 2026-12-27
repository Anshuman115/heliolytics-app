import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';

/// The journal sheet: one day's tags and text, and its save.
///
/// A save replaces the whole day, so the note already stored is read first.
/// When that note is not the one this edit started from, both are joined and
/// the owner saves again.
class JournalEntryController extends GetxController {
  JournalEntryController({
    required this.dayKey,
    required JournalService service,
    required JournalDraftStorage drafts,
    required ConnectivityState connectivity,
    JournalDay? known,
  }) : _service = service,
       _drafts = drafts,
       _connectivity = connectivity,
       _known = known != null {
    _base = (known ?? JournalDay(dayKey: dayKey)).obs;
  }

  final String dayKey;
  final JournalService _service;
  final JournalDraftStorage _drafts;
  final ConnectivityState _connectivity;

  final TextEditingController textField = TextEditingController();
  final TextEditingController tagField = TextEditingController();

  final RxList<String> tags = <String>[].obs;
  final RxString text = ''.obs;
  final RxString typedTag = ''.obs;

  /// The own tags offered as chips.
  final RxList<String> ownTags = <String>[].obs;

  final RxBool saving = false.obs;

  /// True when the stored note could not be read.
  final RxBool readFailed = false.obs;

  /// True when the typed tag was refused.
  final RxBool tagRefused = false.obs;

  /// True when a stored note was joined with this edit.
  final RxBool joined = false.obs;

  /// Why the last save failed; null when it did not.
  final Rxn<Object> saveError = Rxn<Object>();

  /// True when the last save found the phone without a connection.
  final RxBool savedOffline = false.obs;

  /// The stored note this edit started from.
  late final Rx<JournalDay> _base;
  final bool _known;

  /// True once the server answered with the stored note. A copy saved on this
  /// phone can be older.
  bool _hasRead = false;
  bool _closed = false;

  JournalDraft? get _draft => _drafts.drafts[dayKey];

  JournalDay get note =>
      JournalDay(dayKey: dayKey, tags: [...tags], text: text.value.trim());

  bool get unsaved => _draft != null;

  /// True while closing would lose something typed.
  bool get dirty =>
      typedTag.value.trim().isNotEmpty ||
      !note.sameNote(_draft?.note ?? _base.value);

  bool get atTagLimit => tags.length >= JournalRules.maxTags;

  bool get tooManyTags => tags.length > JournalRules.maxTags;

  int get textLength => JournalRules.textLength(text.value);

  bool get textTooLong => textLength > JournalRules.maxText;

  bool get canSave =>
      !saving.value && !tooManyTags && !textTooLong && (unsaved || dirty);

  @override
  void onInit() {
    super.onInit();
    textField.addListener(() => text.value = textField.text);
    tagField.addListener(() {
      if (tagField.text != typedTag.value) tagRefused.value = false;
      typedTag.value = tagField.text;
    });
    final draft = _draft;
    if (draft != null) _base.value = draft.base;
    _show(draft?.note ?? _base.value);
    unawaited(read());
  }

  @override
  void onClose() {
    _closed = true;
    textField.dispose();
    tagField.dispose();
    super.onClose();
  }

  /// Reads the stored note and the own tags.
  Future<void> read() async {
    readFailed.value = false;
    try {
      await _fetch();
    } catch (error) {
      if (_closed) return;
      readFailed.value = !_known && !_hasRead;
      _log('Journal day failed', error);
    }
  }

  Future<void> _fetch() async {
    final journal = await _service.fetchDay(dayKey);
    if (_closed) return;
    _hasRead = !_connectivity.offline.value;
    ownTags.assignAll({...journal.ownTags, ...ownTags});
    await _receive(journal.day(dayKey));
  }

  Future<void> _receive(JournalDay stored) async {
    final untouched = !unsaved && note.sameNote(_base.value);
    final before = _base.value;
    _base.value = stored;
    if (untouched) {
      if (!stored.sameNote(before)) _show(stored);
    } else if (!stored.sameNote(before) && !stored.sameNote(note)) {
      _show(_join(stored, note));
      joined.value = true;
    }
    await _drafts.settle(stored);
  }

  static JournalDay _join(JournalDay stored, JournalDay mine) => JournalDay(
    dayKey: mine.dayKey,
    tags: [
      ...{...stored.tags, ...mine.tags},
    ],
    text: stored.text == mine.text || mine.text.isEmpty
        ? stored.text
        : stored.text.isEmpty
        ? mine.text
        : '${stored.text}\n${mine.text}',
  );

  void _show(JournalDay day) {
    tags.assignAll(day.tags);
    textField.text = day.text;
  }

  void toggle(String tag) {
    if (!tags.contains(tag) && atTagLimit) return;
    AppHaptics.selection();
    if (!tags.remove(tag)) tags.add(tag);
  }

  /// Turns the typed text into a chosen tag. False when it cannot be one.
  bool addTypedTag() {
    if (typedTag.value.trim().isEmpty) return true;
    final tag = JournalRules.tagFrom(typedTag.value);
    if (tag == null || (atTagLimit && !tags.contains(tag))) {
      tagRefused.value = true;
      return false;
    }
    if (!tags.contains(tag)) tags.add(tag);
    if (!JournalRules.fixedTags.contains(tag) && !ownTags.contains(tag)) {
      ownTags.add(tag);
    }
    tagField.clear();
    return true;
  }

  /// Keeps an unsaved edit on the phone, for when the app or the sheet goes
  /// away.
  Future<void> keepDraft() async {
    if (!dirty) return;
    if (note.sameNote(_base.value)) return _drafts.clear(dayKey);
    await _drafts.keep(JournalDraft(note: note, base: _base.value));
  }

  /// Throws the unsaved note away and shows the stored one.
  Future<void> discardDraft() async {
    await _drafts.clear(dayKey);
    saveError.value = null;
    savedOffline.value = false;
    joined.value = false;
    _show(_base.value);
  }

  /// Stores the day. True when the server has it; otherwise the note stays in
  /// the fields and on the phone.
  Future<bool> save() async {
    if (!addTypedTag() || !canSave) return false;
    saving.value = true;
    saveError.value = null;
    savedOffline.value = false;
    joined.value = false;
    try {
      // Kept before the request, so a closed app still has the note.
      await _drafts.keep(JournalDraft(note: note, base: _base.value));
      if (await _connectivity.hasNoConnection()) {
        savedOffline.value = true;
        return false;
      }
      if (!_hasRead) {
        await _fetch();
        savedOffline.value = !_hasRead;
        if (joined.value || savedOffline.value) return false;
      }
      final sent = note;
      await _service.save(sent);
      await _drafts.clear(dayKey);
      _base.value = sent;
      return true;
    } catch (error) {
      saveError.value = error;
      _log('Journal save failed', error);
      return false;
    } finally {
      saving.value = false;
    }
  }

  static void _log(String message, Object error) =>
      AppLogger.instance.log(message, tag: 'journal', error: error);
}
