// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/setup/controllers/find_strap_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_copy.dart';
import 'package:heliolytics/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Setup step 4, first half: scan the room and pick the strap.
class FindStrapView extends GetView<FindStrapController> {
  const FindStrapView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state.value;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupScan),
        activeSegment: SetupWizard.stepNumber(Routes.setupScan),
        onBack: () => setupBack(Routes.setupScan),
        titleLines: switch (state) {
          FindStrapState.scanning => const ['Finding', 'your strap'],
          FindStrapState.scanningAgain => const ['Scanning', 'again'],
          FindStrapState.results => const ['Pick your', 'strap'],
          FindStrapState.noneFound => const ['No straps', 'in range'],
          FindStrapState.scanFailed => const ['Scan', 'failed'],
        },
        body: _FindStrapBody(
          state: state,
          devices: controller.devices,
          selectedId: controller.strap?.id,
          saveFailed: controller.saveFailed.value,
          onChoose: controller.choose,
        ),
        action: SetupCta(
          action: _action(state),
          footer: state == FindStrapState.results
              ? TdPill(
                  label: 'Scan again',
                  tone: PillTone.well,
                  onTap: () => unawaited(controller.scan()),
                )
              : null,
        ),
      );
    });
  }

  Widget _action(FindStrapState state) => switch (state) {
    FindStrapState.scanning ||
    FindStrapState.scanningAgain => const TdButton.setup(
      label: 'Scanning…',
      icon: TdIcons.loader,
      disabled: true,
    ),
    FindStrapState.results => TdButton.setup(
      label: controller.saving.value ? 'Saving…' : 'Connect',
      icon: controller.saving.value ? TdIcons.loader : TdIcons.watch,
      disabled: controller.strap == null,
      onPressed: controller.strap == null || controller.saving.value
          ? null
          : () => unawaited(_pickAndOpen()),
    ),
    FindStrapState.noneFound || FindStrapState.scanFailed => TdButton.setup(
      label: 'Scan again',
      icon: TdIcons.refreshCw,
      onPressed: () => unawaited(controller.scan()),
    ),
  };

  Future<void> _pickAndOpen() async {
    if (!await controller.pickStrap()) return;
    Get.toNamed(SetupWizard.after(Routes.setupScan));
  }
}

class _FindStrapBody extends StatelessWidget {
  const _FindStrapBody({
    required this.state,
    required this.devices,
    required this.selectedId,
    required this.saveFailed,
    required this.onChoose,
  });

  final FindStrapState state;
  final List<ScanDevice> devices;
  final String? selectedId;
  final bool saveFailed;
  final ValueChanged<ScanDevice> onChoose;

  static const List<String> _numbers = [
    'No',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
  ];

  static String _count(int count) =>
      count < _numbers.length ? _numbers[count] : '$count';

  /// Every strap and the three nearest others. Only a strap can be picked, and
  /// a room full of devices pushed Connect off the screen.
  Iterable<ScanDevice> get _shown => devices
      .where((device) => device.isStrap)
      .followedBy(devices.where((device) => !device.isStrap).take(3));

  int get _straps => devices.where((device) => device.isStrap).length;

  /// Such as `One strap, two strangers.`, counted from the list.
  String get _summary {
    final straps = _straps;
    final others = devices.length - straps;
    final found = '${_count(straps)} ${straps == 1 ? 'strap' : 'straps'}';
    if (others == 0) return '$found.';
    final word = others == 1 ? 'stranger' : 'strangers';
    return '$found, ${_count(others).toLowerCase()} $word.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget subtitle(String text) => Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        height: 15 / TdSize.fsSm,
        color: colors.mut,
      ),
    );
    final scanning = state == FindStrapState.scanning;
    final scanningAgain = state == FindStrapState.scanningAgain;
    final results = state == FindStrapState.results;
    final noneFound = state == FindStrapState.noneFound;
    final scanFailed = state == FindStrapState.scanFailed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp12,
      children: [
        if (scanning)
          const SetupHero(
            height: 170,
            icon: TdIcons.watch,
            discTop: 43,
            rings: SetupHero.scanRings,
            ripple: true,
          ),
        if (noneFound)
          const SetupHero(
            height: 150,
            icon: TdIcons.radar,
            discTop: 33,
            rings: SetupHero.narrowRings,
          ),
        if (scanning) subtitle('Bluetooth on · searching'),
        if (scanningAgain) subtitle('Looking once more…'),
        if (noneFound) subtitle('Bring it closer, then rescan.'),
        if (results) subtitle(_summary),
        if (results && saveFailed)
          const SetupBanner(
            icon: TdIcons.circleAlert,
            title: "Couldn't save the strap",
            subtitle: 'Tap Connect to try again.',
          ),
        if (scanFailed)
          const SetupBanner(
            icon: TdIcons.circleAlert,
            title: 'Scan failed',
            subtitle: 'Turn Bluetooth on, then retry.',
          ),
        if (results || scanningAgain)
          _DeviceList(
            devices: _shown,
            gap: results ? TdSize.sp2 : 0,
            selectedId: selectedId,
            onChoose: onChoose,
          ),
        if (scanning || scanningAgain) const SetupSkeleton(bars: 3),
        if (noneFound || scanFailed)
          SetupStatusCard(
            label: SetupCopy.nearbyDevices,
            value: !noneFound
                ? 'Unavailable'
                : devices.isEmpty
                ? SetupCopy.noDevices
                : SetupCopy.noStrap,
            caption: noneFound
                ? 'Strap may be asleep.'
                : 'Radio is off or busy.',
            active: false,
          ),
        const Spacer(),
        SetupNote(
          switch (state) {
            FindStrapState.scanning => 'keep it close',
            FindStrapState.scanningAgain => 'keep it close',
            FindStrapState.results =>
              _straps == 1 ? "that's the one" : 'pick yours',
            FindStrapState.noneFound => 'wake it with a tap',
            FindStrapState.scanFailed => 'radio first, scan second',
          },
          fontSize: scanFailed ? TdSize.fsValueLg : TdSize.fsH3,
          lineHeight: scanFailed ? 26 : 28,
        ),
      ],
    );
  }
}

class _DeviceList extends StatelessWidget {
  const _DeviceList({
    required this.devices,
    required this.gap,
    required this.selectedId,
    required this.onChoose,
  });

  final Iterable<ScanDevice> devices;
  final double gap;
  final String? selectedId;
  final ValueChanged<ScanDevice> onChoose;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: gap,
      children: [
        for (final device in devices)
          TdTap(
            selected: device.id == selectedId,
            control: true,
            onTap: device.isStrap ? () => onChoose(device) : null,
            child: _DeviceRow(
              device: device,
              selected: device.id == selectedId,
            ),
          ),
      ],
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({required this.device, required this.selected});

  final ScanDevice device;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 60,
      ),
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: device.isStrap ? colors.card : null,
        borderRadius: BorderRadius.circular(TdSize.rXl),
        border: selected ? Border.all(color: colors.ac) : null,
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: device.isStrap ? colors.ac : colors.well,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
            child: Icon(
              TdIcons.watch,
              size: 20,
              color: device.isStrap ? colors.onac : colors.acx,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp2,
              children: [
                // The mark moves under a name that needs the whole line.
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TdSize.sp6,
                  runSpacing: TdSize.sp2,
                  children: [
                    Text(
                      device.name,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwBold,
                        height: 19 / TdSize.fsBodyLg,
                        color: colors.ink,
                      ),
                    ),
                    if (device.isStrap)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: TdSize.sp2,
                          horizontal: TdSize.sp6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.ac,
                          borderRadius: BorderRadius.circular(TdSize.rPill),
                        ),
                        child: Text(
                          'STRAP',
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsTiny,
                            fontWeight: TdWeight.fwBold,
                            letterSpacing: 0.8,
                            height: 11 / TdSize.fsTiny,
                            color: colors.onac,
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  '${device.rssi} dBm',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    height: 14 / TdSize.fsCaption,
                    color: colors.mut,
                  ),
                ),
              ],
            ),
          ),
          // Close together, so the mark leaves the name its line.
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp4,
            children: [
              Text(
                device.near ? 'Near' : 'Far',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: device.near ? TdWeight.fwBold : TdWeight.fwMedium,
                  height: 17 / TdSize.fsLabel,
                  color: device.near ? colors.ink : colors.mut,
                ),
              ),
              if (selected) Icon(TdIcons.check, size: 16, color: colors.acx),
            ],
          ),
        ],
      ),
    );
  }
}
