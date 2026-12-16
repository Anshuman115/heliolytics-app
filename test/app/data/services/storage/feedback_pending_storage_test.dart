import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

const _note = FeedbackNote(
  kind: FeedbackKind.bug,
  text: 'Sleep strip is hard to read at night.',
  appVersion: '1.9.0',
  log: 'line one\nline two',
);

void main() {
  test('there is no pending note at first', () async {
    final pending = FeedbackPendingStorage(await openMemorySettings());

    expect(await pending.read(), isNull);
  });

  test('the note survives a restart and clears when sent', () async {
    await FeedbackPendingStorage(await openMemorySettings()).save(_note);

    final restarted = FeedbackPendingStorage(await SettingsStore.open());
    final stored = await restarted.read();
    expect(stored?.kind, FeedbackKind.bug);
    expect(stored?.text, _note.text);
    expect(stored?.appVersion, '1.9.0');
    expect(stored?.log, _note.log);

    await restarted.clear();
    final afterSendStore = await SettingsStore.open();
    expect(await FeedbackPendingStorage(afterSendStore).read(), isNull);
    expect(afterSendStore.getString(FeedbackPendingStorage.storageKey), isNull);
  });

  test('a newer note replaces the stored one', () async {
    final pending = FeedbackPendingStorage(await openMemorySettings());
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

  test('a note that cannot be parsed reads as none', () async {
    final pending = FeedbackPendingStorage(
      await openMemorySettings({FeedbackPendingStorage.storageKey: 'not json'}),
    );

    expect(await pending.read(), isNull);
  });
}
