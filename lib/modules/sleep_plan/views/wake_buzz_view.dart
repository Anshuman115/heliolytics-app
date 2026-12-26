// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/wake_buzz_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/wake_buzz_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Sleep › Wake buzz: one of the strap's alarms, named, with its buzz switch
/// and its own smart wake switch, all read from the strap.
class WakeBuzzView extends GetView<WakeBuzzController> {
  const WakeBuzzView({super.key});

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Obx(() {
        final state = controller.pageState;
        final lost =
            state == WakeBuzzPageState.strapLost ||
            state == WakeBuzzPageState.notRead;
        final alarm = controller.selected;
        final shown =
            alarm != null &&
            state != WakeBuzzPageState.reading &&
            state != WakeBuzzPageState.notRead;
        return DayTone(
          state: lost ? TdDayState.off : TdDayState.on,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const TdBackBar(title: WakeBuzzCopy.title),
              _Hero(controller: controller, state: state),
              if (lost) _StrapLostBanner(state: state),
              if (!lost && controller.failedWrite.value != null)
                TdBanner(
                  icon: TdIcons.cloudOff,
                  title: WakeBuzzCopy.writeFailed,
                  subtitle: WakeBuzzCopy.writeFailedLine,
                  actionLabel: WakeBuzzCopy.retry,
                  onAction: controller.retryWrite,
                  size: TdBannerSize.problem,
                  tone: TdBannerTone.accent,
                ),
              if (shown) ...[
                TdSwitchRow(
                  title: WakeBuzzCopy.switchTitle,
                  subtitle:
                      '${alarm.time} \u00b7 ${WakeBuzzCopy.daysLabel(controller.days)}',
                  value: alarm.enabled,
                  onChanged: controller.writing.value || lost
                      ? null
                      : controller.setEnabled,
                ),
                TdSwitchRow(
                  title: WakeBuzzCopy.smartWake,
                  subtitle: controller.smartWakeSupported
                      ? WakeBuzzCopy.smartWakeSub
                      : WakeBuzzCopy.smartUnsupported,
                  value: alarm.smartWake,
                  onChanged:
                      controller.writing.value ||
                          lost ||
                          !controller.smartWakeSupported
                      ? null
                      : controller.setSmartWake,
                ),
                Opacity(
                  opacity: state == WakeBuzzPageState.off ? 0.55 : 1,
                  child: _RepeatCard(controller: controller),
                ),
                if (controller.canChoose)
                  _AlarmPicker(controller: controller, selected: alarm),
              ],
              if (controller.note != null)
                TdHandNote(controller.note!, size: TdHandNoteSize.h3),
              const Spacer(),
              _Action(
                controller: controller,
                state: state,
                reading: controller.status.value == LoadStatus.loading,
              ),
            ],
          ),
        );
      }),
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
    final dim =
        state == WakeBuzzPageState.strapLost ||
        state == WakeBuzzPageState.notRead;
    final alarm = controller.selected;
    final days = WakeBuzzCopy.daysLabel(controller.days);
    final (sub, pill, tone) = switch (state) {
      WakeBuzzPageState.reading => ('', WakeBuzzCopy.reading, PillTone.well),
      WakeBuzzPageState.notRead => (
        WakeBuzzCopy.notReadLine,
        WakeBuzzCopy.notRead,
        PillTone.well,
      ),
      WakeBuzzPageState.noAlarms => (
        WakeBuzzCopy.noAlarmsLine,
        WakeBuzzCopy.noAlarmsPill,
        PillTone.well,
      ),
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
      WakeBuzzPageState.on => (
        WakeBuzzCopy.onSub,
        days.toLowerCase(),
        PillTone.accent,
      ),
    };
    final word = alarm == null || state == WakeBuzzPageState.noAlarms
        ? WakeBuzzCopy.missing
        : (off ? WakeBuzzCopy.offWord : alarm.time);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp4,
          TdSize.sp6,
          TdSize.sp4,
          0,
        ),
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
                  color: dim ? td.dim : td.ink,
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
                  if (sub.isNotEmpty) Text(sub, style: _sans(color: td.mut)),
                  TdPill(label: pill, tone: tone),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StrapLostBanner extends StatelessWidget {
  const _StrapLostBanner({required this.state});

  final WakeBuzzPageState state;

  @override
  Widget build(BuildContext context) {
    final notRead = state == WakeBuzzPageState.notRead;
    return TdBanner(
      icon: TdIcons.bluetoothOff,
      title: notRead ? WakeBuzzCopy.notRead : WakeBuzzCopy.strapLostTitle,
      subtitle: notRead ? WakeBuzzCopy.notReadLine : WakeBuzzCopy.strapLostLine,
      actionLabel: WakeBuzzCopy.find,
      onAction: () => Get.toNamed<void>(Routes.strap),
      size: TdBannerSize.problem,
      tone: TdBannerTone.accent,
      actionColor: context.td.acOnInk,
    );
  }
}

/// The selected alarm's repeat days, as the strap holds them.
class _RepeatCard extends StatelessWidget {
  const _RepeatCard({required this.controller});

  final WakeBuzzController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final days = controller.days;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          MergeSemantics(
            child: SizedBox(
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
        ],
      ),
    );
  }
}

/// The strap's alarms, one row each, when it holds more than one; the tick
/// marks the alarm this page is about.
class _AlarmPicker extends StatelessWidget {
  const _AlarmPicker({required this.controller, required this.selected});

  final WakeBuzzController controller;
  final StrapAlarm selected;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Text(
            WakeBuzzCopy.alarmCaption,
            style: _sans(
              size: TdSize.fsCaption,
              weight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          for (final alarm in controller.alarms)
            TdTap(
              key: ValueKey<String>('wake-alarm-${alarm.index}'),
              selected: alarm.index == selected.index,
              onTap: () => controller.select(alarm),
              child: SizedBox(
                height: 36,
                child: Row(
                  spacing: TdSize.sp12,
                  children: [
                    Text(
                      alarm.time,
                      style: _sans(
                        size: TdSize.fsBodyLg,
                        weight: TdWeight.fwBold,
                        color: alarm.enabled ? td.ink : td.dim,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        WakeBuzzCopy.daysLabel([
                          for (var i = 0; i < 7; i++) alarm.daysMask[i] == '1',
                        ]),
                        style: _sans(size: TdSize.fsLabel, color: td.mut),
                      ),
                    ),
                    if (alarm.index == selected.index)
                      Icon(TdIcons.check, size: 18, color: td.acx),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.controller,
    required this.state,
    required this.reading,
  });

  final WakeBuzzController controller;
  final WakeBuzzPageState state;
  final bool reading;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      WakeBuzzPageState.notRead => TdButton(
        label: WakeBuzzCopy.retry,
        icon: TdIcons.refreshCw,
        onPressed: controller.retry,
      ),
      WakeBuzzPageState.strapLost => TdButton(
        label: reading ? WakeBuzzCopy.reading : WakeBuzzCopy.retryOnStrap,
        icon: reading ? TdIcons.loader : TdIcons.refreshCw,
        onPressed: reading ? null : controller.retry,
      ),
      WakeBuzzPageState.noAlarms => TdButton(
        label: WakeBuzzCopy.addAlarm,
        icon: TdIcons.plus,
        onPressed: () => Get.toNamed<void>(Routes.strapAlarms),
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
