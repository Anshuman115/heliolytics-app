import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/haptics_support.dart';
import '../../../support/memory_settings.dart';
import '../journal_test_support.dart';

const _day = '2026-11-30';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late JournalFixture journal;

  setUp(() async {
    await openMemorySettings();
    journal = JournalFixture();
  });
  tearDown(resetGetx);

  test('a tag is felt when it changes, not when the day is full', () async {
    final felt = recordHaptics();
    final entry = journal.entry(_day);
    await pumpEventQueue();
    entry
      ..toggle('alcohol')
      ..toggle('alcohol');
    expect(felt, [selectionTick, selectionTick]);

    for (var n = 0; !entry.atTagLimit; n++) {
      entry.tags.add('tag $n');
    }
    entry.toggle('ill');
    expect(felt, hasLength(2));
    expect(entry.tags, isNot(contains('ill')));
  });

  test('adds a note to the day it was opened for', () async {
    final entry = journal.entry('2026-11-28');
    await pumpEventQueue();
    expect(entry.canSave, isFalse);

    entry
      ..toggle('alcohol')
      ..textField.text = ' Dinner out. ';

    expect(await entry.save(), isTrue);
    expect(journal.sent.single.dayKey, '2026-11-28');
    expect(journal.sent.single.tags, ['alcohol']);
    expect(journal.sent.single.text, 'Dinner out.');
    expect(journal.drafts.drafts, isEmpty);
  });

  test('clears a day', () async {
    journal.store(_day, tags: ['ill'], text: 'Cold.');
    final entry = journal.entry(_day);
    await pumpEventQueue();

    entry
      ..toggle('ill')
      ..textField.text = '';

    expect(await entry.save(), isTrue);
    expect(journal.sent.single.isEmpty, isTrue);
  });

  test('a failed save keeps the text, also for the next start', () async {
    journal.saveError = noAnswer;
    final entry = journal.entry(_day);
    await pumpEventQueue();
    entry.textField.text = 'Long day.';

    expect(await entry.save(), isFalse);
    expect(entry.saveError.value, noAnswer);
    expect(entry.textField.text, 'Long day.');
    expect(
      JournalDraftStorage(testSettings, journal.server).drafts[_day]?.note.text,
      'Long day.',
    );

    final again = journal.entry(_day);
    await pumpEventQueue();
    expect(again.textField.text, 'Long day.');
    expect(again.unsaved, isTrue);
    journal.saveError = null;
    expect(await again.save(), isTrue);
    expect(journal.stored[_day]?.text, 'Long day.');
    expect(JournalDraftStorage(testSettings, journal.server).drafts, isEmpty);
  });

  test('offline sends nothing and keeps the note', () async {
    journal
      ..offline = true
      ..readError = noAnswer;
    final entry = journal.entry(_day);
    await pumpEventQueue();
    entry.toggle('travel');

    expect(await entry.save(), isFalse);
    expect(entry.savedOffline.value, isTrue);
    expect(journal.sent, isEmpty);
    expect(journal.drafts.drafts[_day]?.note.tags, ['travel']);
  });

  test('a stored note that was not read is joined, never replaced', () async {
    journal
      ..readError = noAnswer
      ..store(_day, tags: ['ill'], text: 'Morning cough.');
    final entry = journal.entry(_day);
    await pumpEventQueue();
    expect(entry.readFailed.value, isTrue);
    entry
      ..toggle('travel')
      ..textField.text = 'Night bus.';

    journal.readError = null;
    expect(await entry.save(), isFalse);
    expect(entry.joined.value, isTrue);
    expect(journal.sent, isEmpty);
    expect(entry.tags, ['ill', 'travel']);
    expect(entry.textField.text, 'Morning cough.\nNight bus.');

    expect(await entry.save(), isTrue);
    expect(journal.stored[_day]?.tags, ['ill', 'travel']);
  });

  test('a saved copy proves nothing about the stored note', () async {
    journal
      ..store(_day, text: 'Written on the other phone.')
      ..savedCopy = const JournalDay(dayKey: _day);
    final entry = journal.entry(_day, known: journal.savedCopy);
    await pumpEventQueue();
    entry.textField.text = 'Night bus.';

    journal.savedCopy = null;
    expect(await entry.save(), isFalse);
    expect(journal.sent, isEmpty);
    expect(entry.textField.text, 'Written on the other phone.\nNight bus.');
  });

  test('a note for one server never shows on another', () async {
    const note = JournalDay(dayKey: _day, text: 'Long day.');
    await journal.drafts.keep(
      const JournalDraft(
        note: note,
        base: JournalDay(dayKey: _day),
      ),
    );
    Future<void> signIn(String serverId) => journal.server.signedIn(
      origin: Uri.parse('https://example.test'),
      serverId: serverId,
      token: 'hlt_new',
    );

    await signIn('server-b');
    expect(journal.drafts.drafts, isEmpty);
    await signIn('server-a');
    expect(journal.drafts.drafts[_day]?.note.text, 'Long day.');
  });

  test('a late read does not wipe what was typed before it', () async {
    final read = journal.reads[_day] = Completer<Journal>();
    final entry = journal.entry(_day);
    entry.textField.text = 'Typed first.';

    read.complete(const Journal(ownTags: ['sauna']));
    await pumpEventQueue();

    expect(entry.textField.text, 'Typed first.');
    expect(entry.ownTags, ['sauna']);
  });

  test('a draft whose save arrived without its reply is settled', () async {
    journal.store(_day, text: 'Long day.');
    await journal.drafts.keep(
      const JournalDraft(
        note: JournalDay(dayKey: _day, text: 'Long day.'),
        base: JournalDay(dayKey: _day),
      ),
    );

    final entry = journal.entry(_day);
    await pumpEventQueue();

    expect(entry.unsaved, isFalse);
    expect(entry.joined.value, isFalse);
    expect(entry.textField.text, 'Long day.');
  });

  test('discarding a draft brings the stored note back', () async {
    journal.store(_day, tags: ['ill']);
    final entry = journal.entry(_day);
    await pumpEventQueue();
    entry.textField.text = 'Not this.';
    await entry.keepDraft();

    await entry.discardDraft();

    expect(entry.textField.text, isEmpty);
    expect(entry.tags, ['ill']);
    expect(entry.canSave, isFalse);
  });

  test('an own tag follows the rules', () async {
    final entry = journal.entry(_day);
    await pumpEventQueue();

    entry.tagField.text = 'tea!';
    expect(entry.addTypedTag(), isFalse);
    expect(entry.tagRefused.value, isTrue);
    expect(entry.tagField.text, 'tea!');

    entry.tagField.text = 'Sauna';
    expect(entry.tagRefused.value, isFalse);
    expect(entry.addTypedTag(), isTrue);
    entry.tagField.text = 'sauna';
    entry.addTypedTag();
    expect(entry.tags, ['sauna']);
    expect(entry.tagField.text, isEmpty);
  });

  test('a tag still in the field is saved with the day', () async {
    final entry = journal.entry(_day);
    await pumpEventQueue();
    entry.tagField.text = 'Sauna';

    expect(await entry.save(), isTrue);
    expect(journal.sent.single.tags, ['sauna']);
  });

  test('takes no ninth tag', () async {
    final entry = journal.entry(_day);
    await pumpEventQueue();
    JournalRules.fixedTags.forEach(entry.toggle);
    for (final own in ['one', 'two']) {
      entry.tagField.text = own;
      expect(entry.addTypedTag(), isTrue);
    }

    entry.tagField.text = 'three';
    expect(entry.addTypedTag(), isFalse);
    expect(entry.tags, hasLength(8));

    entry.toggle('ill');
    expect(entry.addTypedTag(), isTrue);
    expect(entry.tags, contains('three'));
  });

  test('text over 500 characters stays but cannot be saved', () async {
    final entry = journal.entry(_day);
    await pumpEventQueue();
    entry.textField.text = 'a' * 501;
    expect(entry.canSave, isFalse);
    expect(await entry.save(), isFalse);
    expect(entry.textField.text, hasLength(501));

    entry.textField.text = 'a' * 500;
    expect(await entry.save(), isTrue);
  });
}
