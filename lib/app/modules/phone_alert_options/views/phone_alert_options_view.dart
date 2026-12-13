// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_options_copy.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_toast.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_header.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Strap › Phone alert options: quiet hours, the calls switch and the entries
/// to Call buzz and Buzz patterns.
class PhoneAlertOptionsView extends GetView<PhoneAlertOptionsController> {
  const PhoneAlertOptionsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final off =
          state == PhoneAlertPageState.failed ||
          state == PhoneAlertPageState.quietWindowInvalid ||
          state == PhoneAlertPageState.offline ||
          state == PhoneAlertPageState.saveFailed ||
          state == PhoneAlertPageState.buzzFailed ||
          state == PhoneAlertPageState.phoneAccessBlocked;
      final tone = off ? TdDayState.off : TdDayState.on;
      return DayTone(
        state: tone,
        child: Stack(
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  PhoneAlertHeader(
                    title: PhoneAlertOptionsCopy.alertOptions,
                    actionIcon: TdIcons.bell,
                    onAction: () => Get.toNamed<void>(Routes.callBuzz),
                  ),
                  if (state == PhoneAlertPageState.phoneAccessBlocked)
                    TdBanner(
                      icon: TdIcons.phoneOff,
                      title: PhoneAlertOptionsCopy.phoneAccessBlocked,
                      subtitle: PhoneAlertOptionsCopy.androidWontAskAgain,
                      actionLabel: PhoneAlertOptionsCopy.openSettings,
                      onAction: controller.openSettings,
                    ),
                  if (state == PhoneAlertPageState.offline)
                    const TdBanner(
                      icon: TdIcons.wifiOff,
                      title: PhoneAlertOptionsCopy.offlineTitle,
                      subtitle: PhoneAlertOptionsCopy.offlineLine,
                    ),
                  if (state == PhoneAlertPageState.loading)
                    const _Loading()
                  else if (state == PhoneAlertPageState.failed)
                    _Failed(controller: controller)
                  else ...[
                    _Hero(controller: controller, state: state),
                    _QuietCard(controller: controller, state: state),
                    Opacity(
                      opacity: controller.quietOn.value ? 1 : 0.45,
                      child: _CallsCard(controller: controller),
                    ),
                    _FinePrint(controller: controller, state: state),
                    const Spacer(),
                    _SaveButton(controller: controller, state: state),
                  ],
                ],
              ),
            ),
            if (state == PhoneAlertPageState.saved ||
                state == PhoneAlertPageState.saveFailed ||
                state == PhoneAlertPageState.buzzFailed)
              Positioned(
                left: TdSize.sp20,
                right: TdSize.sp20,
                bottom: 78,
                child: _toast(state),
              ),
          ],
        ),
      );
    });
  }

  Widget _toast(PhoneAlertPageState state) {
    return switch (state) {
      PhoneAlertPageState.saved => const PhoneAlertToast(
        icon: TdIcons.check,
        label: PhoneAlertOptionsCopy.savedToast,
      ),
      PhoneAlertPageState.saveFailed => const PhoneAlertToast(
        icon: TdIcons.triangleAlert,
        label: PhoneAlertOptionsCopy.couldNotSaveToast,
      ),
      PhoneAlertPageState.buzzFailed => const PhoneAlertToast(
        icon: TdIcons.triangleAlert,
        label: PhoneAlertOptionsCopy.buzzDidNotPlayToast,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final PhoneAlertOptionsController controller;
  final PhoneAlertPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final on = controller.quietOn.value;
    final valid = !controller.sameStartAndEnd;
    final minutes = on && valid ? controller.quietMinutes : 0;
    final chipLabel = on && valid
        ? PhoneAlertOptionsCopy.quiet
        : (on
              ? PhoneAlertOptionsCopy.noQuietTime
              : PhoneAlertOptionsCopy.buzzAnyTime);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: TdSize.fsDisplaySm,
          child: Text(
            on && valid
                ? PhoneAlertOptionsCopy.quietLength(minutes)
                : (on
                      ? PhoneAlertOptionsCopy.quietLength(0)
                      : PhoneAlertOptionsCopy.off),
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsDisplaySm,
              fontWeight: TdWeight.fwBold,
              color: on && valid ? colors.ink : colors.dim,
              height: 1,
            ),
          ),
        ),
        Row(
          spacing: TdSize.sp10,
          children: [
            TdPill(
              label: chipLabel,
              icon: TdIcons.moon,
              tone: on && valid ? PillTone.accent : PillTone.well,
              labelColor: on && valid ? null : colors.mut,
            ),
            if (on && valid)
              Expanded(
                child: Text(
                  PhoneAlertOptionsCopy.windowLabel(
                    controller.quietFrom.value,
                    controller.quietTo.value,
                  ),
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
              ),
          ],
        ),
      ],
    );
  }
}

class _QuietCard extends StatelessWidget {
  const _QuietCard({required this.controller, required this.state});

  final PhoneAlertOptionsController controller;
  final PhoneAlertPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final on = controller.quietOn.value;
    final invalid = state == PhoneAlertPageState.quietWindowInvalid;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp16,
        TdSize.sp20,
        TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp14,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.moon, size: 18, color: colors.acx),
              Text(
                PhoneAlertOptionsCopy.quietHours,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
              const Spacer(),
              TdToggle(value: on, onChanged: controller.setQuietOn),
            ],
          ),
          Opacity(
            opacity: on ? 1 : 0.5,
            child: _DayDots(controller: controller),
          ),
          Row(
            spacing: TdSize.sp10,
            children: [
              Expanded(
                child: _TimeBox(
                  caption: PhoneAlertOptionsCopy.from,
                  value: controller.quietFrom.value,
                  dimmed: !on,
                  onTap: () => _pickTime(context, isFrom: true),
                ),
              ),
              Expanded(
                child: _TimeBox(
                  caption: PhoneAlertOptionsCopy.to,
                  value: controller.quietTo.value,
                  dimmed: !on,
                  onTap: () => _pickTime(context, isFrom: false),
                ),
              ),
            ],
          ),
          if (invalid)
            Row(
              spacing: TdSize.sp8,
              children: [
                Icon(TdIcons.triangleAlert, size: 16, color: colors.acx),
                Expanded(
                  child: Text(
                    PhoneAlertOptionsCopy.pickDifferentStartAndEnd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.acx,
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

  Future<void> _pickTime(BuildContext context, {required bool isFrom}) async {
    final current = isFrom
        ? controller.quietFrom.value
        : controller.quietTo.value;
    final minutes = PhoneAlertOptionsController.minutesOf(current) ?? 0;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null) return;
    final hhmm =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    if (isFrom) {
      controller.setQuietFrom(hhmm);
    } else {
      controller.setQuietTo(hhmm);
    }
  }
}

class _DayDots extends StatelessWidget {
  const _DayDots({required this.controller});

  final PhoneAlertOptionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dots = controller.quietHourDots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var hour = 0; hour < 24; hour++)
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dots[hour] ? colors.dl : colors.dg,
                  border:
                      hour == 23 &&
                          controller.quietOn.value &&
                          dots[23] == false
                      ? Border.all(color: colors.dg, width: 1)
                      : null,
                ),
              ),
          ],
        ),
        Row(
          children: [
            _scale(PhoneAlertOptionsCopy.hourScale0, colors),
            _scale(PhoneAlertOptionsCopy.hourScale6, colors),
            _scale(PhoneAlertOptionsCopy.hourScale12, colors),
            _scale(PhoneAlertOptionsCopy.hourScale18, colors),
            const Spacer(),
            _scale(PhoneAlertOptionsCopy.hourScale24, colors),
          ],
        ),
      ],
    );
  }

  Widget _scale(String label, TdColors colors) => Text(
    label,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      color: colors.mut,
      height: 13 / TdSize.fsXs,
    ),
  );
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.caption,
    required this.value,
    required this.dimmed,
    required this.onTap,
  });

  final String caption;
  final String value;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp14,
          TdSize.sp10,
          TdSize.sp14,
          TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
            Text(
              caption,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                height: 13 / TdSize.fsXs,
              ),
            ),
            Text(
              value.isEmpty ? '--:--' : value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontHand,
                fontSize: TdSize.fsHand,
                fontWeight: TdWeight.fwBold,
                color: dimmed ? colors.dim : colors.ink,
                height: 31 / TdSize.fsHand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallsCard extends StatelessWidget {
  const _CallsCard({required this.controller});

  final PhoneAlertOptionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final callsToo = controller.callsToo.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp6,
        TdSize.sp20,
        TdSize.sp6,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: SizedBox(
        height: 59,
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(TdIcons.phone, size: 20, color: colors.acx),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp2,
                children: [
                  Text(
                    PhoneAlertOptionsCopy.callsToo,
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
                    callsToo
                        ? PhoneAlertOptionsCopy.callsStaySilentToo
                        : PhoneAlertOptionsCopy.callsStillBuzz,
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
            TdToggle(value: callsToo, onChanged: controller.setCallsToo),
          ],
        ),
      ),
    );
  }
}

class _FinePrint extends StatelessWidget {
  const _FinePrint({required this.controller, required this.state});

  final PhoneAlertOptionsController controller;
  final PhoneAlertPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final String text;
    if (!controller.quietOn.value) {
      text = PhoneAlertOptionsCopy.followsDoNotDisturb;
    } else if (controller.sameStartAndEnd) {
      text = PhoneAlertOptionsCopy.callsStillBuzzLine;
    } else if (controller.callsToo.value) {
      text = PhoneAlertOptionsCopy.callsSilentLine(
        controller.quietFrom.value,
        controller.quietTo.value,
      );
    } else {
      text = PhoneAlertOptionsCopy.followsDoNotDisturb;
    }
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: colors.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.controller, required this.state});

  final PhoneAlertOptionsController controller;
  final PhoneAlertPageState state;

  @override
  Widget build(BuildContext context) {
    final invalid = state == PhoneAlertPageState.quietWindowInvalid;
    final offline = state == PhoneAlertPageState.offline;
    final failed = state == PhoneAlertPageState.saveFailed;
    final label = offline
        ? PhoneAlertOptionsCopy.saveOnPhone
        : (failed
              ? PhoneAlertOptionsCopy.retrySave
              : PhoneAlertOptionsCopy.save);
    final icon = offline
        ? TdIcons.smartphone
        : (failed ? TdIcons.refreshCw : TdIcons.check);
    if (invalid) {
      return Opacity(
        opacity: 0.5,
        child: TdButton(
          label: label,
          icon: icon,
          disabled: true,
          onPressed: null,
        ),
      );
    }
    final button = TdButton(
      label: label,
      icon: icon,
      onPressed: controller.saving.value ? null : controller.save,
    );
    if (!controller.quietOn.value && !offline) {
      return Opacity(opacity: 0.5, child: button);
    }
    return button;
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.controller});

  final PhoneAlertOptionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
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
              child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
            ),
          ),
          Text(
            PhoneAlertOptionsCopy.couldNotLoad,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 28 / TdSize.fsH3,
            ),
          ),
          Text(
            PhoneAlertOptionsCopy.optionsDidNotArrive,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          TdButton(
            label: PhoneAlertOptionsCopy.retry,
            icon: TdIcons.refreshCw,
            onPressed: controller.load,
          ),
          const SizedBox(height: TdSize.sp8),
          const _LoadingDots(),
        ],
      ),
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: TdSize.sp8,
      children: [
        for (var i = 0; i < 7; i++)
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < 3 ? colors.dg : colors.dl,
            ),
          ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget bar(double w, double h, double r) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: colors.dl,
        borderRadius: BorderRadius.circular(r),
      ),
    );
    Widget skeletonCard({
      required double height,
      required List<Widget> children,
      double spacing = TdSize.sp12,
    }) => Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing,
        children: children,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp10,
          children: [bar(230, 56, TdSize.rTile), bar(150, 24, TdSize.rLg)],
        ),
        skeletonCard(
          height: 154,
          children: [
            Row(
              children: [
                bar(120, 18, TdSize.rPill),
                const Spacer(),
                bar(42, 26, TdSize.rToggle),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 24; i++)
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(shape: BoxShape.circle),
                  ),
              ],
            ),
            Row(
              spacing: TdSize.sp10,
              children: [
                Expanded(child: bar(139, 58, TdSize.rButton)),
                Expanded(child: bar(139, 58, TdSize.rButton)),
              ],
            ),
          ],
        ),
        skeletonCard(
          height: 58,
          children: [
            Row(
              children: [
                bar(150, 18, TdSize.rPill),
                const Spacer(),
                bar(42, 26, TdSize.rToggle),
              ],
            ),
          ],
        ),
        const SizedBox(height: 223),
        const _LoadingDots(),
        Text(
          PhoneAlertOptionsCopy.loadingOptions,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 13 / TdSize.fsXs,
          ),
        ),
        const Opacity(
          opacity: 0.5,
          child: TdButton(
            label: PhoneAlertOptionsCopy.save,
            icon: TdIcons.check,
            onPressed: null,
          ),
        ),
      ],
    );
  }
}
