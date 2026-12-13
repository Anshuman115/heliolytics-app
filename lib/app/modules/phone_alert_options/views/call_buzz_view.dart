// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_options_copy.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_toast.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_header.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Strap › Phone alert options › Call buzz: incoming calls, the buzz style
/// and how long the call buzz runs.
class CallBuzzView extends GetView<PhoneAlertOptionsController> {
  const CallBuzzView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final blocked = state == PhoneAlertPageState.phoneAccessBlocked;
      final loading = state == PhoneAlertPageState.loading;
      final failed = state == PhoneAlertPageState.failed;
      final length = controller.callBuzz.value ?? CallBuzzLength.ten;
      return DayTone(
        state:
            (failed ||
                blocked ||
                state == PhoneAlertPageState.saveFailed ||
                state == PhoneAlertPageState.buzzFailed)
            ? TdDayState.off
            : TdDayState.on,
        child: Stack(
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  PhoneAlertHeader(
                    title: PhoneAlertOptionsCopy.callBuzz,
                    actionIcon: TdIcons.phone,
                    onAction: () => Get.toNamed<void>(Routes.buzzPatterns),
                  ),
                  if (blocked)
                    TdBanner(
                      icon: TdIcons.phoneOff,
                      title: PhoneAlertOptionsCopy.phoneAccessBlocked,
                      subtitle: PhoneAlertOptionsCopy.androidWontAskAgain,
                      actionLabel: PhoneAlertOptionsCopy.openSettings,
                      onAction: controller.openSettings,
                    ),
                  if (loading)
                    const _CallLoading()
                  else if (failed)
                    _CallFailed(controller: controller)
                  else ...[
                    SizedBox(
                      height: TdSize.fsDisplaySm,
                      child: Text(
                        PhoneAlertOptionsCopy.callBuzzHero(length.wireName),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsDisplaySm,
                          fontWeight: TdWeight.fwBold,
                          color: context.td.ink,
                          height: 1,
                        ),
                      ),
                    ),
                    Row(
                      spacing: TdSize.sp10,
                      children: [
                        const TdPill(
                          label: PhoneAlertOptionsCopy.perCall,
                          icon: TdIcons.phone,
                        ),
                        Expanded(
                          child: Text(
                            PhoneAlertOptionsCopy.thenItStops,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsLabel,
                              fontWeight: TdWeight.fwRegular,
                              color: context.td.mut,
                              height: 17 / TdSize.fsLabel,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _IncomingCard(controller: controller, blocked: blocked),
                    Opacity(
                      opacity: blocked ? 0.45 : 1,
                      child: _StyleCard(controller: controller),
                    ),
                    Opacity(
                      opacity: blocked ? 0.45 : 1,
                      child: _LengthCard(
                        controller: controller,
                        selected: length,
                      ),
                    ),
                    const Spacer(),
                    Opacity(
                      opacity: blocked ? 0.5 : 1,
                      child: TdButton(
                        label: PhoneAlertOptionsCopy.save,
                        icon: TdIcons.check,
                        onPressed: controller.saving.value
                            ? null
                            : controller.save,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (state == PhoneAlertPageState.saveFailed ||
                state == PhoneAlertPageState.saved)
              Positioned(
                left: TdSize.sp20,
                right: TdSize.sp20,
                bottom: 78,
                child: PhoneAlertToast(
                  icon: state == PhoneAlertPageState.saved
                      ? TdIcons.check
                      : TdIcons.triangleAlert,
                  label: state == PhoneAlertPageState.saved
                      ? PhoneAlertOptionsCopy.savedToast
                      : PhoneAlertOptionsCopy.couldNotSaveToast,
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _IncomingCard extends StatelessWidget {
  const _IncomingCard({required this.controller, required this.blocked});

  final PhoneAlertOptionsController controller;
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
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
        child: Opacity(
          opacity: blocked ? 0.45 : 1,
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Icon(TdIcons.phoneIncoming, size: 20, color: colors.acx),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp2,
                  children: [
                    Text(
                      PhoneAlertOptionsCopy.incomingCalls,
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
                      PhoneAlertOptionsCopy.buzzWhileItRings,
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
              TdToggle(
                value: !blocked,
                onChanged: blocked
                    ? (_) => controller.requestAccess()
                    : (_) => controller.requestAccess(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.controller});

  final PhoneAlertOptionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final pulsed = controller.callPulsed.value;
    return Container(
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
        spacing: TdSize.sp10,
        children: [
          Text(
            PhoneAlertOptionsCopy.style,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Container(
            height: 36,
            padding: const EdgeInsets.all(TdSize.sp4),
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Row(
              spacing: TdSize.sp4,
              children: [
                Expanded(
                  child: _segment(
                    context,
                    label: PhoneAlertOptionsCopy.steady,
                    selected: !pulsed,
                    onTap: () => controller.setCallPulsed(false),
                  ),
                ),
                Expanded(
                  child: _segment(
                    context,
                    label: PhoneAlertOptionsCopy.pulsed,
                    selected: pulsed,
                    onTap: () => controller.setCallPulsed(true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.ink : colors.well,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            color: selected ? colors.bg : colors.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ),
    );
  }
}

class _LengthCard extends StatelessWidget {
  const _LengthCard({required this.controller, required this.selected});

  final PhoneAlertOptionsController controller;
  final CallBuzzLength selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp6,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            PhoneAlertOptionsCopy.buzzLength,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          for (final length in CallBuzzLength.values)
            _LengthRow(
              length: length,
              selected: length == selected,
              onTap: () => controller.setCallBuzz(length),
            ),
        ],
      ),
    );
  }
}

class _LengthRow extends StatelessWidget {
  const _LengthRow({
    required this.length,
    required this.selected,
    required this.onTap,
  });

  final CallBuzzLength length;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final label = switch (length) {
      CallBuzzLength.five => PhoneAlertOptionsCopy.fiveSeconds,
      CallBuzzLength.ten => PhoneAlertOptionsCopy.tenSeconds,
      CallBuzzLength.fifteen => PhoneAlertOptionsCopy.fifteenSeconds,
      CallBuzzLength.untilAnswered => PhoneAlertOptionsCopy.untilAnswered,
    };
    final barWidth = switch (length) {
      CallBuzzLength.five => 24.0,
      CallBuzzLength.ten => 44.0,
      CallBuzzLength.fifteen => 64.0,
      CallBuzzLength.untilAnswered => 70.0,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 46,
        child: Row(
          spacing: TdSize.sp12,
          children: [
            if (selected)
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.ac,
                  shape: BoxShape.circle,
                ),
                child: Icon(TdIcons.check, size: 13, color: colors.onac),
              )
            else
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.dl, width: 1.5),
                ),
              ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 104,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: TdSize.sp4,
                children: [
                  Container(
                    width: barWidth,
                    height: 10,
                    decoration: BoxDecoration(
                      color: selected ? colors.ac : colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rSm),
                    ),
                  ),
                  if (length == CallBuzzLength.untilAnswered)
                    Icon(TdIcons.infinity, size: 14, color: colors.mut),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallLoading extends StatelessWidget {
  const _CallLoading();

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        bar(230, 56, TdSize.rTile),
        bar(150, 24, TdSize.rLg),
        const SizedBox(height: TdSize.sp12),
        Container(
          height: 58,
          padding: const EdgeInsets.all(TdSize.sp14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Row(
            children: [
              bar(150, 18, TdSize.rPill),
              const Spacer(),
              bar(42, 26, TdSize.rToggle),
            ],
          ),
        ),
      ],
    );
  }
}

class _CallFailed extends StatelessWidget {
  const _CallFailed({required this.controller});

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
        ],
      ),
    );
  }
}
