// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/manage_strap/controllers/manage_strap_controller.dart';
import 'package:heliolytics/modules/manage_strap/views/manage_strap_copy.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/routes/release_hidden.dart';

TextStyle _sans({
  required double size,
  required FontWeight weight,
  required Color color,
  required double height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);

/// Strap › Manage strap: the strap hero, its name, address and firmware, the
/// firmware check and install flow, and the rename, forget and pair-another
/// sheets.
class ManageStrapView extends GetView<ManageStrapController> {
  const ManageStrapView({super.key});

  static const Set<ManageStrapState> _offTone = {
    ManageStrapState.chargeFirst,
    ManageStrapState.failed,
    ManageStrapState.forgetConfirm,
    ManageStrapState.offline,
    ManageStrapState.renameFailed,
    ManageStrapState.strapAway,
  };

  static const Set<ManageStrapState> _firmwareStates = {
    ManageStrapState.upToDate,
    ManageStrapState.updateAvailable,
    ManageStrapState.chargeFirst,
    ManageStrapState.firmwareChecking,
    ManageStrapState.installing,
    ManageStrapState.done,
    ManageStrapState.failed,
    ManageStrapState.offline,
    ManageStrapState.strapAway,
  };

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ManageStrapController>(
      builder: (_) => Obx(() {
        final state = controller.state;
        final note = ManageStrapCopy.note(state);
        final sheet = _isRename(state)
            ? _RenameSheet(controller: controller, state: state)
            : switch (state) {
                ManageStrapState.forgetConfirm => _ForgetSheet(
                  controller: controller,
                ),
                ManageStrapState.pairAnother => _PairSheet(
                  controller: controller,
                ),
                _ => null,
              };
        // Back and the scrim close the open sheet; a rename that is saving
        // keeps it up.
        final VoidCallback? closeSheet = switch (state) {
          ManageStrapState.renameSaving => null,
          ManageStrapState.forgetConfirm => controller.cancelForget,
          ManageStrapState.pairAnother => controller.stopPair,
          _ => controller.cancelRename,
        };
        return TdSheetScope(
          open: sheet != null,
          onClose: closeSheet,
          child: DayTone(
            state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TdScreen(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TdSize.sp12,
                    children: [
                      const StrapHeader(title: ManageStrapCopy.title),
                      ?_banner(state),
                      _Hero(controller: controller, state: state),
                      if (_firmwareStates.contains(state) &&
                          !(releaseHiddenControls &&
                              state == ManageStrapState.strapAway))
                        ..._firmware(state),
                      // Rename, Forget and Pair stay when the strap is away or
                      // the phone is offline.
                      if (!_firmwareStates.contains(state) ||
                          state == ManageStrapState.strapAway ||
                          state == ManageStrapState.offline) ...[
                        _DetailsCard(controller: controller),
                        _Actions(controller: controller),
                      ],
                      const Spacer(),
                      if (state == ManageStrapState.done)
                        TdTap(
                          onTap: controller.dismissUpdate,
                          child: const TdToast(
                            icon: TdIcons.check,
                            label: ManageStrapCopy.firmwareUpdated,
                          ),
                        )
                      else if (state == ManageStrapState.renamed)
                        TdTap(
                          onTap: controller.dismissRenamed,
                          child: const TdToast(
                            icon: TdIcons.check,
                            label: ManageStrapCopy.renamed,
                          ),
                        )
                      else if (note != null)
                        Center(
                          child: TdHandNote(note, size: TdHandNoteSize.h2),
                        ),
                    ],
                  ),
                ),
                TdModalLayer(
                  label: switch (state) {
                    ManageStrapState.forgetConfirm =>
                      ManageStrapCopy.forgetTitle,
                    ManageStrapState.pairAnother => ManageStrapCopy.pairTitle,
                    _ => ManageStrapCopy.renameTitle,
                  },
                  onDismiss: closeSheet,
                  child: sheet,
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  static bool _isRename(ManageStrapState state) =>
      state == ManageStrapState.rename ||
      state == ManageStrapState.renameSaving ||
      state == ManageStrapState.renameFailed;

  Widget? _banner(ManageStrapState state) => switch (state) {
    ManageStrapState.chargeFirst => TdBanner(
      icon: TdIcons.batteryLow,
      title: ManageStrapCopy.chargeToUpdate,
      subtitle: ManageStrapCopy.needsLine(controller.level),
    ),
    ManageStrapState.failed => TdBanner(
      icon: TdIcons.triangleAlert,
      title: ManageStrapCopy.updateFailed,
      subtitle: ManageStrapCopy.failedLine(controller.firmware.value),
      actionLabel: ManageStrapCopy.retry,
      onAction: controller.retryInstall,
    ),
    ManageStrapState.offline => TdBanner(
      icon: TdIcons.wifiOff,
      title: ManageStrapCopy.offlineTitle,
      subtitle: ManageStrapCopy.cantCheck,
      actionLabel: ManageStrapCopy.retry,
      onAction: controller.checkFirmware,
    ),
    ManageStrapState.strapAway => TdBanner(
      icon: TdIcons.bluetoothOff,
      title: ManageStrapCopy.strapNotConnected,
      subtitle:
          controller.connectError.value ??
          (releaseHiddenControls
              ? ManageStrapCopy.moveClose
              : ManageStrapCopy.updatesNeedNearby),
      actionLabel: controller.connecting.value
          ? ManageStrapCopy.connecting
          : ManageStrapCopy.scan,
      onAction: controller.connecting.value ? null : controller.scanStrap,
    ),
    _ => null,
  };

  List<Widget> _firmware(ManageStrapState state) {
    final firmware = controller.firmware.value;
    final level = controller.level;
    final strapOk = controller.strapConnected;
    final batteryOk =
        level == null || level >= ManageStrapController.updateMinLevel;
    final needs = [
      _Need(
        icon: batteryOk ? TdIcons.check : TdIcons.circleAlert,
        label: ManageStrapCopy.needBattery,
        value: level == null ? ManageStrapCopy.dash : '$level%',
        bad: !batteryOk,
      ),
      _Need(
        icon: strapOk ? TdIcons.check : TdIcons.circleAlert,
        label: ManageStrapCopy.needStrapClose,
        value: strapOk ? ManageStrapCopy.near : ManageStrapCopy.notFound,
        bad: !strapOk,
      ),
      _Need(
        icon: controller.offline ? TdIcons.circleAlert : TdIcons.check,
        label: ManageStrapCopy.needInternet,
        value: controller.offline ? ManageStrapCopy.off : ManageStrapCopy.on,
        bad: controller.offline,
      ),
    ];
    if (state == ManageStrapState.strapAway) {
      needs.insert(0, needs.removeAt(1));
    }
    final since = controller.now.difference(
      firmware?.lastCheckedAt ?? controller.now,
    );
    return switch (state) {
      ManageStrapState.upToDate => [
        _Card(
          children: [
            const _Head(
              caption: ManageStrapCopy.firmwareCaps,
              pill: ManageStrapCopy.latest,
            ),
            const _DoneTile(),
            const _Title(ManageStrapCopy.upToDate, size: TdSize.fsNum28),
            _Line(
              ManageStrapCopy.checkedLine(firmware?.installedVersion, since),
            ),
          ],
        ),
        TdButton(
          label: ManageStrapCopy.checkAgain,
          icon: TdIcons.refreshCw,
          kind: ButtonKind.secondary,
          onPressed: controller.checkFirmware,
        ),
      ],
      ManageStrapState.updateAvailable ||
      ManageStrapState.chargeFirst ||
      ManageStrapState.strapAway => [
        _Card(
          children: [
            const _Head(
              caption: ManageStrapCopy.firmwareCaps,
              pill: ManageStrapCopy.newPill,
            ),
            _Big(firmware?.availableVersion ?? ManageStrapCopy.dash),
            _Line(
              ManageStrapCopy.offerLine(
                firmware,
                withTime: state == ManageStrapState.updateAvailable,
              ),
            ),
            Column(children: needs),
          ],
        ),
        if (state == ManageStrapState.updateAvailable) ...[
          TdButton(
            label: ManageStrapCopy.updateNow,
            icon: TdIcons.download,
            onPressed: controller.installUpdate,
          ),
          TdButton(
            label: ManageStrapCopy.later,
            kind: ButtonKind.secondary,
            onPressed: controller.dismissUpdate,
          ),
        ] else
          const TdButton(
            label: ManageStrapCopy.updateNow,
            icon: TdIcons.download,
            kind: ButtonKind.secondary,
            disabled: true,
          ),
      ],
      ManageStrapState.firmwareChecking => [
        _Card(
          children: [
            _Head(
              caption: ManageStrapCopy.firmwareCaps,
              version: firmware?.installedVersion,
            ),
            const _Title(ManageStrapCopy.checkingTitle, size: TdSize.fsTitle),
            const _Dots(good: 3, rest: DotKind.empty),
            const TdSkeleton(
              width: double.infinity,
              height: 10,
              radius: TdSize.rPill,
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: TdSkeleton(width: 200, height: 10, radius: TdSize.rPill),
            ),
            Column(children: needs),
          ],
        ),
      ],
      ManageStrapState.installing => [
        _Card(
          children: [
            _Head(
              caption: ManageStrapCopy.installingCaps,
              version: firmware?.availableVersion,
            ),
            _Big('${controller.installPct ?? 0}%', size: TdSize.fsDisplaySm),
            _Dots(
              good: (controller.installPct ?? 0) ~/ 10,
              rest: DotKind.empty,
            ),
            Column(
              children: [
                _Step(
                  icon: TdIcons.check,
                  accent: true,
                  label: ManageStrapCopy.stepDownload,
                  value: ManageStrapCopy.size(firmware?.downloadBytes) ?? '',
                ),
                _Step(
                  icon: TdIcons.loader,
                  label: ManageStrapCopy.stepInstall,
                  value: '${controller.installPct ?? 0}%',
                  current: true,
                ),
                const _Step(
                  icon: TdIcons.circle,
                  label: ManageStrapCopy.stepRestart,
                  value: ManageStrapCopy.next,
                  pending: true,
                ),
              ],
            ),
          ],
        ),
      ],
      ManageStrapState.done => [
        _Card(
          children: [
            _Head(
              caption: ManageStrapCopy.updatedCaps,
              version: firmware?.installedVersion,
            ),
            const _DoneTile(),
            _Big(firmware?.installedVersion ?? ManageStrapCopy.dash),
            if (firmware?.releaseNote != null) _Line(firmware!.releaseNote!),
          ],
        ),
      ],
      ManageStrapState.failed => [
        _Card(
          children: [
            _Head(
              caption: ManageStrapCopy.firmwareCaps,
              version: firmware?.installedVersion,
            ),
            _Title(
              ManageStrapCopy.stillOn(firmware?.installedVersion),
              size: TdSize.fsHand,
            ),
            _Dots(good: (firmware?.installPct ?? 0) ~/ 10, rest: DotKind.low),
            const _Line(ManageStrapCopy.strapWorksAsBefore),
          ],
        ),
        TdButton(
          label: ManageStrapCopy.tryAgain,
          icon: TdIcons.refreshCw,
          onPressed: controller.retryInstall,
        ),
        TdButton(
          label: ManageStrapCopy.later,
          kind: ButtonKind.secondary,
          onPressed: controller.dismissUpdate,
        ),
      ],
      _ => [
        _Card(
          children: [
            _Head(
              caption: ManageStrapCopy.firmwareCaps,
              version: firmware?.installedVersion,
            ),
            const _Title(ManageStrapCopy.checkPaused, size: TdSize.fsHand),
            if (firmware?.lastCheckedAt != null)
              _Line(ManageStrapCopy.lastChecked(since)),
            Column(children: needs),
          ],
        ),
        const TdButton(
          label: ManageStrapCopy.checkNow,
          icon: TdIcons.refreshCw,
          kind: ButtonKind.secondary,
          disabled: true,
        ),
      ],
    };
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final ManageStrapController controller;
  final ManageStrapState state;

  String? _right() {
    final synced = controller.lastSyncAt.value;
    final since = synced == null ? null : controller.now.difference(synced);
    return switch (state) {
      ManageStrapState.installing => ManageStrapCopy.dontCloseApp,
      ManageStrapState.done => ManageStrapCopy.restartedJustNow,
      ManageStrapState.chargeFirst => ManageStrapCopy.batteryLine(
        controller.level,
      ),
      ManageStrapState.strapAway =>
        since == null ? null : ManageStrapCopy.seenAgo(since),
      _ => since == null ? null : ManageStrapCopy.syncedAgo(since),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final connected = controller.strapConnected;
    final named = (controller.strapName.value ?? '').trim().isNotEmpty;
    final right = _right();
    return TdCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      color: colors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ManageStrapCopy.yourStrap,
            style: _sans(
              size: TdSize.fsTiny,
              weight: TdWeight.fwBold,
              color: colors.mut,
              height: 11 / TdSize.fsTiny,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              controller.heroName,
              maxLines: 1,
              style: _sans(
                size: TdSize.fsNum44,
                weight: TdWeight.fwBold,
                color: connected ? colors.bg : colors.mut,
                height: 1,
                letterSpacing: -1.8,
              ),
            ),
          ),
          if (named && controller.heroId.isNotEmpty)
            Text(
              controller.heroId,
              style: _sans(
                size: TdSize.fsHand,
                weight: TdWeight.fwBold,
                color: colors.mut,
                height: 1.2,
                letterSpacing: -0.5,
              ),
            ),
          const SizedBox(height: TdSize.sp12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TdPill(
                label: connected
                    ? ManageStrapCopy.connected
                    : ManageStrapCopy.notConnected,
                tone: connected ? PillTone.accent : PillTone.well,
              ),
              if (right != null)
                Text(
                  right,
                  style: _sans(
                    size: TdSize.fsCaption,
                    weight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.controller});

  final ManageStrapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final mac = controller.strapMac.value ?? '';
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp4,
      ),
      child: Column(
        children: [
          _DetailRow(
            height: 44,
            icon: TdIcons.tag,
            label: ManageStrapCopy.name,
            value: ManageStrapCopy.nameWithId(
              controller.strapName.value,
              controller.heroId,
            ),
            valueSize: TdSize.fsLabel,
            trailing: Icon(TdIcons.pencil, size: 14, color: colors.acx),
            onTap: controller.openRename,
          ),
          _DetailRow(
            height: 44,
            last: releaseHiddenControls,
            icon: TdIcons.bluetooth,
            label: ManageStrapCopy.address,
            value: mac,
            valueSize: TdSize.fsSm,
            trailing: Icon(TdIcons.copy, size: 14, color: colors.acx),
            onTap: mac.isEmpty
                ? null
                : () => Clipboard.setData(ClipboardData(text: mac)),
          ),
          if (!releaseHiddenControls)
            _DetailRow(
              height: 51,
              icon: TdIcons.cpu,
              label: ManageStrapCopy.firmwareRow,
              value:
                  controller.firmware.value?.installedVersion ??
                  ManageStrapCopy.dash,
              valueSize: TdSize.fsLabel,
              last: true,
              trailing: TdPill(
                label: ManageStrapCopy.check,
                tone: PillTone.well,
                onTap: controller.checkFirmware,
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.height,
    required this.icon,
    required this.label,
    required this.value,
    required this.valueSize,
    required this.trailing,
    this.onTap,
    this.last = false,
  });

  final double height;
  final IconData icon;
  final String label;
  final String value;
  final double valueSize;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: colors.line)),
        ),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: 20, color: colors.acx),
            Text(
              label,
              style: _sans(
                size: TdSize.fsBodyLg,
                weight: TdWeight.fwMedium,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: _sans(
                  size: valueSize,
                  weight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / valueSize,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller});

  final ManageStrapController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdButton(
            label: ManageStrapCopy.pairAnother,
            icon: TdIcons.plus,
            kind: ButtonKind.secondary,
            height: 46,
            onPressed: controller.startPair,
          ),
        ),
        Expanded(
          child: TdButton(
            label: ManageStrapCopy.forget,
            icon: TdIcons.trash2,
            kind: ButtonKind.secondary,
            height: 46,
            onPressed: controller.openForget,
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: children,
      ),
    );
  }
}

/// The firmware card's top line: a caption, then a pill or the version.
class _Head extends StatelessWidget {
  const _Head({required this.caption, this.pill, this.version});

  final String caption;
  final String? pill;
  final String? version;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          caption,
          style: _sans(
            size: TdSize.fsCaption,
            weight: TdWeight.fwMedium,
            color: colors.mut,
            height: 14 / TdSize.fsCaption,
            letterSpacing: TdSize.lsCaps,
          ),
        ),
        if (pill != null) TdPill(label: pill!),
        if (version != null)
          Text(
            version!,
            style: _sans(
              size: TdSize.fsCaption,
              weight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
      ],
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.text, {this.size = TdSize.fsNum44});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: _sans(
        size: size,
        weight: TdWeight.fwBold,
        color: context.td.ink,
        height: 1,
        letterSpacing: -1.5,
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, {required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: _sans(
        size: size,
        weight: TdWeight.fwBold,
        color: context.td.ink,
        height: 1.1,
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: _sans(
        size: TdSize.fsSm,
        weight: TdWeight.fwRegular,
        color: context.td.mut,
        height: 15 / TdSize.fsSm,
      ),
    );
  }
}

class _DoneTile extends StatelessWidget {
  const _DoneTile();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.ac,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Icon(TdIcons.check, size: 24, color: colors.onac),
      ),
    );
  }
}

/// Ten dots: [good] filled, one pending, the rest drawn as [rest].
class _Dots extends StatelessWidget {
  const _Dots({required this.good, required this.rest});

  final int good;
  final DotKind rest;

  @override
  Widget build(BuildContext context) {
    final filled = good.clamp(0, 10);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 10; i++)
          TdDot(
            kind: i < filled
                ? DotKind.good
                : (i == filled ? DotKind.pending : rest),
          ),
      ],
    );
  }
}

/// One line of the update's requirements, ruled underneath.
class _Need extends StatelessWidget {
  const _Need({
    required this.icon,
    required this.label,
    required this.value,
    required this.bad,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool bad;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 31,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(icon, size: 16, color: bad ? colors.acx : colors.mut),
          Text(
            label,
            style: _sans(
              size: TdSize.fsLabel,
              weight: TdWeight.fwMedium,
              color: colors.ink,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: _sans(
                size: TdSize.fsLabel,
                weight: bad ? TdWeight.fwBold : TdWeight.fwRegular,
                color: bad ? colors.acx : colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One step of the install: done (accent tick), current (bold) or pending.
class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.label,
    required this.value,
    this.accent = false,
    this.current = false,
    this.pending = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool accent;
  final bool current;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 31,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(
            icon,
            size: 16,
            color: accent ? colors.acx : (pending ? colors.dim : colors.ink),
          ),
          Text(
            label,
            style: _sans(
              size: TdSize.fsLabel,
              weight: current ? TdWeight.fwBold : TdWeight.fwMedium,
              color: pending ? colors.dim : colors.ink,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: _sans(
                size: TdSize.fsLabel,
                weight: current ? TdWeight.fwBold : TdWeight.fwRegular,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The card shared by the three sheets.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.constraints, required this.child});

  final BoxConstraints constraints;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: constraints,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp12,
        TdSize.sp20,
        TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
        ),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

class _SheetHead extends StatelessWidget {
  const _SheetHead({required this.title, this.onClose});

  final String title;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: onClose == null ? 24 : 30),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: _sans(
                size: TdSize.fsValue,
                weight: TdWeight.fwBold,
                color: context.td.ink,
                height: 24 / TdSize.fsValue,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (onClose != null)
            TdIconButton(
              icon: TdIcons.x,
              kind: IconButtonKind.well,
              size: 30,
              iconSize: 15,
              label: ManageStrapCopy.close,
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

class _RenameSheet extends StatelessWidget {
  const _RenameSheet({required this.controller, required this.state});

  final ManageStrapController controller;
  final ManageStrapState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final saving = state == ManageStrapState.renameSaving;
    final failed = state == ManageStrapState.renameFailed;
    return _SheetFrame(
      constraints: BoxConstraints(minHeight: failed ? 300 : 290),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const Center(child: TdGrabHandle()),
            _SheetHead(
              title: ManageStrapCopy.renameTitle,
              onClose: saving ? null : controller.cancelRename,
            ),
            _RenameField(
              controller: controller,
              saving: saving,
              failed: failed,
            ),
            if (failed)
              Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(TdIcons.triangleAlert, size: 14, color: colors.acx),
                  Expanded(
                    child: Text(
                      ManageStrapCopy.renameFailedLine,
                      style: _sans(
                        size: TdSize.fsSm,
                        weight: TdWeight.fwBold,
                        color: colors.acx,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ),
                ],
              )
            else
              _Line(
                saving
                    ? ManageStrapCopy.renameSavingHint
                    : ManageStrapCopy.renameHint,
              ),
            Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdButton(
                    label: ManageStrapCopy.cancel,
                    kind: ButtonKind.secondary,
                    disabled: saving,
                    onPressed: controller.cancelRename,
                  ),
                ),
                Expanded(
                  child: saving
                      ? const Opacity(
                          opacity: 0.55,
                          child: TdButton(
                            label: ManageStrapCopy.saving,
                            icon: TdIcons.loader,
                          ),
                        )
                      : failed
                      ? TdButton(
                          label: ManageStrapCopy.retry,
                          icon: TdIcons.refreshCw,
                          onPressed: controller.retryRename,
                        )
                      : Obx(
                          () => TdButton(
                            label: ManageStrapCopy.save,
                            icon: TdIcons.check,
                            disabled: controller.renameDraft.value
                                .trim()
                                .isEmpty,
                            onPressed: controller.saveRename,
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RenameField extends StatefulWidget {
  const _RenameField({
    required this.controller,
    required this.saving,
    required this.failed,
  });

  final ManageStrapController controller;
  final bool saving;
  final bool failed;

  @override
  State<_RenameField> createState() => _RenameFieldState();
}

class _RenameFieldState extends State<_RenameField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.renameDraft.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = _sans(
      size: TdSize.fsValue,
      weight: TdWeight.fwBold,
      color: widget.saving ? colors.mut : colors.ink,
      height: 24 / TdSize.fsValue,
    );
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp16),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
        border: widget.failed
            ? Border.all(color: colors.acx, width: 1.5)
            : null,
      ),
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Expanded(
            child: EditableText(
              controller: _text,
              focusNode: _focus,
              autofocus: !widget.saving,
              readOnly: widget.saving,
              showCursor: !widget.saving,
              maxLines: 1,
              style: style,
              cursorColor: colors.acx,
              cursorWidth: 2,
              cursorRadius: Radius.zero,
              backgroundCursorColor: colors.dim,
              selectionColor: colors.ac.withValues(alpha: 0.3),
              inputFormatters: [
                LengthLimitingTextInputFormatter(
                  ManageStrapController.renameMaxLength,
                ),
              ],
              onChanged: widget.controller.updateRenameDraft,
            ),
          ),
          Obx(
            () => Text(
              ManageStrapCopy.counter(
                widget.controller.renameDraft.value.length,
              ),
              style: _sans(
                size: TdSize.fsCaption,
                weight: TdWeight.fwRegular,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ForgetSheet extends StatelessWidget {
  const _ForgetSheet({required this.controller});

  final ManageStrapController controller;

  @override
  Widget build(BuildContext context) =>
      TdSheetContent(open: () => controller.forgetOpen.value, builder: _sheet);

  Widget _sheet(BuildContext context) {
    final colors = context.td;
    Widget row(IconData icon, String label, {bool ruled = true}) => Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        border: ruled ? Border(top: BorderSide(color: colors.line)) : null,
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 20, color: colors.acx),
          Expanded(
            child: Text(
              label,
              style: _sans(
                size: TdSize.fsBodyLg,
                weight: TdWeight.fwMedium,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
          ),
        ],
      ),
    );
    final busy = controller.forgetting.value;
    final failed = controller.forgetFailed.value;
    return _SheetFrame(
      constraints: BoxConstraints(minHeight: failed ? 356 : 330),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const Center(child: TdGrabHandle()),
            _SheetHead(
              title: ManageStrapCopy.forgetTitle,
              onClose: controller.cancelForget,
            ),
            Column(
              children: [
                row(TdIcons.keyRound, ManageStrapCopy.keyLeaves, ruled: false),
                row(TdIcons.heartPulse, ManageStrapCopy.healthStays),
                row(TdIcons.link, ManageStrapCopy.zeppStays),
              ],
            ),
            if (failed) const _Line(ManageStrapCopy.forgetFailed),
            Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdButton(
                    label: ManageStrapCopy.cancel,
                    kind: ButtonKind.secondary,
                    onPressed: controller.cancelForget,
                  ),
                ),
                Expanded(
                  child: TdButton(
                    label: busy
                        ? ManageStrapCopy.forgetting
                        : ManageStrapCopy.forget,
                    icon: busy ? TdIcons.loader : TdIcons.trash2,
                    onPressed: busy ? null : controller.confirmForget,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PairSheet extends StatelessWidget {
  const _PairSheet({required this.controller});

  final ManageStrapController controller;

  @override
  Widget build(BuildContext context) {
    return TdSheetContent(
      open: () => controller.pairOpen.value,
      builder: _sheet,
    );
  }

  Widget _sheet(BuildContext context) {
    final colors = context.td;
    final found = controller.candidates.toList();
    final id = controller.heroId;
    final scanning = controller.scanning.value;
    final error = controller.scanError.value;
    final pairing = controller.pairingId.value;
    final status = controller.pairFailed.value
        ? ManageStrapCopy.pairFailed
        : error != null
        ? ManageStrapCopy.scanFailed(error)
        : scanning
        ? ManageStrapCopy.lookingNearby
        : found.isEmpty
        ? ManageStrapCopy.noStraps
        : ManageStrapCopy.scanDone;
    return _SheetFrame(
      constraints: BoxConstraints.tightFor(
        height: 460 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const Center(child: TdGrabHandle()),
          _SheetHead(
            title: ManageStrapCopy.pairTitle,
            onClose: controller.stopPair,
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.search, size: 16, color: colors.acx),
              Expanded(
                child: Text(
                  status,
                  style: _sans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ),
              if (scanning)
                const Row(
                  spacing: TdSize.sp4,
                  children: [
                    TdDot(kind: DotKind.good, size: 8),
                    TdDot(kind: DotKind.good, size: 8),
                    TdDot(kind: DotKind.pending, size: 8),
                  ],
                ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  for (final candidate in found)
                    _Found(
                      controller: controller,
                      candidate: candidate,
                      pairing: pairing,
                    ),
                  if (id.isNotEmpty)
                    Row(
                      spacing: TdSize.sp6,
                      children: [
                        Icon(TdIcons.info, size: 14, color: colors.acx),
                        Expanded(child: _Line(ManageStrapCopy.replaces(id))),
                      ],
                    ),
                ],
              ),
            ),
          ),
          TdButton(
            label: scanning
                ? ManageStrapCopy.stopScanning
                : ManageStrapCopy.scanAgain,
            kind: ButtonKind.secondary,
            onPressed: scanning ? controller.stopPair : controller.scanAgain,
          ),
        ],
      ),
    );
  }
}

class _Found extends StatelessWidget {
  const _Found({
    required this.controller,
    required this.candidate,
    required this.pairing,
  });

  final ManageStrapController controller;
  final PairCandidate candidate;

  /// The id of the strap being paired, if any.
  final String? pairing;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp12,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.r15),
            ),
            child: Icon(TdIcons.watch, size: 22, color: colors.acx),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  candidate.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    size: TdSize.fsBody,
                    weight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  ManageStrapCopy.signal(
                    near: candidate.near,
                    rssi: candidate.rssi,
                  ),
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
          TdPill(
            label: pairing == candidate.id
                ? ManageStrapCopy.pairing
                : ManageStrapCopy.pair,
            tone: PillTone.ink,
            size: PillSize.action,
            onTap: pairing == null
                ? () => controller.pairWith(candidate)
                : null,
          ),
        ],
      ),
    );
  }
}
