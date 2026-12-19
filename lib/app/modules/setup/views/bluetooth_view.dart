// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/setup/controllers/bluetooth_controller.dart';
import 'package:heliolytics/app/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Bluetooth: the phone's radio must be on before the strap can sync.
class BluetoothView extends StatefulWidget {
  const BluetoothView({super.key});

  @override
  State<BluetoothView> createState() => _BluetoothViewState();
}

class _BluetoothViewState extends State<BluetoothView>
    with WidgetsBindingObserver {
  BluetoothController get controller => Get.find<BluetoothController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from quick settings or the system dialog re-reads the
  /// adapter.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(controller.loadBluetooth());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = this.controller;
      final state = controller.bluetoothState;
      final requesting = state == SetupBluetoothState.requesting;
      final turnedOn = state == SetupBluetoothState.turnedOn;
      final title = switch (state) {
        SetupBluetoothState.turnedOn => const ['Bluetooth', 'is on'],
        SetupBluetoothState.requesting => const ['Turning', 'Bluetooth on'],
        SetupBluetoothState.off => const ['Bluetooth', 'is off'],
        SetupBluetoothState.refused => const ['Bluetooth', 'stayed off'],
      };
      final caveat = switch (state) {
        SetupBluetoothState.off => 'no radio, no sync',
        SetupBluetoothState.requesting => 'almost there',
        SetupBluetoothState.turnedOn => 'that was easy',
        SetupBluetoothState.refused => null,
      };
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupBluetooth),
        activeSegment: SetupWizard.stepNumber(Routes.setupBluetooth),
        onBack: () => setupBack(Routes.setupBluetooth),
        titleLines: title,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            _BluetoothHero(state: state),
            _RadioNote(state: state),
            _StatusCard(state: state),
            if (requesting) const _Skeleton(),
            const Spacer(),
            if (caveat != null) _RadioCaveat(caveat),
          ],
        ),
        action: SetupCta(
          action: TdButton.setup(
            label: requesting
                ? 'Turning on…'
                : turnedOn
                ? 'Continue'
                : 'Turn on Bluetooth',
            icon: requesting
                ? TdIcons.loader
                : turnedOn
                ? TdIcons.arrowRight
                : TdIcons.bluetooth,
            disabled: requesting,
            onPressed: requesting
                ? null
                : turnedOn
                ? () => Get.toNamed(SetupWizard.after(Routes.setupBluetooth))
                : () => unawaited(controller.turnOnBluetooth()),
          ),
        ),
      );
    });
  }
}

class _BluetoothHero extends StatelessWidget {
  const _BluetoothHero({required this.state});

  final SetupBluetoothState state;

  @override
  Widget build(BuildContext context) {
    final turnedOn = state == SetupBluetoothState.turnedOn;
    return SizedBox(
      width: double.infinity,
      height: 170,
      child: Stack(
        children: [
          if (turnedOn) ...[
            setupHeroCentred(33, const _HeroRing(104, 0.35)),
          ] else ...[
            setupHeroCentred(29, const _HeroRing(112, 0.22)),
            setupHeroCentred(14, const _HeroRing(143, 0.16)),
            setupHeroCentred(2, const _HeroRing(167, 0.1)),
          ],
          setupHeroCentred(43, const _HeroDisc()),
          setupHeroCentred(67, const _HeroIcon()),
        ],
      ),
    );
  }
}

class _HeroRing extends StatelessWidget {
  const _HeroRing(this.size, this.opacity);

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.ac.withValues(alpha: opacity)),
      ),
    );
  }
}

class _HeroDisc extends StatelessWidget {
  const _HeroDisc();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(shape: BoxShape.circle, color: colors.card),
    );
  }
}

class _HeroIcon extends StatelessWidget {
  const _HeroIcon();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Icon(TdIcons.bluetooth, size: 36, color: colors.acx);
  }
}

class _RadioNote extends StatelessWidget {
  const _RadioNote({required this.state});

  final SetupBluetoothState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final text = switch (state) {
      SetupBluetoothState.off => 'Sync needs a live radio.',
      SetupBluetoothState.requesting => 'Android is switching it on.',
      SetupBluetoothState.turnedOn => 'Radio is ready.',
      SetupBluetoothState.refused => 'The request was turned down.',
    };
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        height: 15 / TdSize.fsSm,
        color: colors.mut,
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final SetupBluetoothState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final status = switch (state) {
      SetupBluetoothState.off => 'Off',
      SetupBluetoothState.requesting => 'Turning on…',
      SetupBluetoothState.turnedOn => 'On',
      SetupBluetoothState.refused => 'Off',
    };
    final subtitle = switch (state) {
      SetupBluetoothState.off => 'Turn it on to continue.',
      SetupBluetoothState.requesting => 'Hang tight for a second.',
      SetupBluetoothState.turnedOn => 'Next: allow nearby scan.',
      SetupBluetoothState.refused => 'Try again, or use quick settings.',
    };
    final dotColor =
        state == SetupBluetoothState.off || state == SetupBluetoothState.refused
        ? colors.dim
        : colors.ac;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: TdSize.sp8,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dotColor,
                    ),
                  ),
                  Text(
                    'Bluetooth',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwMedium,
                      height: 19 / TdSize.fsBodyLg,
                      color: colors.ink,
                    ),
                  ),
                ],
              ),
              Text(
                status,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  height: 18 / TdSize.fsBody,
                  color: colors.ink,
                ),
              ),
            ],
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              height: 15 / TdSize.fsSm,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    BoxDecoration bar() => BoxDecoration(
      color: colors.well,
      borderRadius: BorderRadius.circular(TdSize.rPill),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Container(width: double.infinity, height: 10, decoration: bar()),
        Container(width: 200, height: 10, decoration: bar()),
      ],
    );
  }
}

class _RadioCaveat extends StatelessWidget {
  const _RadioCaveat(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontHand,
        fontSize: TdSize.fsH3,
        fontWeight: TdWeight.fwSemibold,
        height: 28 / TdSize.fsH3,
        color: colors.acx,
      ),
    );
  }
}
