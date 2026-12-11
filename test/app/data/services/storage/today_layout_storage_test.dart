import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';

import '../../../../support/memory_store.dart';

void main() {
  late MemoryStore store;

  setUp(() => store = MemoryStore());

  test('a fresh install shows every card in its usual order', () async {
    final storage = await TodayLayoutStorage(store).init();

    expect(storage.pinned, isEmpty);
    expect(storage.hidden, isEmpty);
    expect(storage.layout.shown, TodayCardId.values);
    expect(store.data, isEmpty);
  });

  test('the layout survives a restart', () async {
    final storage = await TodayLayoutStorage(store).init();

    await storage.pin(TodayCardId.sleep);
    await storage.pin(TodayCardId.body);
    await storage.setHidden(TodayCardId.stress, hidden: true);

    final restarted = await TodayLayoutStorage(store).init();

    expect(restarted.pinned, [TodayCardId.sleep, TodayCardId.body]);
    expect(restarted.hidden, [TodayCardId.stress]);
    expect(restarted.layout.shown, [
      TodayCardId.sleep,
      TodayCardId.load,
      TodayCardId.body,
      TodayCardId.day,
    ]);
  });

  test('a third pin is refused until one is unpinned', () async {
    final storage = await TodayLayoutStorage(store).init();

    expect(await storage.pin(TodayCardId.sleep), isTrue);
    expect(await storage.pin(TodayCardId.body), isTrue);
    expect(await storage.pin(TodayCardId.load), isFalse);
    expect(storage.pinned, [TodayCardId.sleep, TodayCardId.body]);

    await storage.unpin(TodayCardId.sleep);
    expect(await storage.pin(TodayCardId.load), isTrue);
    expect(storage.pinned, [TodayCardId.body, TodayCardId.load]);
  });

  test(
    'pinning a hidden card shows it, and hiding a pinned card unpins it',
    () async {
      final storage = await TodayLayoutStorage(store).init();

      await storage.setHidden(TodayCardId.body, hidden: true);
      expect(storage.layout.shown, isNot(contains(TodayCardId.body)));

      await storage.pin(TodayCardId.body);
      expect(storage.layout.isHidden(TodayCardId.body), isFalse);
      expect(storage.layout.isPinned(TodayCardId.body), isTrue);

      await storage.setHidden(TodayCardId.body, hidden: true);
      expect(storage.layout.isPinned(TodayCardId.body), isFalse);
      expect(storage.layout.isHidden(TodayCardId.body), isTrue);
    },
  );

  test('showing a card never unpins it', () async {
    final storage = await TodayLayoutStorage(store).init();
    await storage.pin(TodayCardId.sleep);

    await storage.setHidden(TodayCardId.sleep, hidden: false);

    expect(storage.pinned, [TodayCardId.sleep]);
    expect(storage.layout.isHidden(TodayCardId.sleep), isFalse);
  });

  test('pinning a pinned card keeps its place', () async {
    final storage = await TodayLayoutStorage(store).init();
    await storage.pin(TodayCardId.sleep);
    await storage.pin(TodayCardId.body);

    expect(await storage.pin(TodayCardId.sleep), isTrue);
    expect(storage.pinned, [TodayCardId.sleep, TodayCardId.body]);
  });

  test('show all restores every card and keeps the pins', () async {
    final storage = await TodayLayoutStorage(store).init();
    await storage.pin(TodayCardId.sleep);
    for (final id in TodayCardId.values) {
      if (id != TodayCardId.sleep) {
        await storage.setHidden(id, hidden: true);
      }
    }

    await storage.showAll();

    expect(storage.layout.hidden, isEmpty);
    expect(storage.layout.shown, TodayCardId.values);
    expect(storage.pinned, [TodayCardId.sleep]);
  });

  test('every card can be hidden, leaving only the recovery hero', () async {
    final storage = await TodayLayoutStorage(store).init();
    for (final id in TodayCardId.values) {
      await storage.setHidden(id, hidden: true);
    }

    expect(storage.layout.allHidden, isTrue);
    expect(storage.layout.shown, isEmpty);
  });

  test('a stored layout drops unknown ids and caps the pins at two', () async {
    store.data[TodayLayoutStorage.pinnedKey] = 'sleep,nope,body,day,sleep';
    store.data[TodayLayoutStorage.hiddenKey] = 'stress,stress,sleep';

    final storage = await TodayLayoutStorage(store).init();

    expect(storage.pinned, [TodayCardId.sleep, TodayCardId.body]);
    expect(storage.hidden, [TodayCardId.stress]);
  });
}
