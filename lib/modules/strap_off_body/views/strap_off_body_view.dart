// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/strap_off_body/controllers/strap_off_body_controller.dart';
import 'package:heliolytics/modules/strap_off_body/views/strap_off_body_copy.dart';
import 'package:heliolytics/modules/strap_wear/views/on_resume.dart';

/// Strap › Off-body reminder: whether the strap buzzes when it leaves the
/// wrist, and whether the phone shows its own note.
class StrapOffBodyView extends GetView<StrapOffBodyController> {
  const StrapOffBodyView({super.key});

  static const Set<StrapOffBodyPageState> _offTone = {
    StrapOffBodyPageState.phoneNoteBlocked,
    StrapOffBodyPageState.strapOffline,
  };

  @override
  Widget build(BuildContext context) =>
      OnResume(onResume: () => unawaited(controller.load()), child: _page());

  Widget _page() {
    return Obx(() {
      final state = controller.state;
      final togglesOn = controller.buzz ?? true;
      final read = controller.reminder.value != null;
      final failed = controller.status.value == LoadStatus.failed;
      final connecting = controller.connecting.value;
      return DayTone(
        state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  const StrapHeader(title: StrapOffBodyCopy.title),
                  if (state == StrapOffBodyPageState.strapOffline)
                    TdBanner(
                      icon: TdIcons.bluetoothOff,
                      title: StrapOffBodyCopy.disconnectedTitle,
                      subtitle: StrapOffBodyCopy.reminderNeedsStrap,
                      actionLabel: connecting
                          ? StrapOffBodyCopy.connecting
                          : StrapOffBodyCopy.connect,
                      onAction: connecting
                          ? null
                          : () => unawaited(controller.connect()),
                      size: TdBannerSize.problem,
                    ),
                  if (controller.strapBusy)
                    TdBanner(
                      icon: TdIcons.bluetooth,
                      title: StrapOffBodyCopy.busyTitle,
                      subtitle: StrapOffBodyCopy.busySub,
                      actionLabel: StrapOffBodyCopy.retry,
                      onAction: () => unawaited(controller.load()),
                      size: TdBannerSize.problem,
                    ),
                  if (state == StrapOffBodyPageState.phoneNoteBlocked)
                    TdBanner(
                      icon: TdIcons.bellOff,
                      title: StrapOffBodyCopy.blockedTitle,
                      subtitle: StrapOffBodyCopy.allowSub,
                      actionLabel: StrapOffBodyCopy.allow,
                      onAction: () =>
                          unawaited(controller.allowNotifications()),
                      size: TdBannerSize.problem,
                    ),
                  if (!read && failed)
                    TdLoadFailed(
                      caption: StrapOffBodyCopy.failedCaption,
                      title: StrapOffBodyCopy.failedTitle,
                      message: StrapOffBodyCopy.failedMessage,
                      tryAgainLabel: StrapOffBodyCopy.retry,
                      onTryAgain: () => unawaited(controller.load()),
                    )
                  else if (!read)
                    const TdSkeleton(
                      width: double.infinity,
                      height: 160,
                      radius: TdSize.rLg,
                    )
                  else ...[
                    _Hero(controller: controller, state: state),
                    const _HowCard(),
                    _SettingsCard(
                      controller: controller,
                      state: state,
                      togglesOn: togglesOn,
                    ),
                    Builder(
                      builder: (context) => Text(
                        _footer(state),
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsXs,
                          fontWeight: TdWeight.fwRegular,
                          color: context.td.mut,
                          height: 13 / TdSize.fsXs,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                ],
              ),
            ),
            if (controller.saved.value && (controller.buzz ?? true))
              Positioned(
                left: TdSize.sp16 + TdSize.sp20,
                right: TdSize.sp16 + TdSize.sp20,
                bottom: 24,
                child: TdTap(
                  onTap: controller.dismissSaved,
                  child: const SizedBox(
                    height: 46,
                    child: TdToast(
                      icon: TdIcons.check,
                      label: StrapOffBodyCopy.reminderOn,
                      size: TdToastSize.card,
                    ),
                  ),
                ),
              ),
            if (controller.saved.value && !(controller.buzz ?? true))
              Positioned(
                left: TdSize.sp16 + TdSize.sp20,
                right: TdSize.sp16 + TdSize.sp20,
                bottom: 24,
                child: TdTap(
                  onTap: controller.dismissSaved,
                  child: const SizedBox(
                    height: 46,
                    child: TdToast(
                      icon: TdIcons.check,
                      label: StrapOffBodyCopy.reminderOff,
                      size: TdToastSize.card,
                    ),
                  ),
                ),
              ),
            if (controller.saveFailed.value)
              Positioned(
                left: TdSize.sp16 + TdSize.sp20,
                right: TdSize.sp16 + TdSize.sp20,
                bottom: 24,
                child: TdTap(
                  onTap: controller.dismissSaved,
                  child: const SizedBox(
                    height: 46,
                    child: TdToast(
                      icon: TdIcons.triangleAlert,
                      label: StrapOffBodyCopy.couldNotChange,
                      size: TdToastSize.card,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  String _footer(StrapOffBodyPageState state) => switch (state) {
    StrapOffBodyPageState.off => StrapOffBodyCopy.wontBuzz,
    StrapOffBodyPageState.strapOffline => StrapOffBodyCopy.connectToChange,
    StrapOffBodyPageState.phoneNoteBlocked => StrapOffBodyCopy.stillBuzzes,
    _ => StrapOffBodyCopy.notWhileCharging,
  };
}

/// The hero: On or Off with its status chip.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final StrapOffBodyController controller;
  final StrapOffBodyPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final off = state == StrapOffBodyPageState.off;
    final offline = state == StrapOffBodyPageState.strapOffline;
    final saving = controller.saving.value;
    final (String chip, IconData chipIcon, PillTone chipTone) = switch (state) {
      StrapOffBodyPageState.off => (
        StrapOffBodyCopy.notWatching,
        TdIcons.watch,
        PillTone.well,
      ),
      StrapOffBodyPageState.strapOffline => (
        StrapOffBodyCopy.lastRead,
        TdIcons.watch,
        PillTone.well,
      ),
      _ when saving => (
        StrapOffBodyCopy.savingChip,
        TdIcons.loader,
        PillTone.accent,
      ),
      _ => (
        StrapOffBodyCopy.onWristChip(controller.onWristTime),
        TdIcons.watch,
        PillTone.accent,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 96,
          child: Text(
            off ? StrapOffBodyCopy.offHero : StrapOffBodyCopy.onHero,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHero,
              fontWeight: TdWeight.fwBold,
              color: off || offline ? colors.dim : colors.ink,
              height: 96 / TdSize.fsHero,
            ),
          ),
        ),
        TdPill(
          label: chip,
          icon: chipIcon,
          tone: chipTone,
          labelColor: chipTone == PillTone.well ? colors.mut : null,
        ),
      ],
    );
  }
}

/// The three steps when it happens.
class _HowCard extends StatelessWidget {
  const _HowCard();

  static const _steps = [
    (TdIcons.watch, StrapOffBodyCopy.stepWatch, '1'),
    (TdIcons.vibrate, StrapOffBodyCopy.stepBuzz, '2'),
    (TdIcons.smartphone, StrapOffBodyCopy.stepPhone, '3'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Text(
            StrapOffBodyCopy.howItWorks,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          for (final (icon, label, number) in _steps)
            Row(
              spacing: TdSize.sp12,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Icon(icon, size: 17, color: colors.acx),
                ),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.ink,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                ),
                Text(
                  number,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwBold,
                    color: colors.dim,
                    height: 17 / TdSize.fsSm,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The buzz and phone note switches.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.controller,
    required this.state,
    required this.togglesOn,
  });

  final StrapOffBodyController controller;
  final StrapOffBodyPageState state;
  final bool togglesOn;

  @override
  Widget build(BuildContext context) {
    final offline = state == StrapOffBodyPageState.strapOffline;
    final busy = controller.saving.value;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp6,
        TdSize.sp20,
        TdSize.sp6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row(
            icon: TdIcons.vibrate,
            title: StrapOffBodyCopy.buzzTitle,
            // A busy strap gave no answer, which says nothing about support.
            sub: controller.strapSwitchReported || controller.strapBusy
                ? StrapOffBodyCopy.buzzSub
                : StrapOffBodyCopy.buzzUnsupported,
            showToggle: true,
            value: controller.strapSwitchReported
                ? controller.buzz ?? togglesOn
                : false,
            onChanged: offline || busy || !controller.strapSwitchReported
                ? null
                : (value) => unawaited(controller.setBuzz(value)),
          ),
          _Row(
            icon: TdIcons.smartphone,
            title: StrapOffBodyCopy.noteTitle,
            sub: StrapOffBodyCopy.noteSub,
            showToggle: true,
            value: controller.phoneNote == null
                ? togglesOn
                : controller.shownPhoneNote,
            onChanged: offline || busy
                ? null
                : (value) => unawaited(controller.setPhoneNote(value)),
          ),
        ],
      ),
    );
  }
}

/// One switch row: icon, two lines and the toggle.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.sub,
    required this.showToggle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool showToggle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 20, color: colors.acx),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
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
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          if (showToggle)
            TdToggle(label: title, value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
