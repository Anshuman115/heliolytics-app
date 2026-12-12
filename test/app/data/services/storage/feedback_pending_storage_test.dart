import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';

class _MemoryKeyStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

const _note = FeedbackNote(
  kind: FeedbackKind.bug,
  text: 'Sleep strip is hard to read at night.',
  appVersion: '1.9.0',
  log: 'line one\nline two',
);

void main() {
  test('there is no pending note at first', () async {
    final pending = await FeedbackPendingStorage(_MemoryKeyStore()).init();

    expect(await pending.read(), isNull);
  });

  test('the note survives a restart and clears when sent', () async {
    final store = _MemoryKeyStore();
    final first = await FeedbackPendingStorage(store).init();

    await first.save(_note);

    final restarted = await FeedbackPendingStorage(store).init();
    final stored = await restarted.read();
    expect(stored?.kind, FeedbackKind.bug);
    expect(stored?.text, _note.text);
    expect(stored?.appVersion, '1.9.0');
    expect(stored?.log, _note.log);

    await restarted.clear();

    final afterSend = await FeedbackPendingStorage(store).init();
    expect(await afterSend.read(), isNull);
    expect(
      store.values.containsKey(FeedbackPendingStorage.storageKey),
      isFalse,
    );
  });

  test('a newer note replaces the stored one', () async {
    final store = _MemoryKeyStore();
    final pending = await FeedbackPendingStorage(store).init();

    await pending.save(_note);
    await pending.save(
      const FeedbackNote(
        kind: FeedbackKind.hello,
        text: 'Hello from the night train.',
        appVersion: '1.9.0',
      ),
    );

    final stored = await pending.read();
    expect(stored?.kind, FeedbackKind.hello);
    expect(stored?.text, 'Hello from the night train.');
    expect(stored?.log, isNull);
  });

  test('a note that cannot be parsed is dropped', () async {
    final store = _MemoryKeyStore()
      ..values[FeedbackPendingStorage.storageKey] = 'not json';
    final pending = await FeedbackPendingStorage(store).init();

    expect(await pending.read(), isNull);
    expect(
      store.values.containsKey(FeedbackPendingStorage.storageKey),
      isFalse,
    );
  });
}
