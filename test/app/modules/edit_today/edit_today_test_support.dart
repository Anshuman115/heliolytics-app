import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/edit_today/controllers/edit_today_controller.dart';
import 'package:heliolytics/app/modules/edit_today/views/edit_today_view.dart';

import '../../../support/memory_settings.dart';
import '../today/today_test_support.dart';

const String editTodayDayKey = '2026-11-30';

class MockLayoutStorage extends Mock implements TodayLayoutStorage {}

class MockEditNotes extends Mock implements NotesService {}

/// A layout storage whose write fails while [failing] is set.
class FlakyLayoutStorage extends TodayLayoutStorage {
  FlakyLayoutStorage() : super(testSettings);

  bool failing = false;

  @override
  Future<void> write(TodayLayout value) {
    if (failing) return Future<void>.error(StateError('write failed'));
    return super.write(value);
  }
}

/// One Edit Today screen over a stubbed phone layout and notes route.
class EditTodayFixture {
  EditTodayFixture({this.savedLayout = const TodayLayout()});

  TodayLayout savedLayout;
  DayNotes? notes = const DayNotes(dayKey: editTodayDayKey);
  bool notesFail = false;
  bool writePending = false;
  bool writeFails = false;

  Completer<void>? writeCompleter;

  final MockLayoutStorage storage = MockLayoutStorage();
  final MockEditNotes notesService = MockEditNotes();

  EditTodayController? _controller;

  EditTodayController put() {
    when(() => storage.layout).thenAnswer((_) => savedLayout);
    when(() => storage.write(any())).thenAnswer((invocation) {
      if (writePending) {
        writeCompleter = Completer<void>();
        return writeCompleter!.future;
      }
      if (writeFails) {
        return Future<void>.error(StateError('write failed'));
      }
      savedLayout = invocation.positionalArguments.first as TodayLayout;
      return Future.value();
    });
    when(() => storage.showAll()).thenAnswer((_) async {
      savedLayout = TodayLayout(pinned: savedLayout.pinned);
    });
    when(() => notesService.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) throw StateError('notes failed');
      return notes ?? const DayNotes(dayKey: editTodayDayKey);
    });

    final controller = EditTodayController(
      storage: storage,
      notes: notesService,
      dayKey: editTodayDayKey,
    );
    _controller = controller;
    return controller;
  }

  EditTodayController get controller => _controller!;
}

/// One Edit Today page over the Today fixture, for captures and view tests.
class EditTodayScreen {
  EditTodayScreen({
    this.layout = const TodayLayout(),
    this.dayKey = editTodayDayKey,
    TodayLayoutStorage? editStorage,
    void Function(EditTodayController controller)? setup,
  }) {
    const loads = [4.4, 6.9, 2.5, 9.4, 6.3, 12.5, 8.1];
    final end = DateTime.parse(editTodayDayKey);
    final today = TodayFixture()
      ..initialDayKey = dayKey
      ..initialLayout = layout
      ..metric = ((dayKey) {
        final offset = end.difference(DateTime.parse(dayKey)).inDays;
        return dayMetric(
          dayKey,
          readiness: 78,
          trainingLoad: offset >= 0 && offset < loads.length
              ? loads[loads.length - 1 - offset]
              : 12.4,
        );
      });
    final todayController = today.put();
    Get.put<TodayController>(todayController, tag: EditTodayBinding.todayTag);
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      return const DayNotes(dayKey: editTodayDayKey);
    });
    storage = today.layout;
    final edit = EditTodayController(
      storage: editStorage ?? storage,
      notes: notes,
      dayKey: dayKey,
    );
    Get.put<EditTodayController>(edit);
    setup?.call(edit);
    controller = edit;
  }

  final TodayLayout layout;

  /// The day the page was opened from.
  final String dayKey;
  final MockEditNotes notes = MockEditNotes();
  late final TodayLayoutStorage storage;
  late final EditTodayController controller;

  Widget view({VoidCallback? onClose}) => EditTodayView(onClose: onClose);
}
