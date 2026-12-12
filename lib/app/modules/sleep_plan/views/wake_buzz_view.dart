// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wake_buzz_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wake_buzz_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Sleep › Wake buzz: the alarm choice kept on the phone, the plan it follows
/// and whether the strap holds it.
class WakeBuzzView extends GetView<WakeBuzzController> {
  const WakeBuzzView({super.key});

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Obx(() {
        final state = controller.pageState;
        final lost = state == WakeBuzzPageState.strapLost;
        return DayTone(
          state: lost ? TdDayState.off : TdDayState.on,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              _Header(
                showRemove:
                    state == WakeBuzzPageState.on ||
                    state == WakeBuzzPageState.strapLost,
                onRemove: controller.removeAlarm,
              ),
              _Hero(controller: controller, state: state),
              if (lost) const _StrapLostBanner(),
              _SwitchRow(controller: controller),
              Opacity(
                opacity: state == WakeBuzzPageState.off ? 0.55 : 1,
                child: _AlarmCard(controller: controller),
              ),
              if (controller.note != null)
                TdHandNote(controller.note!, size: TdHandNoteSize.h3),
              const Spacer(),
              _Action(controller: controller, state: state),
            ],
          ),
        );
      }),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.showRemove, required this.onRemove});

  final bool showRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp2,
          TdSize.sp4,
          TdSize.sp2,
          TdSize.sp2,
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: Get.back<void>,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.card,
                  borderRadius: BorderRadius.circular(TdSize.rButton),
                ),
                child: Icon(TdIcons.chevronLeft, size: 18, color: td.ink),
              ),
            ),
            Expanded(
              child: Text(
                WakeBuzzCopy.title,
                maxLines: 1,
                softWrap: false,
                style: _sans(
                  size: TdSize.fsTitle,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ),
            if (showRemove)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRemove,
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: td.card,
                    borderRadius: BorderRadius.circular(TdSize.rButton),
                  ),
                  child: Icon(TdIcons.trash2, size: 17, color: td.ink),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final WakeBuzzController controller;
  final WakeBuzzPageState state;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final off = state == WakeBuzzPageState.off;
    final lost = state == WakeBuzzPageState.strapLost;
    final time = controller.time ?? controller.storedTime;
    final days = WakeBuzzCopy.daysLabel(controller.days);
    final (sub, pill, tone) = switch (state) {
      WakeBuzzPageState.off => (
        WakeBuzzCopy.offSub,
        WakeBuzzCopy.offPill,
        PillTone.well,
      ),
      WakeBuzzPageState.strapLost => (
        days,
        WakeBuzzCopy.strapLostPill,
        PillTone.accent,
      ),
      _ => (WakeBuzzCopy.onSub, days.toLowerCase(), PillTone.accent),
    };
    final word = off ? WakeBuzzCopy.offWord : time;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: off ? 96 : 86,
            child: Text(
              word,
              maxLines: 1,
              softWrap: false,
              style: _sans(
                size: off ? TdSize.fsHero : TdSize.fsDisplay,
                weight: TdWeight.fwBold,
                color: lost ? td.dim : td.ink,
                height: 1,
                letterSpacing: -3.5,
              ),
            ),
          ),
          const SizedBox(height: TdSize.sp6),
          SizedBox(
            height: 27,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Text(sub, style: _sans(color: td.mut)),
                TdPill(label: pill, tone: tone),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StrapLostBanner extends StatelessWidget {
  const _StrapLostBanner();

  @override
  Widget build(BuildContext context) {
    return TdBanner(
      icon: TdIcons.bluetoothOff,
      title: WakeBuzzCopy.strapLostTitle,
      subtitle: WakeBuzzCopy.strapLostLine,
      actionLabel: WakeBuzzCopy.find,
      onAction: () => Get.toNamed<void>(Routes.strap),
      size: TdBannerSize.problem,
      tone: TdBannerTone.accent,
      actionColor: context.td.ac,
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.controller});

  final WakeBuzzController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 39,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp2,
          horizontal: TdSize.sp4,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    WakeBuzzCopy.switchTitle,
                    style: _sans(
                      size: TdSize.fsTitleSm,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                      height: 20 / TdSize.fsTitleSm,
                    ),
                  ),
                  Text(
                    WakeBuzzCopy.switchSub,
                    style: _sans(
                      size: TdSize.fsSm,
                      color: td.mut,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                ],
              ),
            ),
            TdToggle(
              value: controller.enabled.value,
              onChanged: controller.setEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({required this.controller});

  final WakeBuzzController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final days = controller.days;
    final pattern = controller.pattern.value;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            height: 17,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  WakeBuzzCopy.repeatCaption,
                  style: _sans(
                    size: TdSize.fsCaption,
                    weight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: TdSize.lsCaps,
                  ),
                ),
                Text(
                  WakeBuzzCopy.daysLabel(days),
                  style: _sans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 38,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var index = 0; index < days.length; index++)
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: days[index] ? td.ac : td.well,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      WakeBuzzCopy.dayLetters[index],
                      style: _sans(
                        size: TdSize.fsBody,
                        weight: TdWeight.fwBold,
                        color: days[index] ? td.onac : td.mut,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AlarmRow(
                icon: TdIcons.alarmClock,
                label: WakeBuzzCopy.timeLabel,
                trailing: [
                  Text(
                    controller.time ?? controller.storedTime,
                    style: _sans(
                      size: TdSize.fsBodyLg,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  Icon(TdIcons.chevronRight, size: 16, color: td.dim),
                ],
              ),
              _AlarmRow(
                icon: TdIcons.audioWaveform,
                label: WakeBuzzCopy.patternLabel,
                divider: true,
                trailing: [
                  _BuzzBars(steps: controller.patternBars),
                  Text(
                    pattern.label,
                    style: _sans(
                      size: TdSize.fsBody,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  Icon(TdIcons.chevronRight, size: 16, color: td.dim),
                ],
              ),
              _AlarmRow(
                icon: TdIcons.link,
                label: WakeBuzzCopy.followPlan,
                height: 50,
                divider: true,
                trailing: [
                  TdToggle(
                    value: controller.followPlan.value,
                    onChanged: controller.setFollowPlan,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AlarmRow extends StatelessWidget {
  const _AlarmRow({
    required this.icon,
    required this.label,
    required this.trailing,
    this.height = 44,
    this.divider = false,
  });

  final IconData icon;
  final String label;
  final List<Widget> trailing;
  final double height;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
      foregroundDecoration: divider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: td.line, width: 1)),
            )
          : null,
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 20, color: td.acx),
          Text(
            label,
            style: _sans(
              size: TdSize.fsBodyLg,
              weight: TdWeight.fwMedium,
              color: td.ink,
            ),
          ),
          const Spacer(),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp12,
            children: trailing,
          ),
        ],
      ),
    );
  }
}

/// One buzz pattern as bars: each step's width is its duration over 50 ms.
class _BuzzBars extends StatelessWidget {
  const _BuzzBars({required this.steps});

  final List<int> steps;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      width: 44,
      height: 14,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp3,
        children: [
          for (var index = 0; index < steps.length; index++)
            Container(
              width: steps[index] / 50,
              height: 14,
              decoration: BoxDecoration(
                color: index.isEven ? td.ac : td.well,
                borderRadius: BorderRadius.circular(TdSize.rXs),
              ),
            ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.controller, required this.state});

  final WakeBuzzController controller;
  final WakeBuzzPageState state;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      WakeBuzzPageState.off => TdButton(
        label: WakeBuzzCopy.turnOn(controller.time ?? controller.storedTime),
        icon: TdIcons.vibrate,
        onPressed: () => controller.setEnabled(true),
      ),
      WakeBuzzPageState.strapLost => TdButton(
        label: WakeBuzzCopy.retryOnStrap,
        icon: TdIcons.refreshCw,
        onPressed: controller.retryStrap,
      ),
      WakeBuzzPageState.failed => TdButton(
        label: WakeBuzzCopy.retry,
        icon: TdIcons.refreshCw,
        onPressed: controller.retry,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

TextStyle _sans({
  double size = TdSize.fsBody,
  FontWeight weight = TdWeight.fwRegular,
  Color? color,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);
