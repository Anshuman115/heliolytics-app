import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/edit_today/controllers/edit_today_controller.dart';
import 'package:heliolytics/modules/edit_today/views/edit_today_view.dart';

import '../../support/memory_settings.dart';
import '../today/today_test_support.dart';

const String editTodayDayKey = '2026-11-30';

class MockLayoutStorage extends Mock implements TodayLayoutStorage {}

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

/// One Edit Today screen over a stubbed phone layout.
class EditTodayFixture {
  EditTodayFixture({this.savedLayout = const TodayLayout()});

  TodayLayout savedLayout;
  bool writePending = false;
  bool writeFails = false;

  Completer<void>? writeCompleter;

  final MockLayoutStorage storage = MockLayoutStorage();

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

    final controller = EditTodayController(
      storage: storage,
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
    storage = today.layout;
    final edit = EditTodayController(
      storage: editStorage ?? storage,
      dayKey: dayKey,
    );
    Get.put<EditTodayController>(edit);
    setup?.call(edit);
    controller = edit;
  }

  final TodayLayout layout;

  /// The day the page was opened from.
  final String dayKey;
  late final TodayLayoutStorage storage;
  late final EditTodayController controller;

  Widget view({VoidCallback? onClose}) => EditTodayView(onClose: onClose);
}
