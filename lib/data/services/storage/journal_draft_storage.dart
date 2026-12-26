import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

/// A note the server does not have: what the owner wrote and the stored note
/// it was written over.
class JournalDraft {
  const JournalDraft({required this.note, required this.base});

  final JournalDay note;
  final JournalDay base;
}

/// The journal notes that are not saved, one per day, kept on the phone so
/// typed text outlives a failed save or a closed app.
///
/// Unlike a check-in answer, a draft is never sent on its own: the owner sees
/// `Not saved` and saves it.
class JournalDraftStorage extends GetxService {
  JournalDraftStorage(this._store) {
    drafts.addAll(_read());
  }

  final SettingsStore _store;

  static const String storageKey = 'journal_drafts';

  final RxMap<String, JournalDraft> drafts = <String, JournalDraft>{}.obs;

  Future<void> keep(JournalDraft draft) {
    drafts[draft.note.dayKey] = draft;
    return _write();
  }

  Future<void> clear(String dayKey) async {
    if (drafts.remove(dayKey) != null) await _write();
  }

  /// Drops the draft of a day whose [stored] note already holds it: the save
  /// arrived although its reply did not.
  Future<void> settle(JournalDay stored) async {
    final draft = drafts[stored.dayKey];
    if (draft != null && draft.note.sameNote(stored)) {
      await clear(stored.dayKey);
    }
  }

  Map<String, JournalDraft> _read() {
    final raw = _store.getString(storageKey);
    if (raw == null) return const {};
    try {
      return {
        for (final item in jsonDecode(raw) as List)
          (item as Map)['note']['dayKey'] as String: JournalDraft(
            note: JournalDay.fromJson(item['note'] as Map<String, dynamic>),
            base: JournalDay.fromJson(item['base'] as Map<String, dynamic>),
          ),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> _write() => drafts.isEmpty
      ? _store.remove(storageKey)
      : _store.set(
          storageKey,
          jsonEncode([
            for (final draft in drafts.values)
              {'note': draft.note.toJson(), 'base': draft.base.toJson()},
          ]),
        );
}
