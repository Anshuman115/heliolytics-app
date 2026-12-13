// Ticket 145: compares what a normal phone sync stored with what the replay
// of a Data Dump stored, page by page, in two local backend databases.
//
// Usage:
//   fvm dart run tool/compare_replay.dart \
//     --sync <container>/<database> --replay <container>/<database>
//
// Both databases are read through `docker exec ... psql` in read-only
// transactions, as user `heliolytics` with the container's POSTGRES_PASSWORD.
//
// A page is keyed by type and round start; its bytes are the slice of the
// type's raw blob between its catalog byte offset and the next one. A type
// matches when every replay page is in the sync with the same bytes, except
// the replay's newest page, which may have grown in the later sync (the
// replay's bytes are then a prefix of the sync's).
import 'dart:io';

const _pagesSql = r'''
WITH e AS (
  SELECT s.session_id, x->>'code' AS code,
         coalesce(x->'roundSegments', '[]'::jsonb) AS segs
  FROM sync_sessions s, jsonb_array_elements(s.catalog->'chunked') x
), p AS (
  SELECT e.session_id, e.code, (g->>'byteOffset')::int AS off,
         g->>'roundStart' AS rs,
         lead((g->>'byteOffset')::int) OVER (
           PARTITION BY e.session_id, e.code
           ORDER BY (g->>'byteOffset')::int) AS next_off
  FROM e, jsonb_array_elements(e.segs) g
), whole AS (
  SELECT b.session_id, b.type_code AS code, 0 AS off, '-' AS rs,
         NULL::int AS next_off
  FROM raw_blobs b
  WHERE NOT EXISTS (
    SELECT 1 FROM p WHERE p.session_id = b.session_id AND p.code = b.type_code)
), pages AS (SELECT * FROM p UNION ALL SELECT * FROM whole)
SELECT pages.code, pages.rs,
       coalesce(pages.next_off, octet_length(b.payload)) - pages.off,
       md5(substring(b.payload FROM pages.off + 1
             FOR coalesce(pages.next_off, octet_length(b.payload)) - pages.off))
FROM pages JOIN raw_blobs b
  ON b.session_id = pages.session_id AND b.type_code = pages.code
ORDER BY 1, 2;
''';

const _cursorsSql =
    'SELECT part_key, next_start FROM transfer_cursors ORDER BY 1;';
const _coverageSql =
    'SELECT type_code, data_through FROM coverage ORDER BY 1;';

class _Db {
  _Db(String spec)
    : container = spec.split('/').first,
      database = spec.split('/').last;

  final String container;
  final String database;

  Future<List<List<String>>> query(String sql) async {
    final result = await Process.run('docker', [
      'exec',
      '-e',
      'PGOPTIONS=-c default_transaction_read_only=on',
      '-e',
      'Q=$sql',
      container,
      'sh',
      '-c',
      'PGPASSWORD="\$POSTGRES_PASSWORD" psql -h 127.0.0.1 -U heliolytics '
          '-d $database -v ON_ERROR_STOP=1 -AtF "\t" -c "\$Q"',
    ]);
    if (result.exitCode != 0) {
      throw StateError('$container/$database: ${result.stderr}');
    }
    return [
      for (final line in (result.stdout as String).split('\n'))
        if (line.isNotEmpty) line.split('\t'),
    ];
  }

  /// md5 of the first [length] bytes of the page of [code] at [roundStart].
  Future<String?> prefixMd5(String code, String roundStart, int length) async {
    final rows = await query('''
WITH e AS (
  SELECT s.session_id, x->'roundSegments' AS segs
  FROM sync_sessions s, jsonb_array_elements(s.catalog->'chunked') x
  WHERE x->>'code' = '$code'
)
SELECT md5(substring(b.payload FROM (g->>'byteOffset')::int + 1 FOR $length))
FROM e, jsonb_array_elements(coalesce(e.segs, '[]'::jsonb)) g, raw_blobs b
WHERE g->>'roundStart' = '$roundStart'
  AND b.session_id = e.session_id AND b.type_code = '$code'
LIMIT 1;''');
    return rows.isEmpty ? null : rows.first.first;
  }
}

class _Page {
  _Page(this.length, this.md5);
  final int length;
  final String md5;
}

Map<String, Map<String, _Page>> _byType(List<List<String>> rows) {
  final out = <String, Map<String, _Page>>{};
  for (final row in rows) {
    out.putIfAbsent(row[0], () => {})[row[1]] = _Page(
      int.parse(row[2]),
      row[3],
    );
  }
  return out;
}

Map<String, String> _pairs(List<List<String>> rows) => {
  for (final row in rows) row[0]: row[1],
};

Future<void> main(List<String> args) async {
  String? arg(String name) {
    final at = args.indexOf(name);
    return at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  }

  final syncSpec = arg('--sync');
  final replaySpec = arg('--replay');
  if (syncSpec == null || replaySpec == null) {
    stderr.writeln(
      'Usage: dart run tool/compare_replay.dart '
      '--sync <container>/<db> --replay <container>/<db>',
    );
    exitCode = 2;
    return;
  }
  final sync = _Db(syncSpec);
  final replay = _Db(replaySpec);

  final syncPages = _byType(await sync.query(_pagesSql));
  final replayPages = _byType(await replay.query(_pagesSql));
  var problems = 0;

  stdout.writeln('type\tresult\tpages same/grew/missing/differ\tsync-only');
  final codes = {...syncPages.keys, ...replayPages.keys}.toList()..sort();
  for (final code in codes) {
    final theirs = syncPages[code] ?? const <String, _Page>{};
    final ours = replayPages[code] ?? const <String, _Page>{};
    final newest = (ours.keys.toList()..sort()).lastOrNull;
    var same = 0, grew = 0, missing = 0, differ = 0;
    final notes = <String>[];
    for (final MapEntry(key: roundStart, value: page) in ours.entries) {
      final other = theirs[roundStart];
      if (other == null) {
        missing++;
        notes.add('missing $roundStart');
      } else if (other.md5 == page.md5) {
        same++;
      } else if (roundStart == newest &&
          other.length > page.length &&
          await sync.prefixMd5(code, roundStart, page.length) == page.md5) {
        grew++;
      } else {
        differ++;
        notes.add('differ $roundStart (${page.length} vs ${other.length} B)');
      }
    }
    final syncOnly = theirs.keys.where((k) => !ours.containsKey(k)).length;
    final ok = missing == 0 && differ == 0;
    if (!ok) problems++;
    stdout.writeln(
      '$code\t${ok ? 'match' : 'MISMATCH'}\t$same/$grew/$missing/$differ'
      '\t$syncOnly${notes.isEmpty ? '' : '\t${notes.join('; ')}'}',
    );
  }

  Future<void> marks(String title, String sql) async {
    final theirs = _pairs(await sync.query(sql));
    final ours = _pairs(await replay.query(sql));
    stdout.writeln('\n$title\tsync\treplay\tresult');
    for (final key in ({...theirs.keys, ...ours.keys}.toList()..sort())) {
      final a = theirs[key];
      final b = ours[key];
      // The sync ran after the dump, so its marks may only be later.
      final result = a == null
          ? 'MISSING in sync'
          : b == null
          ? 'sync only'
          : DateTime.parse(a).isBefore(DateTime.parse(b))
          ? 'EARLIER in sync'
          : a == b
          ? 'equal'
          : 'later in sync';
      if (result.startsWith(RegExp('[A-Z]'))) problems++;
      stdout.writeln('$key\t${a ?? '-'}\t${b ?? '-'}\t$result');
    }
  }

  await marks('cursor', _cursorsSql);
  await marks('coverage', _coverageSql);

  stdout.writeln(
    problems == 0
        ? '\nAll replay pages and marks are in the sync.'
        : '\n$problems problem(s).',
  );
  if (problems > 0) exitCode = 1;
}
