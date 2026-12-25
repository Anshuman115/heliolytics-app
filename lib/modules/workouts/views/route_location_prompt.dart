// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/workouts/route_location_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_location_permission.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

const _permission = PlatformWorkoutLocationPermission();

RouteLocationStorage get _storage => Get.find<RouteLocationStorage>();

/// Asks for location as an outdoor workout starts, giving the reason before
/// Android's prompt. After Not now or a refusal it no longer asks by itself.
Future<void> askForRouteLocation() async {
  if (await _permission.isAllowed() || _storage.declined) return;
  if (!await _explain() || !await _permission.request()) {
    await _storage.setDeclined();
  }
}

/// What Turn on does for an outdoor sport; true when location is usable.
Future<bool> turnOnRouteLocation() async {
  final serviceOn = await Geolocator.isLocationServiceEnabled();
  if (serviceOn && !await _permission.isAllowed() && !await _explain()) {
    await _storage.setDeclined();
    return false;
  }
  final usable = await _permission.turnOn();
  if (!usable && serviceOn) await _storage.setDeclined();
  return usable;
}

Future<bool> _explain() async =>
    await Get.dialog<bool>(const RouteLocationDialog()) ?? false;

/// The one sentence that says why location is asked for, in the running
/// workout dialog's style.
class RouteLocationDialog extends StatelessWidget {
  const RouteLocationDialog({super.key});

  static const double _width = 300;
  static const double _buttonHeight = 44;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: _width,
          margin: const EdgeInsets.all(TdSize.sp16),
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                Text(
                  ReadyCopy.locationReason,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                TdButton(
                  label: ReadyCopy.locationContinue,
                  icon: TdIcons.mapPin,
                  height: _buttonHeight,
                  radius: TdSize.rXl,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                TdButton(
                  label: ReadyCopy.locationNotNow,
                  kind: ButtonKind.secondary,
                  height: _buttonHeight,
                  radius: TdSize.rXl,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
