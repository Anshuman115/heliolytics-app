// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/text_width.dart';

/// One figure under a workout hero; a null [value] was not measured.
typedef WorkoutTile = ({String label, String? value});

/// How many tiles of [most] fit side by side across the page when the widest
/// text in one takes [widest] and its padding [inset].
int workoutTileColumns(
  BuildContext context, {
  required double widest,
  required double inset,
  required int most,
}) {
  final page =
      MediaQuery.sizeOf(context).width - TdScreen.screenPadding.horizontal;
  var columns = most;
  while (columns > 1 &&
      widest + inset > (page - TdSize.sp8 * (columns - 1)) / columns) {
    columns--;
  }
  return columns;
}

/// Metric tiles across the page, three in a row, or fewer when a label or a
/// value needs more room.
class WorkoutTiles extends StatelessWidget {
  const WorkoutTiles(this.tiles, {super.key, this.ticks = false});

  final List<WorkoutTile> tiles;

  /// True while the values run, so their digits keep one width.
  final bool ticks;

  static const int _most = 3;
  static const double _gap = TdSize.sp8;

  /// The space [TdSignal] keeps beside its text.
  static const double _inset = TdSize.sp11;

  static const TextStyle _label = TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
  );
  static const TextStyle _value = TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsValue,
    fontWeight: TdWeight.fwBold,
  );

  int _columns(BuildContext context) {
    final valueStyle = ticks
        ? _value.copyWith(fontFeatures: tdTabularFigures)
        : _value;
    var widest = 0.0;
    for (final (:label, :value) in tiles) {
      widest = math.max(widest, textWidth(context, label, _label));
      if (value != null) {
        widest = math.max(widest, textWidth(context, value, valueStyle));
      }
    }
    return workoutTileColumns(
      context,
      widest: widest,
      inset: _inset,
      most: _most,
    );
  }

  @override
  Widget build(BuildContext context) {
    final columns = _columns(context);
    return DefaultTextStyle.merge(
      style: TextStyle(fontFeatures: ticks ? tdTabularFigures : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          for (var first = 0; first < tiles.length; first += columns)
            Row(
              spacing: _gap,
              children: [
                for (
                  var index = first;
                  index < math.min(first + columns, tiles.length);
                  index++
                )
                  Expanded(
                    child: MergeSemantics(
                      child: TdSignal(
                        label: tiles[index].label,
                        value: tiles[index].value,
                        tone: tiles[index].value == null
                            ? SignalTone.missing
                            : SignalTone.normal,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
