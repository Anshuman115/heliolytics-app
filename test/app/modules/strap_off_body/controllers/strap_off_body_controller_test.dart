import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/app/modules/strap_off_body/controllers/strap_off_body_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../strap_off_body_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('the buzz on and the note on is the on state', () async {
    final f = OffBodyFixture()..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.on);
    expect(f.controller.buzz, isTrue);
    expect(f.controller.phoneNote, isTrue);
    expect(f.controller.onWristTime, '07:12');
    expect(f.controller.status.value, LoadStatus.ready);
  });

  test('the buzz off is the off state', () async {
    final f = OffBodyFixture(reminderValue: onReminder.copyWith(buzz: false))
      ..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.off);
  });

  test('a blocked phone note is the blocked state', () async {
    final f = OffBodyFixture(notesOn: false)..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.phoneNoteBlocked);
    expect(f.controller.shownPhoneNote, isFalse);
  });

  test('a blocked phone with the buzz off stays off', () async {
    final f = OffBodyFixture(
      notesOn: false,
      reminderValue: onReminder.copyWith(buzz: false),
    )..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.off);
  });

  test('a blocked phone with the note off stays on', () async {
    final f = OffBodyFixture(
      notesOn: false,
      reminderValue: onReminder.copyWith(phoneNote: false),
    )..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.on);
    expect(f.controller.shownPhoneNote, isFalse);
  });

  test('a disconnected strap is the offline state', () async {
    final f = OffBodyFixture(bandState: unlinked)..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.strapOffline);
  });

  test('blocked wins over offline', () async {
    final f = OffBodyFixture(bandState: unlinked, notesOn: false)..put();
    await f.controller.load();

    expect(f.controller.state, StrapOffBodyPageState.phoneNoteBlocked);
  });

  test('the lock screen clock and day come from the injected clock', () async {
    final f = OffBodyFixture(now: DateTime.utc(2026, 11, 30, 16, 12))..put();
    await f.controller.load();

    expect(f.controller.lockTime, '21:42');
    expect(f.controller.lockDay, DateTime.utc(2026, 11, 30, 21, 42));
  });

  test('a stale read never replaces a newer one', () async {
    final f = OffBodyFixture()..put();
    final first = Completer<StrapOffBodyReminder>();
    f.fetchCompleter = first;
    final stale = f.controller.load();
    f.fetchCompleter = null;
    f.current = onReminder.copyWith(buzz: false);
    final fresh = f.controller.load();
    await fresh;
    first.complete(onReminder);
    await stale;

    expect(f.controller.reminder.value?.buzz, isFalse);
    expect(f.controller.state, StrapOffBodyPageState.off);
  });

  test('a failed read keeps the last setting', () async {
    final f = OffBodyFixture()..put();
    await f.controller.load();
    f.readError = StateError('read');
    await f.controller.load();

    expect(f.controller.status.value, LoadStatus.failed);
    expect(f.controller.reminder.value?.buzz, isTrue);
    expect(f.controller.state, StrapOffBodyPageState.on);
  });

  test('the buzz toggle writes and lands on the saved report', () async {
    final f = OffBodyFixture(reminderValue: onReminder.copyWith(buzz: false))
      ..put();
    await f.controller.load();

    final ok = await f.controller.setBuzz(true);

    expect(ok, isTrue);
    expect(f.buzzWrites, [true]);
    expect(f.controller.saved.value, isTrue);
    expect(f.controller.state, StrapOffBodyPageState.on);
  });

  test('the note toggle writes off', () async {
    final f = OffBodyFixture()..put();
    await f.controller.load();

    final ok = await f.controller.setPhoneNote(false);

    expect(ok, isTrue);
    expect(f.noteWrites, [false]);
    expect(f.controller.phoneNote, isFalse);
  });

  test('a second tap while a write runs writes nothing', () async {
    final f = OffBodyFixture()..put();
    await f.controller.load();
    f.writeGate = Completer<void>();

    final write = f.controller.setBuzz(false);
    final second = await f.controller.setBuzz(true);

    expect(second, isFalse);
    expect(f.buzzWrites, [false]);
    expect(f.controller.saving.value, isTrue);
    f.writeGate!.complete();
    expect(await write, isTrue);
    expect(f.controller.buzz, isFalse);
  });

  test('a failed write keeps the values and retry sends them again', () async {
    final f = OffBodyFixture()..put();
    await f.controller.load();
    f.writeError = StateError('write');

    final ok = await f.controller.setBuzz(false);

    expect(ok, isFalse);
    expect(f.controller.saveFailed.value, isTrue);
    expect(f.controller.buzz, isTrue);

    f.writeError = null;
    final retried = await f.controller.retrySave();

    expect(retried, isTrue);
    expect(f.buzzWrites, [false, false]);
    expect(f.controller.buzz, isFalse);
    expect(f.controller.saveFailed.value, isFalse);
  });

  test('connect asks the strap then reads again', () async {
    final f = OffBodyFixture(bandState: unlinked)..put();
    await f.controller.load();
    final before = f.fetchCalls;
    await f.controller.connect();

    verify(() => f.sync.connect()).called(1);
    expect(f.fetchCalls, before + 1);
    expect(f.controller.state, StrapOffBodyPageState.strapOffline);
  });

  test('allow asks for notes then reads again', () async {
    final f = OffBodyFixture(notesOn: false)..put();
    await f.controller.load();
    expect(f.controller.state, StrapOffBodyPageState.phoneNoteBlocked);

    f.notes = true;
    final before = f.fetchCalls;
    await f.controller.allowNotifications();

    verify(() => f.notifications.request()).called(1);
    expect(f.fetchCalls, before + 1);
    expect(f.controller.state, StrapOffBodyPageState.on);
  });

  test('dismiss hides the saved and failed reports', () async {
    final f = OffBodyFixture()..put();
    await f.controller.load();
    await f.controller.setBuzz(false);
    expect(f.controller.saved.value, isTrue);
    f.controller.dismissSaved();
    expect(f.controller.saved.value, isFalse);

    f.writeError = StateError('write');
    await f.controller.setBuzz(true);
    expect(f.controller.saveFailed.value, isTrue);
    f.controller.dismissSaved();
    expect(f.controller.saveFailed.value, isFalse);
  });
}
