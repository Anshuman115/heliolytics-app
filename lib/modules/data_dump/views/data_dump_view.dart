// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/data_dump/controllers/data_dump_controller.dart';
import 'package:heliolytics/modules/data_dump/views/data_dump_copy.dart';
import 'package:heliolytics/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Setup step 5 detour and You & settings › Data dump: a private copy of
/// everything the strap holds, kept on this phone.
class DataDumpView extends GetView<DataDumpController> {
  const DataDumpView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state.value;
      final progress = controller.progress.value;
      final result = controller.result.value;
      final stoppedBy = controller.stoppedBy.value;
      final exportFailed = controller.exportFailed.value;
      final fromSetup = controller.fromSetup;

      final List<String> title;
      final String line;
      String hint;
      final String caption;
      final String note;
      final List<SetupTileFigure> tiles;
      final Widget primary;
      Widget? footer;
      switch (state) {
        case DataDumpState.ready:
          title = DataDumpCopy.readyTitle;
          line = DataDumpCopy.readyLine;
          hint = DataDumpCopy.readyHint;
          caption = DataDumpCopy.keepsCaption;
          note = DataDumpCopy.readyNote;
          tiles = const [
            (value: 'All', label: DataDumpCopy.tileHistory),
            (value: DataDumpCopy.tilePhone, label: DataDumpCopy.tileOnly),
            (value: '0', label: DataDumpCopy.tileUploads),
          ];
          primary = TdButton.setup(
            label: DataDumpCopy.start,
            icon: TdIcons.download,
            onPressed: () => unawaited(controller.start()),
          );
          footer = fromSetup
              ? TdPill(
                  label: DataDumpCopy.skip,
                  tone: PillTone.well,
                  onTap: controller.backToSetup,
                )
              : null;
        case DataDumpState.saving:
          title = DataDumpCopy.savingTitle;
          line = DataDumpCopy.reading(code: progress.code, page: progress.page);
          hint = DataDumpCopy.savingHint;
          caption = DataDumpCopy.keepsCaption;
          note = DataDumpCopy.readyNote;
          tiles = [
            (
              value: '${progress.typesDone}',
              label: progress.typesTotal == 0
                  ? DataDumpCopy.tileTypes
                  : DataDumpCopy.ofTypes(progress.typesTotal),
            ),
            (
              value: DataDumpCopy.megabytes(progress.bytes),
              label: DataDumpCopy.tileMbSoFar,
            ),
            (value: '0', label: DataDumpCopy.tileUploads),
          ];
          primary = const TdButton.setup(
            label: DataDumpCopy.savingAction,
            icon: TdIcons.loader,
            disabled: true,
          );
          final stopping = controller.stopping.value;
          footer = TdPill(
            label: stopping ? DataDumpCopy.stopping : DataDumpCopy.stop,
            tone: PillTone.well,
            onTap: stopping ? null : controller.stop,
          );
        case DataDumpState.saved:
          title = DataDumpCopy.savedTitle;
          line = DataDumpCopy.savedLine;
          final cut = result?.cutShort ?? const [];
          hint = cut.isEmpty
              ? DataDumpCopy.readyHint
              : DataDumpCopy.cutShort(cut);
          caption = DataDumpCopy.keptCaption;
          note = DataDumpCopy.savedNote;
          tiles = [
            (
              value: '${result?.typesRead ?? 0}',
              label: DataDumpCopy.ofOffered(result?.typesOffered),
            ),
            (
              value: DataDumpCopy.megabytes(result?.totalBytes ?? 0),
              label: DataDumpCopy.tileMbRaw,
            ),
            (
              value: DataDumpCopy.megabytes(result?.zipBytes ?? 0),
              label: DataDumpCopy.tileMbZipped,
            ),
          ];
          primary = _exportButton();
          footer = fromSetup
              ? TdPill(
                  label: DataDumpCopy.continueSetup,
                  tone: PillTone.well,
                  onTap: controller.backToSetup,
                )
              : null;
        case DataDumpState.stopped:
          final why = stoppedBy ?? DataDumpStop.failed;
          title = DataDumpCopy.stoppedTitle;
          line = DataDumpCopy.stoppedLine(
            why,
            at: controller.stopAtType.value,
            message: controller.stopMessage.value,
          );
          hint = DataDumpCopy.stoppedHint(why, kept: result != null);
          caption = DataDumpCopy.keptCaption;
          note = DataDumpCopy.stoppedNote(why);
          tiles = [
            (
              value: '${result?.typesRead ?? progress.typesDone}',
              label: DataDumpCopy.ofOffered(result?.typesOffered),
            ),
            (
              value: DataDumpCopy.megabytes(
                result?.totalBytes ?? progress.bytes,
              ),
              label: DataDumpCopy.tileMbRaw,
            ),
            (
              value: DataDumpCopy.megabytes(result?.zipBytes ?? 0),
              label: DataDumpCopy.tileMbZipped,
            ),
          ];
          primary = TdButton.setup(
            label: DataDumpCopy.tryAgain,
            icon: TdIcons.download,
            onPressed: () => unawaited(controller.start()),
          );
          footer = result == null
              ? null
              : TdPill(
                  label: DataDumpCopy.exportSaved,
                  tone: PillTone.well,
                  onTap: () => unawaited(controller.export()),
                );
      }
      if (exportFailed) hint = DataDumpCopy.exportFailed;

      final body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp12,
        children: [
          SetupLine(line),
          SetupTiles(tiles),
          SetupLine(hint),
          SetupAreasCard(caption),
          const Spacer(),
          SetupNote(note),
        ],
      );
      final action = SetupCta(action: primary, footer: footer);
      final page = fromSetup
          ? SetupWizardLayout(
              stepLabel: setupStepLabel(Routes.setupFirstSync),
              activeSegment: SetupWizard.stepNumber(Routes.setupFirstSync),
              titleLines: title,
              body: body,
              action: action,
            )
          : SetupWizardLayout.backBar(
              backBar: Builder(
                builder: (context) => TdBackBar(
                  title: DataDumpCopy.backTitle,
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
              titleLines: title,
              body: body,
              action: action,
            );
      // Back during a run stops it like Stop, so what was read is still
      // written.
      return TdSheetScope(
        open: state == DataDumpState.saving,
        onClose: controller.stop,
        child: page,
      );
    });
  }

  Widget _exportButton() => TdButton.setup(
    label: DataDumpCopy.export,
    icon: TdIcons.download,
    disabled: controller.exporting.value,
    onPressed: () => unawaited(controller.export()),
  );
}
