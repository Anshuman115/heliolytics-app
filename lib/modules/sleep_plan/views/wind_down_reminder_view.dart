// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_buzz_bars.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_copy.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_pattern_sheet.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Sleep › Wind-down reminder: the switch, the buzz times, the phone and
/// strap buzz, the strap pattern and the lead before lights out.
class WindDownReminderView extends GetView<WindDownReminderController> {
  const WindDownReminderView({super.key});

  @override
  Widget build(BuildContext context) {
    return _OnResume(
      onResume: controller.refreshPermission,
      child: Obx(() => _screen(context)),
    );
  }

  /// Everything on screen. The Rx reads sit inside the Obx above.
  Widget _screen(BuildContext context) {
    final state = controller.pageState;
    final warning =
        state == WindDownPageState.notificationsBlocked ||
        state == WindDownPageState.strapDisconnected;
    // The toasts sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
    final page = Material(
      type: MaterialType.transparency,
      child: DayTone(
        state: warning ? TdDayState.off : TdDayState.on,
        child: Stack(
          children: [
            TdScreen(child: _page(context, state)),
            TdModalLayer(
              label: WindDownCopy.sheetCaption,
              onDismiss: controller.closePatternSheet,
              child: state == WindDownPageState.patternChosen
                  ? WindDownPatternSheet(controller: controller)
                  : null,
            ),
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
                ),
              ),
            if (controller.leadSaving.value)
              const Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp16,
                child: TdToast(
                  icon: TdIcons.loader,
                  label: WindDownCopy.saving,
                ),
              ),
          ],
        ),
      ),
    );
    // Back closes the pattern sheet before it leaves the page.
    return TdSheetScope(
      open: state == WindDownPageState.patternChosen,
      onClose: controller.closePatternSheet,
      child: page,
    );
  }

  Widget _page(BuildContext context, WindDownPageState state) {
    final buzz = controller.buzzAt ?? WindDownCopy.missing;
    final failure = _failure();
    // One banner and no hand note under a failure, so the page still fits.
    final note = failure == null ? _note(state) : null;
    final banner = failure ?? _banner(context, state);
    final dimmed = state == WindDownPageState.off;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdBackBar(title: WindDownCopy.title),
        _Hero(state: state, buzz: buzz, lead: controller.leadMin.toString()),
        if (banner != null) banner,
        TdSwitchRow(
          title: WindDownCopy.switchTitle,
          subtitle: controller.enabled.value
              ? WindDownCopy.tonightAt(buzz)
              : WindDownCopy.switchOffSub,
          value: controller.enabled.value,
          onChanged: controller.setEnabled,
        ),
        Opacity(
          opacity: dimmed ? 0.55 : 1,
          child: _BuzzCard(controller: controller),
        ),
        Opacity(
          opacity: dimmed ? 0.55 : 1,
          child: _LeadCard(controller: controller),
        ),
        if (state != WindDownPageState.off)
          _EveningLine(controller: controller),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }

  /// A read or save that failed, with its retry.
  Widget? _failure() {
    final lead = controller.failedLeadMin.value;
    final unread = controller.planStatus.value == LoadStatus.failed;
    if (lead == null && !unread) return null;
    return TdBanner(
      icon: TdIcons.cloudOff,
      title: unread ? WindDownCopy.planNotLoaded : WindDownCopy.leadNotSaved,
      subtitle: WindDownCopy.tryAgain,
      actionLabel: WindDownCopy.retry,
      onAction: unread ? controller.load : () => controller.setLeadMin(lead!),
      size: TdBannerSize.problem,
      tone: TdBannerTone.accent,
    );
  }

  /// The problem strip OpenPencil draws under the hero, or null for the other states.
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
        actionColor: td.acOnInk,
      ),
      WindDownPageState.strapDisconnected => TdBanner(
        icon: TdIcons.bluetoothOff,
        title: WindDownCopy.strapOffline,
        subtitle: WindDownCopy.strapLine,
        actionLabel: WindDownCopy.connect,
        onAction: () => Get.toNamed<void>(Routes.strap),
        size: TdBannerSize.problem,
        tone: TdBannerTone.accent,
        actionColor: td.acOnInk,
      ),
      _ => null,
    };
  }

  String? _note(WindDownPageState state) => switch (state) {
    WindDownPageState.off => WindDownCopy.noteOff,
    WindDownPageState.notificationsBlocked => WindDownCopy.noteBlocked,
    WindDownPageState.strapDisconnected => WindDownCopy.noteDisconnected,
    _ => null,
  };
}

/// Calls [onResume] each time the app comes back to the front.
class _OnResume extends StatefulWidget {
  const _OnResume({required this.onResume, required this.child});

  final VoidCallback onResume;
  final Widget child;

  @override
  State<_OnResume> createState() => _OnResumeState();
}

class _OnResumeState extends State<_OnResume> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: () => widget.onResume());
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Hero extends StatelessWidget {
  const _Hero({required this.state, required this.buzz, required this.lead});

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
      ),
    );
  }
}

class _BuzzCard extends StatelessWidget {
  const _BuzzCard({required this.controller});

  final WindDownReminderController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final blocked = !controller.notificationsGranted.value;
    final noStrap = !controller.strapConnected;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp4,
        TdSize.sp20,
        TdSize.sp4,
      ),
      child: Column(
        children: [
          _BuzzRow(
            icon: TdIcons.smartphone,
            label: WindDownCopy.phone,
            height: blocked ? 51 : 50,
            pill: blocked ? WindDownCopy.blocked : null,
            toggle: TdToggle(
              label: WindDownCopy.phone,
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
              label: WindDownCopy.strap,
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
    return TdTap(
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
                child: SizedBox(height: 1, child: ColoredBox(color: td.line)),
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
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final td = context.td;
    final selected = controller.leadMin;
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
        children: [
          MergeSemantics(
            child: Row(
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
                  !controller.canSetLead &&
                          controller.planStatus.value == LoadStatus.ready
                      ? WindDownCopy.needWake
                      : WindDownCopy.lightsOutLine(
                          controller.lightsOut ??
                              (controller.tonightOff
                                  ? WindDownCopy.offWord
                                  : WindDownCopy.missing),
                        ),
                  style: _sans(size: TdSize.fsLabel, color: td.mut),
                ),
              ],
            ),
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
                    child: TdTap(
                      selected: lead == selected,
                      onTap: controller.canSetLead
                          ? () => controller.setLeadMin(lead)
                          : null,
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
    final none = controller.tonightOff
        ? WindDownCopy.offWord
        : WindDownCopy.missing;
    final reminder = controller.buzzAt ?? none;
    final bed = controller.lightsOut ?? none;
    final wake = controller.tonightWake ?? WindDownCopy.missing;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp8,
        vertical: TdSize.sp4,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Stop(color: td.ac, value: reminder, label: WindDownCopy.reminder),
          _Stop(color: td.dg, value: bed, label: WindDownCopy.lightsOut),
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
    return MergeSemantics(
      child: Column(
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
      ),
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
