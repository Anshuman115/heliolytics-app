// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/app/modules/band_alerts/controllers/band_alerts_controller.dart';
import 'package:heliolytics/app/modules/band_alerts/views/band_alerts_copy.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Strap › Band alerts: the master switch, the setup gates, forwarding and
/// the way into Allowed apps.
class BandAlertsView extends GetView<BandAlertsController> {
  const BandAlertsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final offTone =
          state == BandAlertsPageState.disconnected ||
          state == BandAlertsPageState.enableBlocked;
      final note = BandAlertsCopy.handNote(state, controller.missingGates);
      return DayTone(
        state: offTone ? TdDayState.off : TdDayState.on,
        child: Stack(
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  _BackBar(controller: controller),
                  if (state == BandAlertsPageState.disconnected)
                    _LostBanner(controller: controller),
                  _Hero(controller: controller, state: state),
                  _SwitchRow(controller: controller, state: state),
                  _body(state),
                  if (note.isNotEmpty) TdHandNote(note),
                ],
              ),
            ),
            if (state == BandAlertsPageState.enableBlocked)
              const Positioned(
                left: 0,
                right: 0,
                bottom: TdSize.sp22,
                child: Center(child: _BlockedToast()),
              ),
          ],
        ),
      );
    });
  }

  Widget _body(BandAlertsPageState state) => switch (state) {
    BandAlertsPageState.bootstrapping => const _BootstrapBody(),
    BandAlertsPageState.onConnecting => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const _LinkingCard(),
        _ForwardingCard(controller: controller, state: state),
        _AllowedAppsCard(controller: controller, state: state),
      ],
    ),
    BandAlertsPageState.disconnected => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _ForwardingCard(controller: controller, state: state),
        _AllowedAppsCard(controller: controller, state: state),
      ],
    ),
    _ => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _SetupCard(controller: controller, state: state),
        _ForwardingCard(controller: controller, state: state),
        _AllowedAppsCard(controller: controller, state: state),
      ],
    ),
  };
}

/// The back bar with the bell and the alert options entry OpenPencil draws.
class _BackBar extends StatelessWidget {
  const _BackBar({required this.controller});

  final BandAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: () => Get.back<void>(),
          ),
          Expanded(
            child: Text(
              BandAlertsCopy.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          const TdIconButton(icon: TdIcons.bell),
          TdIconButton(
            icon: TdIcons.slidersHorizontal,
            size: 32,
            iconSize: 16,
            onPressed: () => Get.toNamed<void>(Routes.phoneAlertOptions),
          ),
        ],
      ),
    );
  }
}

/// The disconnected banner: the Strap out of reach problem strip.
class _LostBanner extends StatelessWidget {
  const _LostBanner({required this.controller});

  final BandAlertsController controller;

  @override
  Widget build(BuildContext context) {
    // OpenPencil's subtitle names the failed buzz and its time; no source stores
    // one yet, so the line is omitted and listed as an OpenPencil fix to propose.
    return TdBanner(
      icon: TdIcons.unplug,
      title: BandAlertsCopy.strapOutOfReach,
      subtitle: '',
      actionLabel: BandAlertsCopy.reconnect,
      onAction: controller.retry,
      size: TdBannerSize.problem,
      radius: TdSize.rChip,
    );
  }
}

/// The hero word, its chip and the line under them.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final BandAlertsController controller;
  final BandAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (word, wordColor, chip, subtitle) = _hero(colors);
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: TdSize.sp10,
            children: [
              Text(
                word,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum62,
                  fontWeight: TdWeight.fwBold,
                  color: wordColor,
                  height: 1,
                ),
              ),
              chip,
            ],
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 18 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }

  (String, Color, Widget, String) _hero(TdColors colors) => switch (state) {
    BandAlertsPageState.bootstrapping => (
      BandAlertsCopy.heroLoading,
      colors.ink,
      TdPill(
        label: BandAlertsCopy.chipLoading,
        icon: TdIcons.loader,
        tone: PillTone.well,
        labelColor: colors.mut,
      ),
      BandAlertsCopy.readingSubtitle,
    ),
    BandAlertsPageState.offSetupRequired => (
      BandAlertsCopy.heroOff,
      colors.ink,
      const TdPill(label: BandAlertsCopy.chipSetup, tone: PillTone.well),
      BandAlertsCopy.setupStepSubtitle(controller.missingGates),
    ),
    BandAlertsPageState.offReady => (
      BandAlertsCopy.heroOff,
      colors.ink,
      const TdPill(label: BandAlertsCopy.chipReady, tone: PillTone.well),
      BandAlertsCopy.readySubtitle,
    ),
    BandAlertsPageState.onConnected => (
      BandAlertsCopy.heroLive,
      colors.ink,
      const TdPill(label: BandAlertsCopy.chipListening, icon: TdIcons.radio),
      BandAlertsCopy.listeningSubtitle(controller.selectedApps),
    ),
    BandAlertsPageState.onConnecting => (
      BandAlertsCopy.heroLink,
      colors.ink,
      TdPill(
        label: BandAlertsCopy.chipConnecting,
        icon: TdIcons.loader,
        tone: PillTone.well,
        labelColor: colors.mut,
      ),
      BandAlertsCopy.connectingSubtitle,
    ),
    BandAlertsPageState.disconnected => (
      BandAlertsCopy.heroLost,
      colors.acx,
      const TdPill(label: BandAlertsCopy.chipOffline, tone: PillTone.well),
      BandAlertsCopy.disconnectedSubtitle,
    ),
    BandAlertsPageState.enableBlocked => (
      BandAlertsCopy.heroOff,
      colors.acx,
      const TdPill(label: BandAlertsCopy.chipBlocked, tone: PillTone.well),
      BandAlertsCopy.blockedSubtitle,
    ),
    BandAlertsPageState.callsOnly => (
      BandAlertsCopy.heroCalls,
      colors.ink,
      const TdPill(label: BandAlertsCopy.chipCallsOnly, icon: TdIcons.phone),
      BandAlertsCopy.callsOnlySubtitle,
    ),
    BandAlertsPageState.forwardOffNoApps => (
      BandAlertsCopy.heroOff,
      colors.ink,
      const TdPill(label: BandAlertsCopy.chipNoTargets, tone: PillTone.well),
      BandAlertsCopy.noTargetsSubtitle,
    ),
  };
}

/// The master switch row under the hero.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.controller, required this.state});

  final BandAlertsController controller;
  final BandAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final subtitle = switch (state) {
      BandAlertsPageState.bootstrapping => BandAlertsCopy.waitingForSettings,
      BandAlertsPageState.offReady => BandAlertsCopy.flipToStart,
      BandAlertsPageState.disconnected => BandAlertsCopy.stillSwitchedOn,
      _ => BandAlertsCopy.masterSwitch,
    };
    final busy = state == BandAlertsPageState.bootstrapping;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp2, TdSize.sp4, 0),
      child: SizedBox(
        height: 35,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp2,
                children: [
                  Text(
                    BandAlertsCopy.title,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                  Text(
                    subtitle,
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
              value: busy ? false : controller.enabled,
              onChanged: busy ? null : controller.setEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

/// The setup card with every gate the current config needs.
class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.controller, required this.state});

  final BandAlertsController controller;
  final BandAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final items = _gateRows();
    final showButton = switch (state) {
      BandAlertsPageState.offSetupRequired => true,
      BandAlertsPageState.enableBlocked => true,
      BandAlertsPageState.forwardOffNoApps => true,
      _ => false,
    };
    final buttonLabel = switch (state) {
      BandAlertsPageState.offSetupRequired =>
        controller.missingGates > 1
            ? BandAlertsCopy.grantPermissions
            : BandAlertsCopy.grantPermission,
      BandAlertsPageState.forwardOffNoApps => BandAlertsCopy.pickingApps,
      _ => BandAlertsCopy.grantPermission,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp13,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp3,
        children: [
          Row(
            children: [
              Text(
                BandAlertsCopy.setup,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                BandAlertsCopy.gateCount(controller),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: controller.missingGates == 0 ? colors.acx : colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          for (final item in items) _GateRow(item: item),
          if (state == BandAlertsPageState.offReady)
            Text(
              BandAlertsCopy.everythingGranted,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          // OpenPencil puts the button 3px under the last gate row, the card's
          // own gap, with no extra space before it.
          if (showButton)
            TdButton(
              label: buttonLabel,
              icon: TdIcons.shieldCheck,
              height: 40,
              radius: TdSize.rTile,
              onPressed: state == BandAlertsPageState.forwardOffNoApps
                  ? () => Get.toNamed<void>(Routes.allowedApps)
                  : controller.requestPermissions,
            ),
        ],
      ),
    );
  }

  /// OpenPencil's setup rows. Most states draw four gates: notification access,
  /// phone permission, notification permission and the forwarding target,
  /// which reads `Calls only selected` while calls only is on. Configs the
  /// service checklist shortens (no listener row when nothing needs it, no
  /// phone row when calls are off) are padded with the missing gate, its
  /// granted state read from the service readiness. The forward-off state
  /// draws only its two rows in OpenPencil.
  List<BandAlertsReadinessItem> _gateRows() {
    if (state == BandAlertsPageState.forwardOffNoApps) {
      return controller.checklist;
    }
    final byLabel = {for (final item in controller.checklist) item.label: item};
    BandAlertsReadinessItem gate(String label, bool granted) =>
        byLabel[label] ??
        BandAlertsReadinessItem(label: label, granted: granted);
    final readiness = controller.alerts.readiness;
    final targetGranted =
        controller.config.callsOnly || controller.selectedApps > 0;
    return [
      gate('Notification access', readiness.notificationListenerGranted),
      gate('Phone permission', readiness.phoneStateGranted),
      gate('Notification permission', readiness.postNotificationsGranted),
      BandAlertsReadinessItem(
        label: controller.config.callsOnly
            ? 'Calls only selected'
            : BandAlertsCopy.atLeastOneApp,
        granted: targetGranted,
      ),
    ];
  }
}

/// One setup gate row: granted, or pending with its Fix word.
class _GateRow extends StatelessWidget {
  const _GateRow({required this.item});

  final BandAlertsReadinessItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final label = BandAlertsCopy.gateLabel(
      item.label,
      callsOnly: item.label == 'Calls only selected',
    );
    return SizedBox(
      height: 28,
      child: Row(
        spacing: TdSize.sp9,
        children: [
          if (item.granted)
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rMd),
              ),
              child: Icon(TdIcons.check, size: 12, color: colors.onac),
            )
          else
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TdSize.rMd),
                border: Border.all(color: colors.df),
              ),
              child: Container(
                width: TdSize.sp6,
                height: TdSize.sp6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.df,
                ),
              ),
            ),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
          if (!item.granted)
            Text(
              BandAlertsCopy.fix,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwBold,
                color: colors.acx,
                height: 14 / TdSize.fsCaption,
              ),
            ),
        ],
      ),
    );
  }
}

/// The forwarding card: the calls switch, the call pattern row and the
/// last forward line OpenPencil draws.
class _ForwardingCard extends StatelessWidget {
  const _ForwardingCard({required this.controller, required this.state});

  final BandAlertsController controller;
  final BandAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final paused = state == BandAlertsPageState.offSetupRequired;
    final status = paused
        ? BandAlertsCopy.paused
        : controller.forwardCalls
        ? BandAlertsCopy.on
        : BandAlertsCopy.off;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp13,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp7,
        children: [
          Row(
            children: [
              Text(
                BandAlertsCopy.forwarding,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                status,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: paused || !controller.forwardCalls
                      ? colors.mut
                      : colors.acx,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  BandAlertsCopy.forwardCalls,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
              ),
              TdToggle(
                value: controller.forwardCalls,
                onChanged: controller.setForwardCalls,
              ),
            ],
          ),
          if (controller.forwardCalls ||
              state == BandAlertsPageState.offSetupRequired)
            _CallPatternRow(controller: controller),
          _LastForwardLine(controller: controller, state: state),
        ],
      ),
    );
  }
}

/// The Call pattern row. OpenPencil draws it on the Band alerts page; its tap
/// opens the Y6 Call pattern page.
class _CallPatternRow extends StatelessWidget {
  const _CallPatternRow({required this.controller});

  final BandAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Get.toNamed<void>(
        Routes.bandAlertCallPattern,
        arguments: PatternSlot.call,
      ),
      child: Row(
        spacing: TdSize.sp7,
        children: [
          Icon(TdIcons.phone, size: 14, color: colors.acx),
          Text(
            BandAlertsCopy.callPattern,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.ink,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          const Spacer(),
          Text(
            BandAlertsCopy.patternText(controller.callPattern),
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

/// The last forward line. OpenPencil draws a buzz line with a time and an app;
/// no source stores a buzz time or app yet, so the line is omitted here
/// and listed as an OpenPencil fix to propose. The connecting state's queued line
/// and the ready state's no buzzes line have sources, so they stay.
class _LastForwardLine extends StatelessWidget {
  const _LastForwardLine({required this.controller, required this.state});

  final BandAlertsController controller;
  final BandAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final text = switch (state) {
      BandAlertsPageState.onConnecting => BandAlertsCopy.queuedUntilReady,
      BandAlertsPageState.offReady => BandAlertsCopy.noBuzzesYet,
      _ => '',
    };
    if (text.isEmpty) return const SizedBox.shrink();
    return Row(
      spacing: TdSize.sp7,
      children: [
        Container(
          width: TdSize.sp7,
          height: TdSize.sp7,
          decoration: BoxDecoration(shape: BoxShape.circle, color: colors.ac),
        ),
        Expanded(
          child: Text(
            text,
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
        ),
      ],
    );
  }
}

/// The Allowed apps card: the count, the selected app badges and the way
/// into Allowed apps. The Calls only chip OpenPencil draws in the calls only
/// state sits under the card.
class _AllowedAppsCard extends StatelessWidget {
  const _AllowedAppsCard({required this.controller, required this.state});

  final BandAlertsController controller;
  final BandAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final count = controller.selectedApps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Get.toNamed<void>(Routes.allowedApps),
          child: Container(
            padding: const EdgeInsets.symmetric(
              vertical: TdSize.sp13,
              horizontal: TdSize.sp16,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: [
                Row(
                  children: [
                    Icon(TdIcons.layoutGrid, size: 15, color: colors.acx),
                    const SizedBox(width: TdSize.sp7),
                    Expanded(
                      child: Text(
                        BandAlertsCopy.allowedApps,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBody,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.ink,
                          height: 18 / TdSize.fsBody,
                        ),
                      ),
                    ),
                    Text(
                      count == 0
                          ? BandAlertsCopy.none
                          : BandAlertsCopy.selectedCount(count),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: TdSize.sp6,
                  children: [
                    if (count == 0)
                      Text(
                        BandAlertsCopy.noAppCanBuzz,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.dim,
                          height: 15 / TdSize.fsSm,
                        ),
                      )
                    else
                      for (final packageId
                          in controller.suggestedPackages.where(
                            controller.isSelected,
                          ))
                        _AppBadge(letter: _initial(packageId)),
                    const Spacer(),
                    Icon(TdIcons.chevronRight, size: 16, color: colors.dim),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (state == BandAlertsPageState.callsOnly)
          Align(
            alignment: Alignment.centerLeft,
            child: TdPill(
              label: BandAlertsCopy.callsOnly,
              icon: TdIcons.check,
              size: PillSize.action,
              onTap: () => controller.setCallsOnly(!controller.callsOnly),
            ),
          ),
      ],
    );
  }

  String _initial(String packageId) {
    final name = switch (packageId) {
      'com.whatsapp' => 'WhatsApp',
      'org.telegram.messenger' => 'Telegram',
      'com.snapchat.android' => 'Snapchat',
      'com.google.android.gm' => 'Gmail',
      'com.reddit.frontpage' => 'Reddit',
      'com.linkedin.android' => 'LinkedIn',
      'com.Slack' => 'Slack',
      'com.google.android.apps.messaging' => 'Messages',
      _ => packageId,
    };
    return name.isEmpty ? '' : name[0];
  }
}

/// One selected app badge on the Band alerts card.
class _AppBadge extends StatelessWidget {
  const _AppBadge({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.r9),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: colors.ink,
          height: 15 / TdSize.fsSm,
        ),
      ),
    );
  }
}

/// The linking card OpenPencil draws while the strap link opens. The step count
/// has no source yet, free slot. The dots and the opening line stay.
class _LinkingCard extends StatelessWidget {
  const _LinkingCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp9,
        children: [
          Row(
            children: [
              Text(
                BandAlertsCopy.linkingStrap,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          const _ProgressDots(),
          Container(
            width: 230,
            height: TdSize.sp10,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rSm),
            ),
          ),
          Text(
            BandAlertsCopy.openingSession,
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
    );
  }
}

/// Ten progress dots, four filled while the link opens.
class _ProgressDots extends StatelessWidget {
  const _ProgressDots();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (var i = 0; i < 10; i++)
          Container(
            width: TdSize.sp20,
            height: TdSize.sp20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < 4 ? colors.dg : null,
              border: i < 4 ? null : Border.all(color: colors.df),
            ),
          ),
      ],
    );
  }
}

/// The bootstrapping body: skeleton rows and dots with no data behind them.
class _BootstrapBody extends StatelessWidget {
  const _BootstrapBody();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp18,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Row(
                children: [
                  Text(
                    BandAlertsCopy.readingSettings,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwBold,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    BandAlertsCopy.ellipsis,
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
              const _ProgressDots(),
              const _Skeleton(width: 210),
              const _Skeleton(width: 160),
              Text(
                BandAlertsCopy.oneMoment,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp18,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              _Skeleton(width: 240),
              _Skeleton(width: 190),
              _Skeleton(width: 220),
            ],
          ),
        ),
        const _DayDotsSkeleton(),
      ],
    );
  }
}

/// One grey skeleton bar.
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: width,
      height: TdSize.sp12,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rSm),
      ),
    );
  }
}

/// The 30 empty day dots of the bootstrapping frame.
class _DayDotsSkeleton extends StatelessWidget {
  const _DayDotsSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          for (var row = 0; row < 3; row++)
            Row(
              spacing: TdSize.sp8,
              children: [
                for (var i = 0; i < 10; i++)
                  Container(
                    width: TdSize.sp20,
                    height: TdSize.sp20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.df),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The toast OpenPencil draws over the blocked state. It is the message for a
/// tap on the master switch that the service refused, drawn statically
/// here; a later ticket can show it on demand.
///
/// OpenPencil fills this pill `$navon` in both modes, but the shared TdToast
/// has no fill override, so dark mode inverts its fill to cream. That
/// difference is reported, not worked around with a one-off colour.
class _BlockedToast extends StatelessWidget {
  const _BlockedToast();

  @override
  Widget build(BuildContext context) {
    return const TdToast(
      icon: TdIcons.lock,
      label: BandAlertsCopy.finishSetupFirst,
      size: TdToastSize.card,
    );
  }
}
