// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wind_down_buzz_bars.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wind_down_copy.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wind_down_pattern_sheet.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Sleep › Wind-down reminder: the switch, the buzz times, the phone and
/// strap buzz, the strap pattern and the lead before lights out.
class WindDownReminderView extends GetView<WindDownReminderController> {
  const WindDownReminderView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final warning =
          state == WindDownPageState.notificationsBlocked ||
          state == WindDownPageState.strapDisconnected;
      return DayTone(
        state: warning ? TdDayState.off : TdDayState.on,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(TdSize.rScreen),
          child: ColoredBox(
            color: context.td.bg,
            child: Stack(
              children: [
                _page(context, state),
                if (state == WindDownPageState.patternChosen)
                  WindDownPatternSheet(controller: controller),
                if (state == WindDownPageState.saved)
                  Positioned(
                    left: TdSize.sp16,
                    right: TdSize.sp16,
                    bottom: TdSize.sp16,
                    child: TdToast(
                      icon: TdIcons.check,
                      label: WindDownCopy.saved(
                        controller.buzzAt ?? WindDownCopy.missing,
                      ),
                      iconColor: context.td.acx,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _page(BuildContext context, WindDownPageState state) {
    final buzz = controller.buzzAt ?? WindDownCopy.missing;
    final note = _note(state);
    final banner = _banner(context, state);
    final dimmed = state == WindDownPageState.off;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp16,
        TdSize.sp18,
        TdSize.sp16,
        TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const _Header(),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Hero(
                    state: state,
                    buzz: buzz,
                    lead: controller.leadMin.value.toString(),
                  ),
                  const SizedBox(height: TdSize.sp10),
                  if (banner != null) ...[
                    banner,
                    const SizedBox(height: TdSize.sp10),
                  ],
                  _SwitchRow(controller: controller, buzz: buzz),
                  const SizedBox(height: TdSize.sp10),
                  Opacity(
                    opacity: dimmed ? 0.55 : 1,
                    child: _BuzzCard(controller: controller),
                  ),
                  const SizedBox(height: TdSize.sp10),
                  Opacity(
                    opacity: dimmed ? 0.55 : 1,
                    child: _LeadCard(controller: controller),
                  ),
                  if (state != WindDownPageState.off) ...[
                    const SizedBox(height: TdSize.sp10),
                    _EveningLine(controller: controller),
                  ],
                  if (note != null) ...[
                    const SizedBox(height: TdSize.sp10),
                    TdHandNote(note, size: TdHandNoteSize.h3),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The problem strip Pen draws under the hero, or null for the other states.
  Widget? _banner(BuildContext context, WindDownPageState state) {
    final td = context.td;
    return switch (state) {
      WindDownPageState.notificationsBlocked => TdBanner(
        icon: TdIcons.bellOff,
        title: WindDownCopy.notificationsOff,
        subtitle: WindDownCopy.notificationsLine,
        actionLabel: WindDownCopy.allow,
        onAction: controller.requestNotifications,
        size: TdBannerSize.problem,
        tone: TdBannerTone.accent,
        actionColor: td.ac,
      ),
      WindDownPageState.strapDisconnected => TdBanner(
        icon: TdIcons.bluetoothOff,
        title: WindDownCopy.strapOffline,
        subtitle: WindDownCopy.strapLine,
        actionLabel: WindDownCopy.connect,
        onAction: () => Get.toNamed<void>(Routes.strap),
        size: TdBannerSize.problem,
        tone: TdBannerTone.accent,
        actionColor: td.ac,
      ),
      _ => null,
    };
  }

  String? _note(WindDownPageState state) => switch (state) {
    WindDownPageState.off => WindDownCopy.noteOff,
    WindDownPageState.notificationsBlocked => WindDownCopy.noteBlocked,
    WindDownPageState.strapDisconnected => WindDownCopy.noteDisconnected,
    _ => controller.note,
  };
}

class _Header extends StatelessWidget {
  const _Header();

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
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: Get.back,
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
            const SizedBox(width: TdSize.sp10),
            Text(
              WindDownCopy.title,
              style: _sans(size: TdSize.fsTitle, weight: TdWeight.fwBold),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.state,
    required this.buzz,
    required this.lead,
  });

  final WindDownPageState state;
  final String buzz;
  final String lead;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (sub, pill, tone) = switch (state) {
      WindDownPageState.off => (
        WindDownCopy.offSub,
        WindDownCopy.offPill,
        PillTone.well,
      ),
      WindDownPageState.notificationsBlocked => (
        WindDownCopy.strapOnlySub(buzz),
        'strap only',
        PillTone.accent,
      ),
      WindDownPageState.strapDisconnected => (
        WindDownCopy.phoneOnlySub(buzz),
        'phone only',
        PillTone.accent,
      ),
      _ => (WindDownCopy.onSub(buzz), 'on', PillTone.accent),
    };
    return Padding(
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
            height: 96,
            child: Text(
              state == WindDownPageState.off ? WindDownCopy.offWord : lead,
              style: _sans(
                size: TdSize.fsHero,
                weight: TdWeight.fwBold,
                height: 1,
                letterSpacing: -3.5,
              ),
            ),
          ),
          const SizedBox(height: TdSize.sp6),
          SizedBox(
            height: 27,
            child: Row(
              children: [
                Text(sub, style: _sans(color: td.mut)),
                const SizedBox(width: TdSize.sp10),
                TdPill(label: pill, tone: tone),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.controller, required this.buzz});

  final WindDownReminderController controller;
  final String buzz;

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
                    WindDownCopy.switchTitle,
                    style: _sans(
                      size: TdSize.fsTitleSm,
                      weight: TdWeight.fwBold,
                      height: 20 / TdSize.fsTitleSm,
                    ),
                  ),
                  Text(
                    controller.enabled.value
                        ? WindDownCopy.tonightAt(buzz)
                        : WindDownCopy.switchOffSub,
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

class _BuzzCard extends StatelessWidget {
  const _BuzzCard({required this.controller});

  final WindDownReminderController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final blocked = !controller.notificationsGranted.value;
    final noStrap = !controller.strapConnected;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp4,
        TdSize.sp20,
        TdSize.sp4,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          _BuzzRow(
            icon: TdIcons.smartphone,
            label: WindDownCopy.phone,
            height: blocked ? 51 : 50,
            pill: blocked ? WindDownCopy.blocked : null,
            toggle: TdToggle(
              value: controller.phoneBuzzOn,
              onChanged: blocked ? null : controller.setPhoneBuzz,
            ),
          ),
          _BuzzRow(
            icon: TdIcons.vibrate,
            label: WindDownCopy.strap,
            divider: true,
            height: noStrap ? 51 : 50,
            pill: noStrap ? WindDownCopy.noStrap : null,
            toggle: TdToggle(
              value: controller.strapBuzzOn,
              onChanged: noStrap ? null : controller.setStrapBuzz,
            ),
          ),
          _BuzzRow(
            icon: TdIcons.audioWaveform,
            label: WindDownCopy.pattern,
            divider: true,
            height: 44,
            value: controller.pattern.value.label,
            chevron: true,
            onTap: controller.openPatternSheet,
            toggle: WindDownBuzzBars(steps: controller.pattern.value.barMs),
          ),
        ],
      ),
    );
  }
}

class _BuzzRow extends StatelessWidget {
  const _BuzzRow({
    required this.icon,
    required this.label,
    required this.height,
    this.pill,
    this.value,
    this.chevron = false,
    this.divider = false,
    this.onTap,
    this.toggle,
  });

  final IconData icon;
  final String label;
  final double height;
  final bool divider;
  final String? pill;
  final String? value;
  final bool chevron;
  final VoidCallback? onTap;
  final Widget? toggle;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            if (divider)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: SizedBox(
                  height: 1,
                  child: ColoredBox(color: td.line),
                ),
              ),
            Positioned.fill(
              child: Row(
                children: [
                  Icon(icon, size: 20, color: td.acx),
                  const SizedBox(width: TdSize.sp12),
                  Text(
                    label,
                    style: _sans(
                      size: TdSize.fsBodyLg,
                      weight: TdWeight.fwMedium,
                    ),
                  ),
                  const Spacer(),
                  if (pill != null) ...[
                    TdPill(label: pill!, tone: PillTone.accent),
                    const SizedBox(width: TdSize.sp12),
                  ],
                  if (toggle != null) toggle!,
                  if (value != null) ...[
                    const SizedBox(width: TdSize.sp12),
                    Text(
                      value!,
                      style: _sans(
                        size: TdSize.fsBody,
                        weight: TdWeight.fwBold,
                      ),
                    ),
                  ],
                  if (chevron) ...[
                    const SizedBox(width: TdSize.sp12),
                    Icon(TdIcons.chevronRight, size: 16, color: td.dim),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({required this.controller});

  final WindDownReminderController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final selected = controller.leadMin.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                WindDownCopy.beforeBed,
                style: _sans(
                  size: TdSize.fsCaption,
                  weight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: TdSize.lsCaps,
                ),
              ),
              Text(
                WindDownCopy.lightsOutLine(
                  controller.lightsOut ?? WindDownCopy.missing,
                ),
                style: _sans(size: TdSize.fsLabel, color: td.mut),
              ),
            ],
          ),
          Container(
            height: 40,
            padding: const EdgeInsets.all(TdSize.sp4),
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Row(
              children: [
                for (final lead in controller.leadOptionsMin)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => controller.setLeadMin(lead),
                      child: Container(
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: lead == selected ? td.ink : null,
                          borderRadius: BorderRadius.circular(TdSize.rMd),
                        ),
                        child: Text(
                          WindDownCopy.leadLabel(lead),
                          style: _sans(
                            size: TdSize.fsLabel,
                            weight: TdWeight.fwBold,
                            color: lead == selected ? td.card : td.mut,
                          ),
                        ),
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

class _EveningLine extends StatelessWidget {
  const _EveningLine({required this.controller});

  final WindDownReminderController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final reminder = controller.buzzAt ?? WindDownCopy.missing;
    final bed = controller.lightsOut ?? WindDownCopy.missing;
    final wake = controller.todayWake ?? WindDownCopy.missing;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp8,
        vertical: TdSize.sp4,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Stop(
            color: td.ac,
            value: reminder,
            label: WindDownCopy.reminder,
          ),
          _Stop(
            color: td.dg,
            value: bed,
            label: WindDownCopy.lightsOut,
          ),
          _Stop(
            color: td.df,
            ring: true,
            value: wake,
            label: WindDownCopy.wake,
          ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.color,
    required this.value,
    required this.label,
    this.ring = false,
  });

  final Color color;
  final String value;
  final String label;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp3,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ring ? null : color,
            border: ring ? Border.all(color: color, width: 2) : null,
          ),
        ),
        Text(
          value,
          style: _sans(
            size: TdSize.fsBodyLg,
            weight: TdWeight.fwBold,
            height: 19 / TdSize.fsBodyLg,
          ),
        ),
        Text(
          label,
          style: _sans(
            size: TdSize.fsCaption,
            color: td.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
      ],
    );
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
