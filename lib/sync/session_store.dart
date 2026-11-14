import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/constants.dart' show appDocsSubdir;
import 'package:heliolytics/sync/session.dart';
import 'package:heliolytics/sync/session_catalog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final sessionStoreProvider = FutureProvider<SessionStore>((ref) async {
  final root = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(root.path, appDocsSubdir));
  if (!dir.existsSync()) await dir.create(recursive: true);
  return SessionStore(rootDir: dir);
});

/// Keeps one directory per fetched session: `session.json` and `types.json`.
class SessionStore {
  final Directory rootDir;
  SessionStore({required this.rootDir});

  Directory get _sessionsDir => Directory(p.join(rootDir.path, 'sessions'));

  /// Writes the catalog first and `session.json` last, so a session directory
  /// that has a `session.json` is always complete.
  Future<void> save(Session session, SessionCatalog catalog) async {
    final dir = Directory(p.join(_sessionsDir.path, session.sessionId));
    await dir.create(recursive: true);
    await _writeAtomic(
      File(p.join(dir.path, 'types.json')),
      jsonEncode(catalog.toJson()),
    );
    await _writeAtomic(
      File(p.join(dir.path, 'session.json')),
      jsonEncode(session.toJson()),
    );
  }

  /// The most recently saved session, or null when none exists.
  Future<Session?> latest() async {
    if (!_sessionsDir.existsSync()) return null;
    final ids = _sessionsDir
        .listSync()
        .whereType<Directory>()
        .map((d) => p.basename(d.path))
        .toList()
      ..sort((a, b) => b.compareTo(a));
    for (final id in ids) {
      final file = File(p.join(_sessionsDir.path, id, 'session.json'));
      if (!file.existsSync()) continue;
      return Session.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    }
    return null;
  }

  Future<void> _writeAtomic(File file, String contents) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(contents, flush: true);
    await tmp.rename(file.path);
  }
}
