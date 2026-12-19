// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/bluetooth_off_copy.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The shared dialog that offers to turn Bluetooth on before a sync. Today
/// draws it over the page; the other manual-sync pages show it through
/// `runManualSyncPromptingBluetooth`.
class BluetoothOffDialog extends StatelessWidget {
  const BluetoothOffDialog({
    super.key,
    required this.onLater,
    required this.onTurnOn,
  });

  final VoidCallback onLater;
  final VoidCallback onTurnOn;

  /// OpenPencil draws the dialog 300 wide and its buttons 44 high.
  static const double _width = 300;
  static const double _buttonHeight = 44;

  static TextStyle _sans({
    required double size,
    required Color color,
    FontWeight weight = TdWeight.fwRegular,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
  );

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      width: _width,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp20,
        TdSize.sp20,
        TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.r24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: _buttonHeight,
              height: _buttonHeight,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.r15),
              ),
              child: Icon(
                TdIcons.bluetoothOff,
                size: TdSize.sp22,
                color: td.onac,
              ),
            ),
          ),
          Text(
            BluetoothOffCopy.title,
            style: _sans(
              size: TdSize.fsValue,
              weight: TdWeight.fwBold,
              color: td.ink,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            BluetoothOffCopy.body,
            style: _sans(size: TdSize.fsSm, color: td.mut),
          ),
          SizedBox(
            height: _buttonHeight,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdButton(
                    label: BluetoothOffCopy.later,
                    kind: ButtonKind.secondary,
                    height: _buttonHeight,
                    radius: TdSize.rXl,
                    onPressed: onLater,
                  ),
                ),
                Expanded(
                  child: TdButton(
                    label: BluetoothOffCopy.turnOn,
                    icon: TdIcons.bluetooth,
                    height: _buttonHeight,
                    radius: TdSize.rXl,
                    onPressed: onTurnOn,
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
