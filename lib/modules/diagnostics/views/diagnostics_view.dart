// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/diagnostics/controllers/diagnostics_controller.dart';
import 'package:heliolytics/modules/diagnostics/views/diagnostics_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Strap › Diagnostics (Y10): the find-device and pattern buzz tests and the
/// raw dump, over the strap link.
class DiagnosticsView extends GetView<DiagnosticsController> {
  const DiagnosticsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final off =
          state == DiagnosticsPageState.findError ||
          state == DiagnosticsPageState.patternError ||
          state == DiagnosticsPageState.dumpError ||
          state == DiagnosticsPageState.dumpPartial;
      return DayTone(
        state: off ? TdDayState.off : TdDayState.on,
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              TdBackBar(
                title: DiagnosticsCopy.title,
                actions: [
                  Tooltip(
                    message: DiagnosticsCopy.logsActionTooltip,
                    excludeFromSemantics: true,
                    child: TdIconButton(
                      icon: TdIcons.scrollText,
                      label: DiagnosticsCopy.logsActionTooltip,
                      onPressed: () => Get.toNamed<void>(Routes.settingsLogs),
                    ),
                  ),
                ],
              ),
              if (state == DiagnosticsPageState.findError)
                TdBanner(
                  icon: TdIcons.unplug,
                  title: DiagnosticsCopy.findErrorBanner.title,
                  subtitle: DiagnosticsCopy.findErrorBanner.sub,
                  actionLabel: DiagnosticsCopy.retry,
                  onAction: () => unawaited(controller.buzzFind()),
                ),
              if (state == DiagnosticsPageState.patternError)
                TdBanner(
                  icon: TdIcons.triangleAlert,
                  title: DiagnosticsCopy.patternErrorBanner.title,
                  subtitle: DiagnosticsCopy.patternErrorBanner.sub,
                  actionLabel: DiagnosticsCopy.retry,
                  onAction: () => unawaited(controller.buzzPattern()),
                ),
              _Hero(state: state, controller: controller),
              if (controller.dumpState.value != null)
                _ToolPills(controller: controller)
              else
                _Tools(controller: controller),
              _DumpCard(controller: controller),
              if (controller.dumpState.value == null)
                Obx(() => _SessionCard.of(controller)),
              TdHandNote(DiagnosticsCopy.note(state)),
            ],
          ),
        ),
      );
    });
  }
}

/// The state's big word, its chip, and the sub line.
class _Hero extends StatelessWidget {
  const _Hero({required this.state, required this.controller});

  final DiagnosticsPageState state;
  final DiagnosticsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final chip = DiagnosticsCopy.heroChip(state, controller);
    final wordColor =
        state == DiagnosticsPageState.findError ||
            state == DiagnosticsPageState.patternError ||
            state == DiagnosticsPageState.dumpError ||
            state == DiagnosticsPageState.dumpPartial
        ? colors.acx
        : colors.ink;
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp4,
        right: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          SizedBox(
            height: TdSize.fsNum62,
            child: Row(
              spacing: TdSize.sp10,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    DiagnosticsCopy.heroWord(state, controller),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsNum62,
                      fontWeight: TdWeight.fwBold,
                      color: wordColor,
                      letterSpacing: -1.5,
                      height: 1,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: TdSize.sp4),
                  child: TdPill(
                    label: chip.label,
                    icon: chip.icon,
                    tone: DiagnosticsCopy.heroChipAccent(state)
                        ? PillTone.accent
                        : PillTone.well,
                    size: PillSize.compact,
                    labelColor: DiagnosticsCopy.heroChipAccent(state)
                        ? null
                        : colors.mut,
                  ),
                ),
              ],
            ),
          ),
          Text(
            DiagnosticsCopy.heroSub(state, controller),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

/// The pair of tappable tool cards.
class _Tools extends StatelessWidget {
  const _Tools({required this.controller});

  final DiagnosticsController controller;

  @override
  Widget build(BuildContext context) {
    final find = controller.findState.value;
    final pattern = controller.patternState.value;
    final findActive =
        find == DiagnosticsPageState.findConnecting ||
        find == DiagnosticsPageState.findBuzzing;
    final patternActive = pattern == DiagnosticsPageState.patternBuzzing;
    final findLabel = switch (find) {
      DiagnosticsPageState.findConnecting => DiagnosticsCopy.findConnecting,
      DiagnosticsPageState.findBuzzing => DiagnosticsCopy.findBuzzing,
      DiagnosticsPageState.findDone => DiagnosticsCopy.findDone,
      DiagnosticsPageState.findError => DiagnosticsCopy.findFailed,
      _ =>
        patternActive || pattern == DiagnosticsPageState.patternError
            ? DiagnosticsCopy.waiting
            : DiagnosticsCopy.findReady,
    };
    final patternLabel = switch (pattern) {
      DiagnosticsPageState.patternBuzzing => DiagnosticsCopy.patternBuzzing,
      DiagnosticsPageState.patternError => DiagnosticsCopy.patternFailed,
      _ =>
        findActive || find == DiagnosticsPageState.findError
            ? DiagnosticsCopy.waiting
            : DiagnosticsCopy.patternReady,
    };
    final findPill = DiagnosticsCopy.findPill(controller);
    final patternPill = DiagnosticsCopy.patternPill(controller);
    return Row(
      spacing: TdSize.sp10,
      children: [
        Expanded(
          child: _ToolCard(
            active: findActive,
            outlined: find == DiagnosticsPageState.findError || findActive,
            icon: TdIcons.vibrate,
            title: DiagnosticsCopy.findTool,
            sub: findLabel,
            pill: findPill,
            onTap: controller.busy && !controller.findRunning
                ? null
                : () => unawaited(controller.buzzFind()),
          ),
        ),
        Expanded(
          child: _ToolCard(
            active: patternActive,
            outlined:
                pattern == DiagnosticsPageState.patternError || patternActive,
            icon: TdIcons.audioWaveform,
            title: DiagnosticsCopy.patternTool,
            sub: patternLabel,
            pill: patternPill,
            onTap: controller.busy
                ? null
                : () => unawaited(controller.buzzPattern()),
          ),
        ),
      ],
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.active,
    required this.outlined,
    required this.icon,
    required this.title,
    required this.sub,
    required this.pill,
    required this.onTap,
  });

  final bool active;
  final bool outlined;
  final IconData icon;
  final String title;
  final String sub;
  final String? pill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final ink = colors.ink;
    final mut = colors.mut;
    return TdTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(TdSize.sp11),
        decoration: BoxDecoration(
          color: active ? colors.ac : colors.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
          border: outlined && !active
              ? Border.all(color: colors.acx, width: 2)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp6,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? colors.onac : colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rMd),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: active ? colors.ac : colors.acx,
                  ),
                ),
                const Spacer(),
                if (pill != null)
                  TdPill(
                    label: pill!,
                    tone: toolPillTone(pill!),
                    size: PillSize.status,
                    // Accent on the ink fill cannot be read in either theme.
                    labelColor: pill == DiagnosticsCopy.findActivePill
                        ? null
                        : mut,
                  ),
              ],
            ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: active ? colors.onac : ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: active ? colors.onac : mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The collapsed find and pattern pills the dump states draw.
class _ToolPills extends StatelessWidget {
  const _ToolPills({required this.controller});

  final DiagnosticsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dumping = controller.dumpBusy;
    Widget pill(IconData icon, String label, VoidCallback? onTap) => TdTap(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp7,
            horizontal: TdSize.sp11,
          ),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rPill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp6,
            children: [
              Icon(icon, size: 13, color: colors.acx),
              Text(
                label,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwSemibold,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // The dump keeps the hero, so each pill says how its own test went.
    final find = switch (controller.findState.value) {
      DiagnosticsPageState.findConnecting => DiagnosticsCopy.pillConnecting,
      DiagnosticsPageState.findBuzzing => DiagnosticsCopy.pillStop,
      DiagnosticsPageState.findError => DiagnosticsCopy.pillFindFailed,
      _ => 'Find',
    };
    final pattern = switch (controller.patternState.value) {
      DiagnosticsPageState.patternBuzzing => DiagnosticsCopy.pillBuzzing,
      DiagnosticsPageState.patternError => DiagnosticsCopy.pillPatternFailed,
      _ => 'Pattern',
    };
    return Row(
      spacing: TdSize.sp8,
      children: [
        pill(
          TdIcons.vibrate,
          find,
          dumping ||
                  controller.patternBusy ||
                  controller.findState.value ==
                      DiagnosticsPageState.findConnecting
              ? null
              : () => unawaited(controller.buzzFind()),
        ),
        pill(
          TdIcons.audioWaveform,
          pattern,
          dumping || controller.busy
              ? null
              : () => unawaited(controller.buzzPattern()),
        ),
      ],
    );
  }
}

/// The raw dump card, in its idle, running, done, error and partial forms.
class _DumpCard extends StatefulWidget {
  const _DumpCard({required this.controller});

  final DiagnosticsController controller;

  @override
  State<_DumpCard> createState() => _DumpCardState();
}

class _DumpCardState extends State<_DumpCard> {
  String? _shareError;

  DiagnosticsController get controller => widget.controller;

  Future<void> _shareDump() async {
    final path = controller.dumpResult.value?.zipPath;
    if (path == null) return;
    try {
      await Share.shareXFiles([XFile(path)]);
      if (!mounted) return;
      setState(() => _shareError = null);
    } catch (error) {
      AppLogger.instance.log(
        'Diagnostics dump share failed',
        tag: 'diagnostics',
        error: error,
      );
      if (!mounted) return;
      setState(() => _shareError = DiagnosticsCopy.dumpShareFailed);
    }
  }

  Future<void> _shareLogs() async {
    final text = [
      for (final line in controller.dumpLog) DiagnosticsCopy.dumpLogLine(line),
    ].join('\n');
    if (text.isEmpty) return;
    try {
      await Share.share(text, subject: 'Heliolytics dump log');
      if (!mounted) return;
      setState(() => _shareError = null);
    } catch (error) {
      AppLogger.instance.log(
        'Diagnostics dump log share failed',
        tag: 'diagnostics',
        error: error,
      );
      if (!mounted) return;
      setState(() => _shareError = DiagnosticsCopy.dumpShareFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dump = controller.dumpState.value;
    final running =
        dump == DiagnosticsPageState.dumpConnecting ||
        dump == DiagnosticsPageState.dumpFetching;
    final done = dump == DiagnosticsPageState.dumpDone;
    final partial = dump == DiagnosticsPageState.dumpPartial;
    final error = dump == DiagnosticsPageState.dumpError;
    final tag = DiagnosticsCopy.dumpTag(controller);
    final children = <Widget>[
      Row(
        spacing: TdSize.sp9,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rMd),
            ),
            child: Icon(TdIcons.flaskConical, size: 16, color: colors.acx),
          ),
          Expanded(
            child: Text(
              DiagnosticsCopy.dumpTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
          if (tag != null)
            Text(
              tag,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwBold,
                color: colors.mut,
                height: 13 / TdSize.fsXs,
              ),
            ),
        ],
      ),
    ];
    if (dump == null) {
      children.add(
        Text(
          DiagnosticsCopy.dumpSub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
      );
      children.add(
        TdButton(
          label: DiagnosticsCopy.dumpStart,
          icon: TdIcons.download,
          height: 36,
          radius: TdSize.rLg,
          onPressed: () => unawaited(controller.startDump()),
        ),
      );
    } else if (running) {
      final doneCount = controller.dumpTypesDone.value ?? 0;
      final totalCount = controller.dumpTypesTotal.value ?? 0;
      final fraction = totalCount > 0 ? doneCount / totalCount : 0.0;
      children.add(
        ClipRRect(
          borderRadius: BorderRadius.circular(TdSize.rXs),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            backgroundColor: colors.well,
            valueColor: AlwaysStoppedAnimation(colors.ac),
          ),
        ),
      );
      if (dump == DiagnosticsPageState.dumpConnecting) {
        children.add(
          Row(
            children: [
              Text(
                DiagnosticsCopy.dumpConnectingLine,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwSemibold,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                DiagnosticsCopy.progressCount(controller) ?? '0 / 255',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 13 / TdSize.fsXs,
                ),
              ),
            ],
          ),
        );
        children.add(
          Text(
            DiagnosticsCopy.dumpConnectingHint,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.dim,
              height: 13 / TdSize.fsXs,
            ),
          ),
        );
      } else {
        children.add(
          Row(
            children: [
              Text(
                controller.dumpCode.value ?? '',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              const Spacer(),
              Text(
                DiagnosticsCopy.progressCount(controller) ?? '',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 13 / TdSize.fsXs,
                ),
              ),
            ],
          ),
        );
        children.add(_LogPane(controller: controller, colors: colors));
        children.add(
          const TdButton(
            label: DiagnosticsCopy.dumpDumping,
            icon: TdIcons.loader,
            kind: ButtonKind.secondary,
            disabled: true,
            height: 36,
            radius: TdSize.rLg,
          ),
        );
      }
    } else if (done || partial) {
      final result = controller.dumpResult.value;
      final types = result?.typesRead ?? 0;
      final zip = result?.zipBytes ?? 0;
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp9,
            horizontal: TdSize.sp11,
          ),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rLg),
          ),
          child: Row(
            spacing: TdSize.sp10,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                DiagnosticsCopy.grouped(types),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsH2,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 33 / TdSize.fsH2,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DiagnosticsCopy.dumpStatsTypes,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
                  Text(
                    DiagnosticsCopy.size(zip),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                partial
                    ? DiagnosticsCopy.dumpStatsPartial
                    : DiagnosticsCopy.dumpStatsComplete,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwBold,
                  color: colors.acx,
                  height: 13 / TdSize.fsXs,
                ),
              ),
            ],
          ),
        ),
      );
      children.add(_LogPane(controller: controller, colors: colors));
      if (done) {
        children.add(
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: TdButton(
                  label: DiagnosticsCopy.dumpShare,
                  icon: TdIcons.share2,
                  height: 36,
                  radius: TdSize.rLg,
                  onPressed: _shareDump,
                ),
              ),
              Expanded(
                child: TdButton(
                  label: DiagnosticsCopy.dumpShareLogs,
                  icon: TdIcons.fileText,
                  kind: ButtonKind.secondary,
                  height: 36,
                  radius: TdSize.rLg,
                  onPressed: _shareLogs,
                ),
              ),
            ],
          ),
        );
      } else {
        children.add(
          TdButton(
            label: DiagnosticsCopy.dumpShareLogs,
            icon: TdIcons.fileText,
            height: 36,
            radius: TdSize.rLg,
            onPressed: _shareLogs,
          ),
        );
      }
    } else if (error) {
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp8,
            horizontal: TdSize.sp12,
          ),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rLg),
          ),
          child: Row(
            spacing: TdSize.sp7,
            children: [
              Icon(TdIcons.triangleAlert, size: 14, color: colors.acx),
              Expanded(
                child: Text(
                  DiagnosticsCopy.dumpErrorLine(controller) ??
                      DiagnosticsCopy.dumpErrorTag,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.acx,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      children.add(_LogPane(controller: controller, colors: colors));
      children.add(
        Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(
              child: TdButton(
                label: DiagnosticsCopy.dumpStartOver,
                icon: TdIcons.rotateCcw,
                height: 36,
                radius: TdSize.rLg,
                onPressed: () => unawaited(controller.startDump()),
              ),
            ),
            Expanded(
              child: TdButton(
                label: DiagnosticsCopy.dumpShareLogs,
                icon: TdIcons.fileText,
                kind: ButtonKind.secondary,
                height: 36,
                radius: TdSize.rLg,
                onPressed: _shareLogs,
              ),
            ),
          ],
        ),
      );
    }
    if (_shareError != null) {
      children.add(
        Text(
          _shareError!,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.acx,
            height: 14 / TdSize.fsCaption,
          ),
        ),
      );
    }
    return TdCard(
      padding: const EdgeInsets.all(TdSize.sp13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: children,
      ),
    );
  }
}

/// The dump log pane: the last three lines the controller recorded.
class _LogPane extends StatelessWidget {
  const _LogPane({required this.controller, required this.colors});

  final DiagnosticsController controller;
  final TdColors colors;

  @override
  Widget build(BuildContext context) {
    final lines = controller.dumpLog;
    final shown = lines.length <= 3 ? lines : lines.sublist(lines.length - 3);
    return Container(
      padding: const EdgeInsets.all(TdSize.sp8),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp2,
        children: [
          for (final line in shown)
            Text(
              DiagnosticsCopy.dumpLogLine(line),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontMono,
                fontSize: TdSize.fsMicro,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 12 / TdSize.fsMicro,
              ),
            ),
        ],
      ),
    );
  }
}

/// The session card: linked state, battery, sync age and MAC tail.
class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.linked,
    required this.battery,
    required this.line,
  });

  /// Reads the live values here, so the [Obx] around it follows them.
  factory _SessionCard.of(DiagnosticsController controller) => _SessionCard(
    linked: controller.linked,
    battery: controller.batteryPercent.value,
    line: DiagnosticsCopy.sessionLine(controller),
  );

  final bool linked;
  final int? battery;
  final String line;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: linked ? colors.ac : colors.mut,
                ),
              ),
              Expanded(
                child: Text(
                  linked
                      ? DiagnosticsCopy.sessionLinked
                      : DiagnosticsCopy.sessionOffline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.ink,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ),
              Text(
                battery == null
                    ? DiagnosticsCopy.dash
                    : '$battery${DiagnosticsCopy.percent}',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
          Text(
            line,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
        ],
      ),
    );
  }
}
