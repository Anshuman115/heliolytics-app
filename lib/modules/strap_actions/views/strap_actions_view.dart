// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/strap_actions/controllers/strap_actions_controller.dart';
import 'package:heliolytics/modules/strap_actions/views/strap_actions_copy.dart';

/// Strap › Manage strap: the background link, disconnect, restart and forget,
/// with a confirm dialog over each write.
class StrapActionsView extends GetView<StrapActionsController> {
  const StrapActionsView({super.key});

  static const Set<StrapActionsPageState> _offTone = {
    StrapActionsPageState.backgroundConnection,
    StrapActionsPageState.strapNotConnected,
    StrapActionsPageState.restartFailed,
    StrapActionsPageState.backgroundUnsupported,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final dialog = controller.dialog.value;
      final notice = controller.notice.value;
      final disconnected =
          !controller.strapConnected &&
          state != StrapActionsPageState.restarting &&
          state != StrapActionsPageState.reconnecting;
      final connectError = disconnected ? controller.connectError.value : null;
      final off =
          _offTone.contains(state) ||
          dialog == StrapActionsPageState.forgetConfirm;
      return TdSheetScope(
        open: dialog != null,
        onClose: controller.closeDialog,
        child: DayTone(
          state: off ? TdDayState.off : TdDayState.on,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TdScreen(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp12,
                  children: [
                    const StrapHeader(title: StrapActionsCopy.title),
                    if (connectError != null)
                      TdBanner(
                        icon: TdIcons.bluetoothOff,
                        title: StrapActionsCopy.connectFailed,
                        subtitle: connectError,
                      )
                    else if (state == StrapActionsPageState.strapNotConnected)
                      TdBanner(
                        icon: TdIcons.bluetoothOff,
                        title: controller.disconnectedByOwner
                            ? StrapActionsCopy.paused
                            : StrapActionsCopy.outOfRange,
                        subtitle: controller.disconnectedByOwner
                            ? StrapActionsCopy.connectToResume
                            : StrapActionsCopy.moveClose,
                      ),
                    _Hero(controller: controller, state: state),
                    if (state == StrapActionsPageState.backgroundConnection)
                      _LinkCard(controller: controller),
                    _ActionsCard(controller: controller, state: state),
                    if (state !=
                        StrapActionsPageState.backgroundConnection) ...[
                      const _FinePrint(StrapActionsCopy.forgetKeeps),
                      if (controller.backgroundUnsupported ||
                          controller.backgroundDeclined)
                        _BatterySettingsLink(controller: controller),
                    ],
                    const Spacer(),
                    if (state == StrapActionsPageState.reconnecting)
                      TdButton(
                        label: StrapActionsCopy.cancel,
                        kind: ButtonKind.secondary,
                        onPressed: () => unawaited(controller.disconnect()),
                      ),
                    if (state == StrapActionsPageState.restartFailed &&
                        controller.restartOutcomeUnknown.value)
                      TdButton(
                        label: StrapActionsCopy.refresh,
                        icon: TdIcons.rotateCw,
                        onPressed: () =>
                            unawaited(controller.refreshAfterRestart()),
                      ),
                    if (disconnected)
                      TdButton(
                        label: StrapActionsCopy.connect,
                        icon: TdIcons.bluetooth,
                        onPressed: () => unawaited(controller.connect()),
                      ),
                  ],
                ),
              ),
              if (_toast(state, controller) case final toast?)
                Positioned(
                  left: TdSize.sp16 + TdSize.sp20,
                  right: TdSize.sp16 + TdSize.sp20,
                  bottom: 22,
                  child: IgnorePointer(
                    child: SizedBox(
                      height: 46,
                      child: TdToast(
                        icon: toast.$1,
                        label: toast.$2,
                        size: TdToastSize.card,
                      ),
                    ),
                  ),
                ),
              TdModalLayer(
                label: switch (dialog) {
                  StrapActionsPageState.restartConfirm =>
                    StrapActionsCopy.restartTitle,
                  StrapActionsPageState.forgetConfirm =>
                    StrapActionsCopy.forgetTitle,
                  _ => StrapActionsCopy.disconnectTitle,
                },
                onDismiss: controller.closeDialog,
                alignment: Alignment.center,
                child: dialog == null
                    ? null
                    : _Dialog(
                        key: ValueKey<StrapActionsPageState>(dialog),
                        controller: controller,
                        kind: dialog,
                      ),
              ),
              if (_noticeText(notice) case final text?)
                Positioned(
                  left: TdSize.sp16 + TdSize.sp20,
                  right: TdSize.sp16 + TdSize.sp20,
                  top: 80,
                  child: TdTap(
                    onTap: controller.clearNotice,
                    child: SizedBox(
                      height: 46,
                      child: TdToast(
                        icon: TdIcons.triangleAlert,
                        label: text,
                        size: TdToastSize.card,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  /// The failure toast a notice draws; the restart and connect failures have
  /// their own toast and banner.
  String? _noticeText(StrapActionsNotice? notice) => switch (notice) {
    StrapActionsNotice.disconnectFailed => StrapActionsCopy.disconnectFailed,
    StrapActionsNotice.forgetFailed => StrapActionsCopy.forgetFailed,
    StrapActionsNotice.linkFailed => StrapActionsCopy.linkFailed,
    _ => null,
  };

  /// The toast a state draws at the foot of the page.
  (IconData, String)? _toast(
    StrapActionsPageState state,
    StrapActionsController controller,
  ) => switch (state) {
    StrapActionsPageState.restarting => (
      TdIcons.power,
      StrapActionsCopy.restartingToast,
    ),
    StrapActionsPageState.restartFailed => (
      TdIcons.triangleAlert,
      controller.restartOutcomeUnknown.value
          ? StrapActionsCopy.restartUnknownToast
          : StrapActionsCopy.restartFailedToast,
    ),
    StrapActionsPageState.backgroundUnsupported => (
      TdIcons.triangleAlert,
      StrapActionsCopy.unsupportedToast,
    ),
    _ => null,
  };
}

/// The 10 px line under the actions card.
class _FinePrint extends StatelessWidget {
  const _FinePrint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: _sans(
        size: TdSize.fsXs,
        weight: TdWeight.fwRegular,
        color: context.td.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}

/// The black strap card: the strap label, the link word and one status line.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final StrapActionsController controller;
  final StrapActionsPageState state;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final colors = context.td;
    final restarting = state == StrapActionsPageState.restarting;
    final reconnecting = state == StrapActionsPageState.reconnecting;
    final connected = controller.strapConnected;
    final word = restarting
        ? StrapActionsCopy.restarting
        : reconnecting
        ? StrapActionsCopy.reconnecting
        : connected
        ? StrapActionsCopy.connected
        : StrapActionsCopy.disconnected;
    // OpenPencil draws the reconnect tries and the restart progress as dots and
    // "Try N of M"; the controller exposes no try number, so none is drawn.
    final String? status = restarting
        ? null
        : reconnecting
        ? null
        : connected
        ? StrapActionsCopy.syncedLine(
            controller.sinceLastSync,
            controller.batteryPercent,
          )
        : StrapActionsCopy.lastSynced(controller.sinceLastSync);
    final ring = !connected && !restarting && !reconnecting;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp22,
      ),
      color: colors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(controller.strapLabel.value, style: _caps(colors.mut)),
              Text(StrapActionsCopy.manageCaps, style: _caps(colors.mut)),
            ],
          ),
          Text(
            word,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsDisplayXs,
              fontWeight: TdWeight.fwBold,
              color: colors.bg,
              letterSpacing: -1.2,
              height: 1,
            ),
          ),
          if (status != null)
            Row(
              spacing: TdSize.sp6,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ring ? null : colors.ac,
                    border: ring
                        ? Border.all(color: colors.bg, width: 1.5)
                        : null,
                  ),
                ),
                Expanded(
                  child: Text(
                    status,
                    style: _sans(
                      size: TdSize.fsSm,
                      weight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  TextStyle _caps(Color color) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsTiny,
    fontWeight: TdWeight.fwBold,
    color: color,
    letterSpacing: 1.4,
    height: 11 / TdSize.fsTiny,
  );
}

/// The card that offers to link the strap while the background link is off.
class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.controller});

  final StrapActionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            spacing: TdSize.sp10,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.ac,
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                ),
                child: Icon(TdIcons.bluetooth, size: 20, color: colors.onac),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp2,
                  children: [
                    Text(
                      StrapActionsCopy.backgroundLink,
                      style: _sans(
                        size: TdSize.fsTitleSm,
                        weight: TdWeight.fwBold,
                        color: colors.ink,
                        height: 20 / TdSize.fsTitleSm,
                      ),
                    ),
                    Text(
                      controller.backgroundDeclined
                          ? StrapActionsCopy.declined
                          : StrapActionsCopy.notLinked,
                      style: _sans(
                        size: TdSize.fsSm,
                        weight: TdWeight.fwBold,
                        color: colors.acx,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ],
                ),
              ),
              TdToggle(
                label: StrapActionsCopy.backgroundLink,
                value: false,
                onChanged: (on) =>
                    unawaited(controller.setBackgroundLinked(on)),
              ),
            ],
          ),
          Text(
            StrapActionsCopy.staysLinked,
            style: _sans(
              size: TdSize.fsLabel,
              weight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          TdButton(
            label: StrapActionsCopy.linkStrap,
            icon: TdIcons.link,
            onPressed: () => unawaited(controller.setBackgroundLinked(true)),
          ),
          _BatterySettingsLink(controller: controller),
        ],
      ),
    );
  }
}

/// Opens the phone's battery settings, where the app can be exempted.
class _BatterySettingsLink extends StatelessWidget {
  const _BatterySettingsLink({required this.controller});

  final StrapActionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: () => unawaited(controller.openBatterySettings()),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp6,
        children: [
          Icon(TdIcons.batteryCharging, size: 15, color: colors.mut),
          Text(
            StrapActionsCopy.batterySettings,
            style: _sans(
              size: TdSize.fsLabel,
              weight: TdWeight.fwBold,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

/// The card of rows: the background link switch (unless the link card is
/// showing), disconnect, restart and forget.
class _ActionsCard extends StatelessWidget {
  const _ActionsCard({required this.controller, required this.state});

  final StrapActionsController controller;
  final StrapActionsPageState state;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final restarting = state == StrapActionsPageState.restarting;
    final linkOffered = state == StrapActionsPageState.backgroundConnection;
    final supported = !controller.backgroundUnsupported;
    final canAct =
        controller.strapConnected &&
        state != StrapActionsPageState.reconnecting &&
        !restarting;
    final linked = controller.backgroundLinked;
    final linkSub = !supported
        ? StrapActionsCopy.notAvailable
        : controller.backgroundDeclined
        ? StrapActionsCopy.declined
        : !linked
        ? StrapActionsCopy.notLinked
        : controller.disconnectedByOwner
        ? StrapActionsCopy.linkedPaused
        : controller.strapConnected
        ? StrapActionsCopy.linkedOn
        : StrapActionsCopy.linkedWaiting;
    final linkEnabled = supported && !restarting;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!linkOffered)
            _Row(
              icon: TdIcons.bluetooth,
              title: StrapActionsCopy.backgroundLink,
              sub: linkSub,
              first: true,
              enabled: linkEnabled,
              trailing: TdToggle(
                label: StrapActionsCopy.backgroundLink,
                value: supported && linked,
                onChanged: linkEnabled
                    ? (on) => unawaited(controller.setBackgroundLinked(on))
                    : null,
              ),
            ),
          _Row(
            icon: TdIcons.unplug,
            title: StrapActionsCopy.disconnect,
            sub: StrapActionsCopy.disconnectSub,
            first: linkOffered,
            enabled: canAct,
            onTap: controller.openDisconnectConfirm,
          ),
          _Row(
            icon: TdIcons.power,
            title: StrapActionsCopy.restartStrap,
            sub: controller.restartSupported.value == false
                ? StrapActionsCopy.restartNotSupported
                : !controller.strapConnected
                ? StrapActionsCopy.connectFirst
                : controller.probeFailed.value
                ? StrapActionsCopy.restartUnread
                : null,
            enabled: canAct && controller.restartSupported.value == true,
            onTap: controller.openRestartConfirm,
          ),
          _Row(
            icon: TdIcons.trash2,
            title: StrapActionsCopy.forgetStrap,
            sub: StrapActionsCopy.forgetSub,
            enabled: !restarting,
            onTap: controller.openForgetConfirm,
          ),
        ],
      ),
    );
  }
}

/// One 60 px row: the icon tile, two lines and a chevron or switch. A row
/// that cannot act draws at 40 % and ignores taps.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.sub,
    required this.enabled,
    this.first = false,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? sub;
  final bool enabled;
  final bool first;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: TdTap(
        onTap: enabled ? onTap : null,
        child: Container(
          height: 60,
          decoration: first
              ? null
              : BoxDecoration(
                  border: Border(top: BorderSide(color: colors.line)),
                ),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rLg),
                ),
                child: Icon(icon, size: 18, color: colors.acx),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: TdSize.sp2,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(
                        size: TdSize.fsBodyLg,
                        weight: TdWeight.fwBold,
                        color: colors.ink,
                        height: 19 / TdSize.fsBodyLg,
                      ),
                    ),
                    if (sub != null)
                      Text(
                        sub!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          size: TdSize.fsCaption,
                          weight: TdWeight.fwRegular,
                          color: colors.mut,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                  ],
                ),
              ),
              trailing ??
                  Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dialog of one confirm.
class _Dialog extends StatelessWidget {
  const _Dialog({super.key, required this.controller, required this.kind});

  final StrapActionsController controller;
  final StrapActionsPageState kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (
      IconData icon,
      String title,
      String body,
      String action,
    ) = switch (kind) {
      StrapActionsPageState.restartConfirm => (
        TdIcons.power,
        StrapActionsCopy.restartTitle,
        StrapActionsCopy.restartBody,
        StrapActionsCopy.restart,
      ),
      StrapActionsPageState.forgetConfirm => (
        TdIcons.trash2,
        StrapActionsCopy.forgetTitle,
        StrapActionsCopy.forgetBody,
        StrapActionsCopy.forget,
      ),
      _ => (
        TdIcons.unplug,
        StrapActionsCopy.disconnectTitle,
        StrapActionsCopy.disconnectBody,
        StrapActionsCopy.disconnect,
      ),
    };
    return TdCard(
      width: 320,
      padding: const EdgeInsets.all(TdSize.sp22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp12,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.ac,
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                ),
                child: Icon(icon, size: 22, color: colors.onac),
              ),
            ),
            Text(
              title,
              style: _sans(
                size: TdSize.fsH3,
                weight: TdWeight.fwBold,
                color: colors.ink,
                height: 28 / TdSize.fsH3,
              ),
            ),
            Text(
              body,
              style: _sans(
                size: TdSize.fsLabel,
                weight: TdWeight.fwRegular,
                color: colors.mut,
                height: 18 / TdSize.fsLabel,
              ),
            ),
            Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdButton(
                    label: StrapActionsCopy.cancel,
                    kind: ButtonKind.secondary,
                    onPressed: controller.closeDialog,
                  ),
                ),
                Expanded(
                  child: TdSheetContent(
                    open: () => controller.dialog.value == kind,
                    builder: (_) {
                      final busy = controller.writing.value;
                      return TdButton(
                        label: action,
                        icon: busy ? TdIcons.loader : icon,
                        onPressed: busy ? null : () => unawaited(_confirm()),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Runs the write. A restart closes the dialog at once and the page shows
  /// the restart frames; disconnect and forget keep the dialog open until the
  /// write succeeds, so a failure can be tried again or cancelled.
  Future<void> _confirm() async {
    switch (kind) {
      case StrapActionsPageState.restartConfirm:
        controller.closeDialog();
        await controller.restart();
      case StrapActionsPageState.forgetConfirm:
        await controller.forget();
        if (controller.forgetFailed.value || controller.dialog.value != kind) {
          return;
        }
        controller.closeDialog();
      default:
        await controller.disconnect();
        if (controller.disconnectFailed.value ||
            controller.dialog.value != kind) {
          return;
        }
        controller.closeDialog();
    }
  }
}

/// The sans text style the page's own labels share.
TextStyle _sans({
  required double size,
  required FontWeight weight,
  required Color color,
  required double height,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);
