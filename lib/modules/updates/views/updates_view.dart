// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';
import 'package:heliolytics/modules/updates/views/updates_allow_card.dart';
import 'package:heliolytics/modules/updates/views/updates_copy.dart';
import 'package:heliolytics/modules/updates/views/updates_dots.dart';
import 'package:heliolytics/modules/updates/views/updates_hero.dart';
import 'package:heliolytics/modules/updates/views/updates_notes_card.dart';
import 'package:heliolytics/modules/updates/views/updates_progress_card.dart';
import 'package:heliolytics/modules/updates/views/updates_releases_card.dart';

/// You & settings › Updates: one screen for all nine states OpenPencil draws.
class UpdatesView extends GetView<UpdatesController> {
  const UpdatesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        top: const Padding(
          padding: EdgeInsets.only(top: TdSize.sp18),
          child: TdBackBar(title: UpdatesCopy.title),
        ),
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp16,
          TdSize.sp10,
          TdSize.sp16,
          TdSize.sp16,
        ),
        child: _body(state),
      );
    });
  }

  Widget _body(UpdatesState state) {
    final note = _note(state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        if (state == UpdatesState.failed) _failureBanner(),
        if (state == UpdatesState.offline) _offlineBanner(),
        if (state == UpdatesState.checkFailed) _checkFailedBanner(),
        _hero(state),
        _card(state),
        const Spacer(),
        if (note != null) TdHandNote(note),
        ..._actions(state),
      ],
    );
  }

  Widget _failureBanner() {
    final failure = controller.failure ?? UpdateFailure.download;
    return TdBanner(
      icon: TdIcons.triangleAlert,
      title: UpdatesCopy.failureTitle(failure),
      subtitle: UpdatesCopy.failureLine(failure),
      actionLabel: UpdatesCopy.retry,
      onAction: controller.retry,
      size: TdBannerSize.problem,
    );
  }

  Widget _checkFailedBanner() {
    return TdBanner(
      icon: TdIcons.triangleAlert,
      title: UpdatesCopy.checkFailedTitle,
      subtitle: UpdatesCopy.checkFailedLine,
      actionLabel: UpdatesCopy.retry,
      onAction: controller.retry,
      size: TdBannerSize.problem,
    );
  }

  Widget _offlineBanner() {
    return TdBanner(
      icon: TdIcons.cloudOff,
      title: UpdatesCopy.cantReach,
      subtitle: UpdatesCopy.lastChecked(
        controller.lastCheckedAt,
        controller.now,
      ),
      actionLabel: UpdatesCopy.retry,
      onAction: controller.retry,
      size: TdBannerSize.problem,
    );
  }

  String? _note(UpdatesState state) => switch (state) {
    UpdatesState.upToDate => UpdatesCopy.noteCurrent,
    UpdatesState.downloading => UpdatesCopy.noteCheckedAfter,
    UpdatesState.installing => UpdatesCopy.noteOneMoment,
    UpdatesState.waitsForWorkout => UpdatesCopy.noteAfterRun,
    _ => null,
  };

  String get _releaseVersion =>
      controller.release?.version ?? controller.installedVersion;

  Widget _hero(UpdatesState state) {
    final installed = controller.installedVersion;
    final now = controller.now;
    return switch (state) {
      UpdatesState.upToDate => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$installed',
        sub: UpdatesCopy.checkedAgo(controller.lastCheckedAt, now),
        chip: UpdatesCopy.upToDateChip,
        chipIcon: TdIcons.check,
      ),
      UpdatesState.available => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$_releaseVersion',
        sub: UpdatesCopy.youHave(installed, controller.sizeBytes),
        chip: UpdatesCopy.newChip,
        chipIcon: TdIcons.sparkles,
      ),
      UpdatesState.downloading => UpdatesHero(
        word: UpdatesCopy.percent(controller.progress ?? 0),
        line: TdSize.fsNum84,
        sub: UpdatesCopy.progressLine(
          controller.downloadedBytes,
          controller.sizeBytes,
          _releaseVersion,
        ),
        chip: UpdatesCopy.downloadingChip,
        chipTone: PillTone.well,
      ),
      UpdatesState.installing => const UpdatesHero(
        word: UpdatesCopy.installingWord,
        line: TdSize.fsNum54,
        sub: UpdatesCopy.closesWhenDone,
      ),
      UpdatesState.failed => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$_releaseVersion',
        sub: UpdatesCopy.nothingInstalled,
        chip: UpdatesCopy.failedChip,
        chipTone: PillTone.well,
      ),
      UpdatesState.checking => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$installed',
        sub: UpdatesCopy.askingForVersions,
        chip: UpdatesCopy.checkingChip,
        chipIcon: TdIcons.loader,
        chipTone: PillTone.well,
      ),
      UpdatesState.offline => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$installed',
        sub: UpdatesCopy.checkedAgo(controller.lastCheckedAt, now),
        chip: UpdatesCopy.uncheckedChip,
        chipTone: PillTone.well,
      ),
      UpdatesState.checkFailed || UpdatesState.notServed => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$installed',
        sub: state == UpdatesState.notServed
            ? UpdatesCopy.notServed
            : UpdatesCopy.nothingChecked,
        chip: UpdatesCopy.uncheckedChip,
        chipTone: PillTone.well,
      ),
      UpdatesState.waitsForWorkout => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$_releaseVersion',
        sub: UpdatesCopy.workoutRecording,
        chip: UpdatesCopy.newChip,
        chipIcon: TdIcons.sparkles,
      ),
      UpdatesState.installsNotAllowed => UpdatesHero(
        word: '${UpdatesCopy.vPrefix}$_releaseVersion',
        sub: UpdatesCopy.readyToInstall(controller.sizeBytes),
        chip: UpdatesCopy.newChip,
        chipTone: PillTone.well,
      ),
    };
  }

  Widget _card(UpdatesState state) {
    final version = _releaseVersion;
    return switch (state) {
      UpdatesState.upToDate ||
      UpdatesState.offline ||
      UpdatesState.checkFailed ||
      UpdatesState.notServed =>
        controller.pageUrl == null
            ? const SizedBox.shrink()
            : UpdatesReleasesCard(onReleasePage: controller.openReleasePage),
      UpdatesState.available ||
      UpdatesState.waitsForWorkout => UpdatesNotesCard(
        version: version,
        notes: controller.release?.notes ?? const [],
      ),
      UpdatesState.downloading => UpdatesProgressCard(
        caption: UpdatesCopy.downloadingCaption,
        mode: UpdateDotsMode.downloading,
        progress: controller.progress,
        trailing: UpdatesCopy.progressCounter(
          controller.downloadedBytes,
          controller.sizeBytes,
        ),
      ),
      UpdatesState.installing => UpdatesProgressCard(
        caption: UpdatesCopy.installingCaption,
        mode: UpdateDotsMode.installing,
        progress: controller.progress,
        trailing: '${UpdatesCopy.vPrefix}$version',
        note: UpdatesCopy.verifiedLine,
      ),
      UpdatesState.failed => UpdatesProgressCard(
        caption: UpdatesCopy.stoppedAtCaption,
        mode: UpdateDotsMode.failed,
        progress: controller.progress,
        trailing: UpdatesCopy.progressCounter(
          controller.downloadedBytes,
          controller.sizeBytes,
        ),
      ),
      UpdatesState.checking => UpdatesProgressCard(
        caption: UpdatesCopy.checkingCaption,
        mode: UpdateDotsMode.checking,
        progress: controller.progress,
        skeleton: true,
      ),
      UpdatesState.installsNotAllowed => const UpdatesAllowCard(),
    };
  }

  List<Widget> _actions(UpdatesState state) {
    final size = controller.sizeBytes;
    return switch (state) {
      UpdatesState.upToDate ||
      UpdatesState.checking ||
      UpdatesState.notServed => [
        TdButton(
          label: UpdatesCopy.checkNow,
          icon: TdIcons.refreshCw,
          kind: ButtonKind.secondary,
          onPressed: controller.check,
        ),
      ],
      UpdatesState.available => [
        TdButton(
          label: UpdatesCopy.installButton(size),
          icon: TdIcons.download,
          onPressed: controller.install,
        ),
        TdButton(
          label: UpdatesCopy.later,
          kind: ButtonKind.secondary,
          onPressed: () => Get.back<void>(),
        ),
      ],
      UpdatesState.downloading => [
        TdButton(
          label: UpdatesCopy.cancel,
          icon: TdIcons.x,
          kind: ButtonKind.secondary,
          onPressed: controller.cancel,
        ),
      ],
      UpdatesState.installing => const [
        _FadedButton(
          opacity: 0.4,
          child: TdButton(
            label: UpdatesCopy.installingButton,
            icon: TdIcons.loader,
          ),
        ),
      ],
      UpdatesState.failed => [
        TdButton(
          label: UpdatesCopy.tryAgain,
          icon: TdIcons.refreshCw,
          onPressed: controller.retry,
        ),
        if (controller.pageUrl != null)
          TdButton(
            label: UpdatesCopy.openReleasePage,
            icon: TdIcons.externalLink,
            kind: ButtonKind.secondary,
            onPressed: controller.openReleasePage,
          ),
      ],
      UpdatesState.offline || UpdatesState.checkFailed => [
        TdButton(
          label: UpdatesCopy.tryAgain,
          icon: TdIcons.refreshCw,
          onPressed: controller.retry,
        ),
      ],
      UpdatesState.installsNotAllowed => [
        const TdButton(
          label: UpdatesCopy.openSettings,
          icon: TdIcons.settings,
          onPressed: openAppSettings,
        ),
        TdButton(
          label: UpdatesCopy.later,
          kind: ButtonKind.secondary,
          onPressed: () => Get.back<void>(),
        ),
      ],
      UpdatesState.waitsForWorkout => const [
        _FadedButton(
          opacity: 0.45,
          child: TdButton(
            label: UpdatesCopy.waitsForWorkout,
            icon: TdIcons.timer,
          ),
        ),
      ],
    };
  }
}

/// A button OpenPencil draws faded while its action cannot run.
class _FadedButton extends StatelessWidget {
  const _FadedButton({required this.opacity, required this.child});

  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(opacity: opacity, child: child);
}
