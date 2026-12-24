import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:heliolytics/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/sync_log.dart';

/// Keeps the frozen uploads on the phone so an app restart can send the exact
/// same bytes under the same session id.
abstract class PendingUploadStore {
  /// The saved uploads in send order, or an empty list when none is saved or
  /// what is saved can no longer be trusted (it is then removed). Throws when
  /// the storage cannot be read at all; nothing is removed in that case.
  Future<List<PendingUpload>> load();

  /// Replaces what is saved with [parts], in send order. Returns only after
  /// every byte is on disk.
  Future<void> save(List<PendingUpload> parts);

  /// Removes everything saved.
  Future<void> clear();
}

/// Body bytes live as files in the application support directory (private to
/// the app, never backed up to a shared place). The small metadata record that
/// names them lives in the app's secure key-value store under
/// [metadataKey]:
///
/// ```json
/// {"version":1,"parts":[{"sessionId":"…","contentType":"…","destination":"…",
///   "deviceMac":"…","missingTypes":{"0x13":"timedOut"},
///   "bodyFile":"<sha256 of sessionId>.body","bodyBytes":123,
///   "bodySha256":"…"}]}
/// ```
///
/// A body is written to a temporary file and renamed, so a body file is either
/// whole or absent. The metadata is written after every body it names and is
/// the commit point: no metadata, no pending upload. [load] checks each body
/// against its recorded length and SHA-256 and drops everything on a mismatch.
class FilePendingUploadStore implements PendingUploadStore {
  FilePendingUploadStore({
    required AuthKeyStore metadata,
    required Future<Directory> Function() baseDirectory,
  }) : _metadata = metadata,
       _baseDirectory = baseDirectory;

  static const String metadataKey = 'heliolytics.pending_upload';
  static const String folderName = 'pending_upload';
  static const int _version = 1;

  final AuthKeyStore _metadata;
  final Future<Directory> Function() _baseDirectory;

  Future<Directory> _folder() async =>
      Directory('${(await _baseDirectory()).path}/$folderName');

  @override
  Future<List<PendingUpload>> load() async {
    final raw = await _metadata.read(metadataKey);
    if (raw == null) {
      await _deleteFolder();
      return const [];
    }
    final folder = await _folder();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['version'] != _version) {
        throw const FormatException('unknown pending upload version');
      }
      final parts = <PendingUpload>[];
      for (final entry in json['parts'] as List) {
        parts.add(await _read(folder, entry as Map<String, dynamic>));
      }
      if (parts.isEmpty) throw const FormatException('no parts');
      return List.unmodifiable(parts);
    } on Object catch (e) {
      syncLog('• saved upload is unreadable and was dropped', error: e);
      await clear();
      return const [];
    }
  }

  Future<PendingUpload> _read(Directory folder, Map<String, dynamic> j) async {
    final file = File('${folder.path}/${j['bodyFile'] as String}');
    final body = await file.readAsBytes();
    if (body.length != j['bodyBytes'] ||
        sha256.convert(body).toString() != j['bodySha256']) {
      throw FormatException('saved body ${file.path} does not match');
    }
    return PendingUpload(
      sessionId: j['sessionId'] as String,
      body: body,
      contentType: j['contentType'] as String,
      destination: j['destination'] as String,
      deviceMac: j['deviceMac'] as String?,
      savedAt: switch (j['savedAt']) {
        final String raw => DateTime.tryParse(raw),
        _ => null,
      },
      missingTypes: {
        for (final e in (j['missingTypes'] as Map<String, dynamic>).entries)
          e.key: TypeFetchOutcome.values.byName(e.value as String),
      },
      blockedCode: j['blockedCode'] as String?,
      pairMarked: j['pairMarked'] == true,
      readinessDigests:
          (j['readinessDigests'] as Map<String, dynamic>?)
              ?.cast<String, String>() ??
          const {},
    );
  }

  @override
  Future<void> save(List<PendingUpload> parts) async {
    final folder = await _folder();
    await folder.create(recursive: true);
    final names = <String>{};
    final entries = <Map<String, Object?>>[];
    for (final part in parts) {
      final name = '${sha256.convert(utf8.encode(part.sessionId))}.body';
      names.add(name);
      final file = File('${folder.path}/$name');
      if (!await file.exists() || await file.length() != part.body.length) {
        await _writeWhole(file, part.body);
      }
      entries.add({
        'sessionId': part.sessionId,
        'contentType': part.contentType,
        'destination': part.destination,
        'deviceMac': part.deviceMac,
        'missingTypes': {
          for (final e in part.missingTypes.entries) e.key: e.value.name,
        },
        'bodyFile': name,
        'bodyBytes': part.body.length,
        'bodySha256': sha256.convert(part.body).toString(),
        if (part.blockedCode != null) 'blockedCode': part.blockedCode,
        if (part.pairMarked) 'pairMarked': true,
        if (part.readinessDigests.isNotEmpty)
          'readinessDigests': part.readinessDigests,
        if (part.savedAt != null)
          'savedAt': part.savedAt!.toUtc().toIso8601String(),
      });
    }
    await _metadata.write(
      metadataKey,
      jsonEncode({'version': _version, 'parts': entries}),
    );
    await for (final entity in folder.list()) {
      if (entity is File && !names.contains(entity.uri.pathSegments.last)) {
        await entity.delete();
      }
    }
  }

  @override
  Future<void> clear() async {
    await _metadata.delete(metadataKey);
    await _deleteFolder();
  }

  Future<void> _deleteFolder() async {
    final folder = await _folder();
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<void> _writeWhole(File file, Uint8List bytes) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }
}
