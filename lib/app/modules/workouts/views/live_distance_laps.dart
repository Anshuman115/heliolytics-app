// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The laps card that replaces the map hint in the lap-marked frame.
class LiveDistanceLaps extends StatelessWidget {
  const LiveDistanceLaps({super.key, required this.controller});

  final LiveDistanceController controller;

  static const int _maxRows = 3;

  /// The longest bar, at the slowest lap, and the extra width the shortest
  /// lap's bar gains.
  static const double _minBar = 150;
  static const double _barRange = 32;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final laps = controller.laps;
    final rows = laps.length <= _maxRows
        ? laps
        : laps.sublist(laps.length - _maxRows);
    final times = controller.lapTimes;
    final seconds = [
      for (final lap in rows) times.firstWhere((time) => time.n == lap.n).sec,
    ];
    final fastest = seconds.reduce((a, b) => a < b ? a : b);
    final slowest = seconds.reduce((a, b) => a > b ? a : b);
    final newest = rows.isEmpty ? null : rows.last.n;
    return Container(
      height: 126,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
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
                LiveDistanceCopy.laps,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                '${laps.length}',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
          for (var index = 0; index < rows.length; index++)
            _LapRow(
              name: LiveDistanceCopy.lapName(rows[index].n),
              seconds: seconds[index],
              width: _barWidth(seconds[index], fastest, slowest),
              newest: rows[index].n == newest,
            ),
        ],
      ),
    );
  }

  double _barWidth(int seconds, int fastest, int slowest) {
    if (slowest == fastest) return _minBar + _barRange / 2;
    final ratio = (slowest - seconds) / (slowest - fastest);
    return _minBar + ratio * _barRange;
  }
}

class _LapRow extends StatelessWidget {
  const _LapRow({
    required this.name,
    required this.seconds,
    required this.width,
    required this.newest,
  });

  final String name;
  final int seconds;
  final double width;
  final bool newest;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 17,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            width: 40,
            child: Text(
              name,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
          Container(
            width: width,
            height: 12,
            decoration: BoxDecoration(
              color: newest ? colors.ac : colors.well,
              borderRadius: BorderRadius.circular(TdSize.rSm),
            ),
          ),
          const Spacer(),
          Text(
            LiveDistanceCopy.clock(seconds),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}
