import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload_store.dart';

import '../../../../support/memory_store.dart';

PendingUpload _upload(String id, List<int> body) => PendingUpload(
  sessionId: id,
  body: Uint8List.fromList(body),
  contentType: 'multipart/form-data; boundary=b-$id',
  destination: 'https://api.test\nkeydigest',
  deviceMac: 'AA:BB:CC:DD:EE:FF',
  missingTypes: const {'0x13': TypeFetchOutcome.timedOut},
);

void main() {
  late Directory base;
  late MemoryStore metadata;

  FilePendingUploadStore open() =>
      FilePendingUploadStore(metadata: metadata, baseDirectory: () async => base);

  Directory folder() => Directory('${base.path}/${FilePendingUploadStore.folderName}');

  setUp(() {
    base = Directory.systemTemp.createTempSync('pending_upload_store_test');
    metadata = MemoryStore();
    addTearDown(() => base.deleteSync(recursive: true));
  });

  test('a new store over the same storage returns the same bytes and ids', () async {
    final parts = [_upload('100', [0, 255, 13, 10, 7]), _upload('100-p2', [9, 8])];
    await open().save(parts);

    final loaded = await open().load();

    expect(loaded.map((p) => p.sessionId), ['100', '100-p2']);
    expect(loaded[0].body, parts[0].body);
    expect(loaded[1].body, parts[1].body);
    expect(loaded[0].contentType, parts[0].contentType);
    expect(loaded[0].destination, parts[0].destination);
     expect(loaded[0].deviceMac, parts[0].deviceMac);
     expect(loaded[0].missingTypes, {'0x13': TypeFetchOutcome.timedOut});
   });

  test('keeps the time each part was frozen', () async {
    final savedAt = DateTime.utc(2026, 11, 27, 6, 30);
    await open().save([
      PendingUpload(
        sessionId: '100',
        body: Uint8List.fromList([1]),
        contentType: 'multipart/form-data; boundary=b',
        destination: 'https://api.test\nkeydigest',
        deviceMac: 'AA:BB:CC:DD:EE:FF',
        savedAt: savedAt,
      ),
    ]);

    final loaded = await open().load();

    expect(loaded.single.savedAt, savedAt);
  });

  test('a blocked part keeps its code and bytes across a reload', () async {
    await open().save([_upload('100', [1, 2, 3]).blocked('session_conflict'), _upload('200', [4])]);

    final loaded = await open().load();

    expect(loaded.map((p) => p.blockedCode), ['session_conflict', null]);
    expect(loaded[0].body, [1, 2, 3]);
  });

  test('the metadata record holds no body bytes', () async {
    await open().save([_upload('100', List.filled(5000, 1))]);

    expect(metadata.data[FilePendingUploadStore.metadataKey]!.length, lessThan(1000));
  });

  test('saving fewer parts removes the files of the confirmed ones', () async {
    final store = open();
    await store.save([_upload('100', [1]), _upload('100-p2', [2])]);

    await store.save([_upload('100-p2', [2])]);

    expect(folder().listSync(), hasLength(1));
    expect((await open().load()).map((p) => p.sessionId), ['100-p2']);
  });

  test('clear removes the record and every file', () async {
    final store = open();
    await store.save([_upload('100', [1, 2, 3])]);

    await store.clear();

    expect(metadata.data, isEmpty);
    expect(folder().existsSync(), isFalse);
    expect(await open().load(), isEmpty);
  });

  test('a body changed on disk is dropped, not resent', () async {
    await open().save([_upload('100', [1, 2, 3, 4])]);
    (folder().listSync().single as File).writeAsBytesSync([1, 2, 3, 5]);

    expect(await open().load(), isEmpty);
    expect(metadata.data, isEmpty);
    expect(folder().existsSync(), isFalse);
  });

  test('a missing body file is dropped', () async {
    await open().save([_upload('100', [1, 2, 3, 4])]);
    folder().listSync().single.deleteSync();

    expect(await open().load(), isEmpty);
    expect(metadata.data, isEmpty);
  });

  test('a record that is not valid JSON is dropped', () async {
    metadata.data[FilePendingUploadStore.metadataKey] = '{not json';

    expect(await open().load(), isEmpty);
    expect(metadata.data, isEmpty);
  });

  test('a record from another version is dropped', () async {
    await open().save([_upload('100', [1])]);
    metadata.data[FilePendingUploadStore.metadataKey] =
        '{"version":99,"parts":[]}';

    expect(await open().load(), isEmpty);
    expect(folder().existsSync(), isFalse);
  });

  test('files with no record are removed on load', () async {
    await open().save([_upload('100', [1])]);
    metadata.data.clear();

    expect(await open().load(), isEmpty);
    expect(folder().existsSync(), isFalse);
  });

  test('a storage that cannot be read throws and removes nothing', () async {
    await open().save([_upload('100', [1])]);
    final broken = FilePendingUploadStore(
      metadata: _UnreadableStore(metadata),
      baseDirectory: () async => base,
    );

    await expectLater(broken.load(), throwsStateError);
    expect(folder().listSync(), hasLength(1));
  });
}

class _UnreadableStore extends MemoryStore {
  _UnreadableStore(MemoryStore inner) {
    data.addAll(inner.data);
  }

  @override
  Future<String?> read(String key) async => throw StateError('locked');
}
