import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/modules/edit_today/controllers/edit_today_controller.dart';

import '../edit_today_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(const TodayLayout());
  });
  test('a page with cards opens on the edit sheet', () {
    final controller = EditTodayFixture().put();

    expect(controller.pageState, EditTodayPageState.editMode);
    expect(controller.emptySlots, TodayLayout.maxPinned);
  });

  test('the hold menu state names the card it lifted', () {
    final controller = EditTodayFixture().put();

    controller.openMenu(TodayCardId.sleep);

    expect(controller.pageState, EditTodayPageState.longPressMenu);
    expect(controller.menuCard.value, TodayCardId.sleep);
  });

  test('a third pin is refused and shows the toast', () {
    final controller = EditTodayFixture().put();

    expect(controller.pin(TodayCardId.sleep), isTrue);
    expect(controller.pin(TodayCardId.body), isTrue);
    expect(controller.pin(TodayCardId.load), isFalse);

    expect(controller.pageState, EditTodayPageState.thirdPinRefused);
    expect(controller.pinnedCards, [TodayCardId.sleep, TodayCardId.body]);
    expect(controller.emptySlots, 0);
  });

  test('unpinning frees a place', () {
    final controller = EditTodayFixture().put();
    controller.pin(TodayCardId.sleep);
    controller.pin(TodayCardId.body);

    controller.unpin(TodayCardId.sleep);

    expect(controller.pinnedCards, [TodayCardId.body]);
    expect(controller.emptySlots, 1);
    expect(controller.pin(TodayCardId.load), isTrue);
  });

  test('pinning a hidden card shows it again', () {
    final controller = EditTodayFixture(
      savedLayout: const TodayLayout(hidden: [TodayCardId.body]),
    ).put();

    expect(controller.isHidden(TodayCardId.body), isTrue);
    controller.pin(TodayCardId.body);

    expect(controller.isPinned(TodayCardId.body), isTrue);
    expect(controller.isHidden(TodayCardId.body), isFalse);
  });

  test('hiding a pinned card unpins it', () {
    final controller = EditTodayFixture().put();
    controller.pin(TodayCardId.sleep);

    controller.setHidden(TodayCardId.sleep, hidden: true);

    expect(controller.isPinned(TodayCardId.sleep), isFalse);
    expect(controller.isHidden(TodayCardId.sleep), isTrue);
  });

  test('every card hidden is the all-hidden state', () {
    final controller = EditTodayFixture(
      savedLayout: TodayLayout(hidden: TodayCardId.values.toList()),
    ).put();

    expect(controller.pageState, EditTodayPageState.allHidden);
    expect(controller.draft.value.allHidden, isTrue);
  });

  test('show cards clears every hidden card', () async {
    final fixture = EditTodayFixture(
      savedLayout: TodayLayout(hidden: TodayCardId.values.toList()),
    );
    final controller = fixture.put();

    await controller.showCards();

    expect(controller.draft.value.hidden, isEmpty);
    expect(controller.pageState, EditTodayPageState.editMode);
  });

  test('done writes the draft and shows the toast', () async {
    final fixture = EditTodayFixture();
    final controller = fixture.put();
    controller.pin(TodayCardId.body);

    final saved = await controller.done();

    expect(saved, isTrue);
    expect(controller.pageState, EditTodayPageState.savedToast);
    expect(fixture.savedLayout.pinned, [TodayCardId.body]);
    expect(controller.saving.value, isFalse);
  });

  test('a save in flight is the saving state until it lands', () async {
    final fixture = EditTodayFixture()..writePending = true;
    final controller = fixture.put();
    controller.pin(TodayCardId.body);

    final saved = controller.done();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, EditTodayPageState.saving);

    fixture.writeCompleter!.complete();
    await saved;

    expect(controller.pageState, EditTodayPageState.savedToast);
  });

  test('a failed save keeps the sheet over the error banner', () async {
    final fixture = EditTodayFixture()..writeFails = true;
    final controller = fixture.put();
    controller.pin(TodayCardId.body);

    final saved = await controller.done();

    expect(saved, isFalse);
    expect(controller.pageState, EditTodayPageState.saveFailed);
    expect(controller.hasSaveError, isTrue);
    expect(fixture.savedLayout.pinned, isEmpty);
  });

  test('a hidden card saved with every card hidden stays all hidden', () async {
    final fixture = EditTodayFixture();
    final controller = fixture.put();
    for (final id in TodayCardId.values) {
      controller.setHidden(id, hidden: true);
    }

    await controller.done();

    expect(controller.pageState, EditTodayPageState.allHidden);
  });

  test('the hold menu pin writes at once and closes the menu', () async {
    final fixture = EditTodayFixture();
    final controller = fixture.put();
    controller.openMenu(TodayCardId.sleep);

    await controller.menuPin();

    expect(controller.menuCard.value, isNull);
    expect(controller.pageState, EditTodayPageState.savedToast);
    expect(fixture.savedLayout.pinned, [TodayCardId.sleep]);
  });

  test('a refused hold-menu pin reopens the sheet over the toast', () async {
    final controller = EditTodayFixture().put();
    controller.pin(TodayCardId.sleep);
    controller.pin(TodayCardId.body);
    controller.openMenu(TodayCardId.load);

    await controller.menuPin();

    expect(controller.pageState, EditTodayPageState.thirdPinRefused);
    expect(controller.sheetOpen.value, isTrue);
  });

  test('the hand note is read and its failure leaves it absent', () async {
    final fixture = EditTodayFixture()
      ..notes = const DayNotes(
        dayKey: editTodayDayKey,
        notes: {EditTodayController.noteSlot: 'you today'},
      );
    final controller = fixture.put();
    await controller.loadNotes();

    expect(controller.note, 'you today');

    final failing = EditTodayFixture()..notesFail = true;
    final failed = failing.put();
    await failed.loadNotes();

    expect(failed.note, isNull);
  });
}
