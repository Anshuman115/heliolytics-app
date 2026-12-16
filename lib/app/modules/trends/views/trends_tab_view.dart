// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// The Trends page as the shell's Trends tab shows it.
///
/// The tab keeps its own controller under the shell's trends tag, so a link
/// from another screen reaches this selection.
class TrendsTabView extends StatefulWidget {
  const TrendsTabView({super.key});

  @override
  State<TrendsTabView> createState() => _TrendsTabViewState();
}

class _TrendsTabViewState extends State<TrendsTabView> {
  static const String _tag = ShellNavController.trendsTag;

  final TrendsController _controller = TrendsController(
    Get.find<TrendsService>(),
    normal: Get.find<YourNormalService>(),
    notes: Get.find<NotesService>(),
    dayKeys: Get.find<TodayDayKeyService>(),
    sync: Get.find<SyncOrchestratorService>(),
  );

  @override
  void initState() {
    super.initState();
    Get.put<TrendsController>(_controller, tag: _tag);
  }

  @override
  void dispose() {
    Get.delete<TrendsController>(tag: _tag, force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const TrendsView(tag: _tag);
}
