import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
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
/// `Not saved` and saves it. Each server has its own drafts.
class JournalDraftStorage extends GetxService {
  JournalDraftStorage(this._store, this._server) {
    drafts.addAll(_read());
    _server.status.listen((_) => drafts.assignAll(_read()));
  }

  final SettingsStore _store;
  final ServerConnection _server;

  String get _key => 'journal_drafts_${_server.account}';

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
    final raw = _store.getString(_key);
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
      ? _store.remove(_key)
      : _store.set(
          _key,
          jsonEncode([
            for (final draft in drafts.values)
              {'note': draft.note.toJson(), 'base': draft.base.toJson()},
          ]),
        );
}
