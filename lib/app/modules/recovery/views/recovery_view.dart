// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/modules/recovery/controllers/recovery_controller.dart';
import 'package:heliolytics/app/modules/recovery/views/recovery_strap_read.dart';

/// The Recovery page of one day: our score and what built it, the 30-day
/// baseline, and the strap's own reading underneath.
class RecoveryView extends GetView<RecoveryController> {
  const RecoveryView({super.key, this.showStrap = true});

  /// Whether the Strap's read block is part of the page. The Pen frames of
  /// `day-details/t3-recovery` crop the block out, so their captures pass
  /// false; the running screen keeps the block.
  final bool showStrap;

  static const String _title = 'Recovery';

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return ColoredBox(
      color: td.bg,
      child: SingleChildScrollView(
        child: Padding(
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
              const _BackBar(title: _title),
              ..._body(context, controller),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, RecoveryController c) {
    final date = c.dayLabel;
    switch (c.state) {
      case RecoveryState.loading:
        return const [
          _HeroSkeleton(),
          _DotsSkeleton(),
          _RowsSkeleton(),
          _TilesSkeleton(),
        ];
      case RecoveryState.error:
        return [
          _ProblemBanner(onRetry: c.load),
          const _HeroCard(date: '\u2014'),
          const _ErrorStatusCard(),
          const _FootNote(text: 'check your connection', size: TdSize.fsH3),
        ];
      case RecoveryState.nothingStored:
        return [
          _EmptyCard(date: date, onSync: c.load),
          const _FootNote(text: 'nothing to score', size: TdSize.fsHand),
        ];
      case RecoveryState.calibrating:
        final nights = c.learningNights ?? 0;
        return [
          _HeroCard(date: date, word: 'Learning', note: 'learning you'),
          _CalibrationCard(
            nights: nights,
            total: RecoveryController.calibrationNights,
          ),
          _RawSignalsCard(rows: c.rawSignals),
          const _EmptyBaselineCard(hint: 'Not enough nights yet.'),
          _StatusCard(
            text:
                'Calibrating · $nights of '
                '${RecoveryController.calibrationNights} nights.',
          ),
          if (showStrap) ..._strap(c),
        ];
      case RecoveryState.noBaseline:
        return [
          _HeroCard(
            date: date,
            word: 'No baseline',
            note: 'no baseline to compare',
          ),
          _RawSignalsCard(rows: c.rawSignals),
          const _EmptyBaselineCard(hint: 'No HRV nights yet.'),
          const _StatusCard(text: 'No usable HRV baseline yet.'),
          if (showStrap) ..._strap(c),
        ];
      case RecoveryState.noHrv:
        return [
          _HeroCard(date: date, word: 'No HRV', note: 'check the strap fit'),
          _RawSignalsCard(rows: c.rawSignals),
          _BaselineCard(
            average: c.baselineAverage,
            head: c.baselineNightsScored == null
                ? null
                : '${c.baselineNightsScored} nights',
          ),
          const _StatusCard(text: 'No overnight HRV this night.'),
          TdButton(
            label: 'Sync again',
            icon: TdIcons.refreshCw,
            kind: ButtonKind.secondary,
            onPressed: c.load,
          ),
        ];
      case RecoveryState.scored:
        return [
          _HeroCard(
            date: date,
            score: c.score,
            verdict: c.day.value?.verdict,
            note: c.bandIsLow ? 'body is fighting' : 'sleep carried you',
          ),
          _ContributorsCard(rows: c.contributors),
          _BaselineCard(
            average: c.baselineAverage,
            score: c.score,
            head: c.baselineAverage == null ? null : '${c.baselineAverage} avg',
          ),
          _StatusCard(
            text: '${c.baselineNightsScored ?? 0} nights scored.',
            flags: c.heldBackContributors,
          ),
          if (showStrap) ..._strap(c),
        ];
    }
  }

  List<Widget> _strap(RecoveryController c) => [
    RecoveryStrapReadCard(state: c.strapState, read: c.strapRead),
  ];
}

TextStyle _sans({
  required double size,
  required Color color,
  FontWeight weight = TdWeight.fwRegular,
  double? letterSpacing,
  double? height,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: letterSpacing,
  height: height,
);

/// The page title bar: back, the screen name, and this day's entries.
class _BackBar extends StatelessWidget {
  const _BackBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: () => Get.back()),
          const SizedBox(width: TdSize.sp10),
          Expanded(
            child: Text(
              title,
              style: _sans(
                size: TdSize.fsTitle,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
          TdIconButton(icon: TdIcons.calendar, onPressed: () {}),
          const SizedBox(width: TdSize.sp10),
          TdIconButton(icon: TdIcons.info, onPressed: () {}),
          const SizedBox(width: TdSize.sp10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Container(
              width: TdSize.sp32,
              height: TdSize.sp32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.card,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(TdIcons.listFilter, size: TdSize.sp16, color: td.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card surface of the page: the card fill, the card radius and its padding.
class _Card extends StatelessWidget {
  const _Card({required this.children, this.gap = TdSize.sp4});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: children,
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: _sans(
      size: TdSize.fsCaption,
      weight: TdWeight.fwMedium,
      letterSpacing: TdSize.lsCaps,
      color: context.td.mut,
    ),
  );
}

/// The hero: the score and its verdict, or the word that stands in for it.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.date,
    this.score,
    this.verdict,
    this.word,
    this.note,
  });

  final String date;
  final int? score;
  final Verdict? verdict;
  final String? word;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final value = score;
    final pendingWord = word;
    return _Card(
      gap: TdSize.sp6,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const _Caption('RECOVERY'),
            Text(
              date,
              style: _sans(size: TdSize.fsSm, color: td.mut),
            ),
          ],
        ),
        if (value != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Pen centres the font's natural line inside the 86 px line
              // box; Flutter would scale it, so keep natural metrics and
              // centre them in the box here.
              SizedBox(
                height: 86,
                child: Center(
                  child: OverflowBox(
                    fit: OverflowBoxFit.deferToChild,
                    maxHeight: double.infinity,
                    child: Text(
                      '$value',
                      style: _sans(
                        size: TdSize.fsHero,
                        weight: TdWeight.fwBold,
                        letterSpacing: -5,
                        color: td.ink,
                      ),
                    ),
                  ),
                ),
              ),
              if (verdict != null)
                TdVerdict(icon: _verdictIcon(verdict!), label: verdict!.label),
            ],
          )
        else if (pendingWord != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _PendingNumber(),
              _PendingChip(word: pendingWord),
            ],
          )
        else
          const Align(alignment: Alignment.centerLeft, child: _PendingNumber()),
        if (note != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                note!,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwSemibold,
                  height: 1.25,
                  color: td.acx,
                ),
              ),
            ],
          ),
      ],
    );
  }

  static IconData _verdictIcon(Verdict verdict) => switch (verdict) {
    Verdict.push || Verdict.train => TdIcons.arrowUpRight,
    Verdict.easy || Verdict.rest => TdIcons.arrowDownRight,
  };
}

/// The problem banner: the accent alert tile, the two lines and the retry.
class _ProblemBanner extends StatelessWidget {
  const _ProblemBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.r22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(
              TdIcons.triangleAlert,
              size: TdSize.sp24,
              color: td.onac,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  'Recovery unavailable',
                  style: _sans(
                    size: TdSize.fsBody,
                    weight: TdWeight.fwBold,
                    height: 1.2,
                    color: td.ink,
                  ),
                ),
                Text(
                  "Couldn't load this day",
                  style: _sans(size: TdSize.fsSm, height: 1.3, color: td.mut),
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp9,
                horizontal: TdSize.sp13,
              ),
              decoration: BoxDecoration(
                color: td.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Text(
                'Retry',
                style: _sans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: td.card,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The two skeleton dashes that stand in for a withheld score.
class _PendingNumber extends StatelessWidget {
  const _PendingNumber();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      width: 128,
      height: 88,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            for (var i = 0; i < 2; i++)
              Container(
                width: 60,
                height: TdSize.sp16,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The word chip beside a withheld score: a hollow dot and the state's word.
class _PendingChip extends StatelessWidget {
  const _PendingChip({required this.word});

  final String word;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp6,
        children: [
          const TdDot(kind: DotKind.pending),
          Text(
            word,
            style: _sans(
              size: TdSize.fsBody,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContributorsCard extends StatelessWidget {
  const _ContributorsCard({required this.rows});

  final List<ContributorRead> rows;

  static const Map<String, String> _labels = {
    'hrv': 'HRV',
    'sleeping_hr': 'Resting HR',
    'resp_rate': 'Breath',
    'sleep': 'Sleep',
  };

  static const Map<String, String> _units = {'hrv': 'ms', 'sleeping_hr': 'bpm'};

  static const Map<String, IconData> _icons = {
    'hrv': TdIcons.activity,
    'sleeping_hr': TdIcons.heart,
    'resp_rate': TdIcons.wind,
    'sleep': TdIcons.moon,
  };

  @override
  Widget build(BuildContext context) {
    return _Card(
      children: [
        const _Caption('CONTRIBUTORS'),
        for (var i = 0; i < rows.length; i++)
          _row(context, rows[i], last: i == rows.length - 1),
      ],
    );
  }

  Widget _row(BuildContext context, ContributorRead row, {bool last = false}) {
    final td = context.td;
    final unit = _units[row.name];
    final value = row.value;
    return SizedBox(
      height: 44,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TdSize.sp8,
              children: [
                Icon(
                  _icons[row.name] ?? TdIcons.activity,
                  size: TdSize.sp15,
                  color: td.mut,
                ),
                Expanded(
                  child: Text(
                    _labels[row.name] ?? row.name,
                    style: _sans(size: TdSize.fsBody, color: td.mut),
                  ),
                ),
                Text(
                  value == null
                      ? '\u2014'
                      : unit == null
                      ? value
                      : '$value $unit',
                  style: _sans(
                    size: TdSize.fsTitle,
                    weight: TdWeight.fwBold,
                    color: value == null ? td.dim : td.ink,
                  ),
                ),
                if (row.delta != null)
                  _DeltaChip(delta: row.delta!, tone: row.tone),
              ],
            ),
          ),
          if (!last) _Divider(color: td.line),
        ],
      ),
    );
  }
}

/// The 1 px line between two rows of a card, drawn on the row boundary.
class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: -0.5,
    height: 1,
    child: ColoredBox(color: color),
  );
}

/// The change against the baseline, tinted by whether the controller says it
/// helped.
class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.delta, required this.tone});

  final String delta;
  final ContributorTone tone;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final color = tone == ContributorTone.helps ? td.acx : td.mut;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp3,
        horizontal: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp3,
        children: [
          if (tone != ContributorTone.even)
            Icon(
              delta.startsWith('\u2212')
                  ? TdIcons.arrowDownRight
                  : TdIcons.arrowUpRight,
              size: TdSize.sp14,
              color: tone == ContributorTone.helps ? td.acx : td.dim,
            ),
          Text(
            delta,
            style: _sans(
              size: TdSize.fsCaption,
              weight: TdWeight.fwBold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// The four numbers a withheld score falls back to.
class _RawSignalsCard extends StatelessWidget {
  const _RawSignalsCard({required this.rows});

  final List<RawSignalRead> rows;

  static const Map<String, String> _labels = {
    'hrv': 'HRV',
    'sleeping_hr': 'Resting HR',
    'resp_rate': 'Breath',
    'sleep': 'Sleep',
  };

  static const Map<String, String> _units = {'hrv': 'ms', 'sleeping_hr': 'bpm'};

  static const Map<String, IconData> _icons = {
    'hrv': TdIcons.activity,
    'sleeping_hr': TdIcons.heart,
    'resp_rate': TdIcons.wind,
    'sleep': TdIcons.moon,
  };

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      children: [
        const _Caption('RAW SIGNALS'),
        for (var i = 0; i < rows.length; i++)
          SizedBox(
            height: 44,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: TdSize.sp8,
                    children: [
                      Icon(
                        _icons[rows[i].name] ?? TdIcons.activity,
                        size: TdSize.sp15,
                        color: td.mut,
                      ),
                      Expanded(
                        child: Text(
                          _labels[rows[i].name] ?? rows[i].name,
                          style: _sans(size: TdSize.fsBody, color: td.mut),
                        ),
                      ),
                      Text(
                        _value(rows[i]),
                        style: _sans(
                          size: TdSize.fsTitle,
                          weight: TdWeight.fwBold,
                          color: rows[i].value == '\u2014' ? td.dim : td.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < rows.length - 1) _Divider(color: td.line),
              ],
            ),
          ),
      ],
    );
  }

  static String _value(RawSignalRead row) {
    final unit = _units[row.name];
    if (unit == null || row.value == '\u2014') return row.value;
    return '${row.value} $unit';
  }
}

/// The 30-day baseline: where today sits over the average, or the empty track.
class _BaselineCard extends StatelessWidget {
  const _BaselineCard({required this.average, this.head, this.score});

  final int? average;
  final String? head;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final avg = average;
    final today = score;
    return _Card(
      gap: TdSize.sp12,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const _Caption('30-DAY BASELINE'),
            Text(
              head ?? '',
              style: _sans(size: TdSize.fsSm, color: td.mut),
            ),
          ],
        ),
        if (avg != null)
          SizedBox(
            height: TdSize.sp20,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final fill = today == null ? 0.0 : width * today / 100;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: TdSize.sp6,
                      height: TdSize.sp8,
                      child: Container(
                        decoration: BoxDecoration(
                          color: td.well,
                          borderRadius: BorderRadius.circular(TdSize.rXs),
                        ),
                      ),
                    ),
                    if (fill > 0)
                      Positioned(
                        left: 0,
                        top: TdSize.sp6,
                        width: fill,
                        height: TdSize.sp8,
                        child: Container(
                          decoration: BoxDecoration(
                            color: td.ac,
                            borderRadius: BorderRadius.circular(TdSize.rXs),
                          ),
                        ),
                      ),
                    if (today != null)
                      Positioned(
                        left: fill - 7,
                        top: 0,
                        width: TdSize.sp20,
                        height: TdSize.sp20,
                        child: Container(
                          decoration: BoxDecoration(
                            color: td.card,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    Positioned(
                      left: width * avg / 100 - 1,
                      top: TdSize.sp1,
                      width: 2,
                      height: TdSize.sp18,
                      child: ColoredBox(color: td.ink),
                    ),
                  ],
                );
              },
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              avg != null ? 'Baseline $avg' : '',
              style: _sans(size: TdSize.fsCaption, color: td.mut),
            ),
            Text(
              'Today ${today ?? '\u2014'}',
              style: _sans(
                size: TdSize.fsCaption,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The baseline card before any night counts: an empty track and the reason.
class _EmptyBaselineCard extends StatelessWidget {
  const _EmptyBaselineCard({required this.hint});

  final String hint;

  @override
  Widget build(BuildContext context) {
    return _Card(
      gap: TdSize.sp12,
      children: [
        const _Caption('30-DAY BASELINE'),
        const _DashedRow(),
        Text(
          hint,
          style: _sans(size: TdSize.fsSm, color: context.td.mut),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.text, this.flags = const []});

  final String text;

  /// The contributors holding the day back, in Pen order; empty draws none.
  final List<String> flags;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      gap: TdSize.sp10,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.info, size: TdSize.sp14, color: td.dim),
            Expanded(
              child: Text(
                text,
                style: _sans(size: TdSize.fsSm, color: td.mut, height: 1.4),
              ),
            ),
          ],
        ),
        if (flags.isNotEmpty)
          Wrap(
            spacing: TdSize.sp6,
            runSpacing: TdSize.sp6,
            children: [for (final name in flags) _FlagChip(name)],
          ),
      ],
    );
  }
}

/// One low-day flag: the accent pill with the contributor's own word.
class _FlagChip extends StatelessWidget {
  const _FlagChip(this.name);

  final String name;

  static const Map<String, String> _labels = {
    'hrv': 'HRV low',
    'sleeping_hr': 'RHR high',
    'resp_rate': 'Breath high',
    'skin_temp': 'Temp high',
    'sleep': 'Sleep short',
  };

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp11,
      ),
      decoration: BoxDecoration(
        color: td.ac,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        _labels[name] ?? name,
        style: _sans(
          size: TdSize.fsSm,
          weight: TdWeight.fwBold,
          color: td.onac,
        ),
      ),
    );
  }
}

class _ErrorStatusCard extends StatelessWidget {
  const _ErrorStatusCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      gap: TdSize.sp12,
      children: [
        const _DashedRow(),
        Text(
          'Nothing to show.',
          style: _sans(size: TdSize.fsLabel, color: context.td.mut),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.date, required this.onSync});

  final String date;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      gap: TdSize.sp14,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const _Caption('RECOVERY'),
            Text(
              date,
              style: _sans(size: TdSize.fsSm, color: td.mut),
            ),
          ],
        ),
        Text(
          'Nothing stored',
          style: _sans(
            size: TdSize.fsDisplayXs,
            weight: TdWeight.fwBold,
            letterSpacing: -1.5,
            color: td.ink,
          ),
        ),
        const _DashedRow(),
        Text(
          'No metrics for this day.',
          style: _sans(size: TdSize.fsLabel, color: td.mut),
        ),
        TdButton(label: 'Sync now', icon: TdIcons.refreshCw, onPressed: onSync),
      ],
    );
  }
}

class _CalibrationCard extends StatelessWidget {
  const _CalibrationCard({required this.nights, required this.total});

  final int nights;
  final int total;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      gap: TdSize.sp12,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const _Caption('BASELINE'),
            Text(
              '$nights of $total',
              style: _sans(
                size: TdSize.fsLabel,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp8,
          children: [
            for (var row = 0; row < total ~/ 7; row++)
              Row(
                spacing: TdSize.sp8,
                children: [
                  for (var i = row * 7; i < (row + 1) * 7 && i < total; i++)
                    if (i < nights)
                      Container(
                        width: TdSize.sp20,
                        height: TdSize.sp20,
                        decoration: BoxDecoration(
                          color: td.ac,
                          shape: BoxShape.circle,
                        ),
                      )
                    else
                      const TdDot(kind: DotKind.empty),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Twelve 8 px dashes marking a track with nothing on it yet.
class _DashedRow extends StatelessWidget {
  const _DashedRow();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp8,
      child: Row(
        spacing: TdSize.sp4,
        children: [
          for (var i = 0; i < 12; i++)
            Expanded(
              child: Container(
                height: TdSize.sp8,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rXs),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FootNote extends StatelessWidget {
  const _FootNote({required this.text, required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          text,
          style: TextStyle(
            fontFamily: TdFont.fontHand,
            fontSize: size,
            fontWeight: TdWeight.fwSemibold,
            height: 1.25,
            color: context.td.acx,
          ),
        ),
      ],
    );
  }
}

class _HeroSkeleton extends StatelessWidget {
  const _HeroSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      gap: TdSize.sp14,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 112,
            height: 58,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: td.dl,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
            ),
          ),
        ),
        _bar(td, radius: TdSize.rSm),
        _bar(td, radius: TdSize.rSm),
      ],
    );
  }
}

class _DotsSkeleton extends StatelessWidget {
  const _DotsSkeleton();

  @override
  Widget build(BuildContext context) {
    return _Card(
      gap: TdSize.sp10,
      children: [
        Column(
          spacing: TdSize.sp8,
          children: [
            for (var row = 0; row < 3; row++)
              Row(
                spacing: TdSize.sp8,
                children: [
                  for (var i = 0; i < 10; i++) const TdDot(kind: DotKind.empty),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _RowsSkeleton extends StatelessWidget {
  const _RowsSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      gap: TdSize.sp12,
      children: [for (var i = 0; i < 4; i++) _bar(td, radius: TdSize.rSm)],
    );
  }
}

class _TilesSkeleton extends StatelessWidget {
  const _TilesSkeleton();

  @override
  Widget build(BuildContext context) {
    return _Card(
      gap: TdSize.sp8,
      children: [_bar(context.td, radius: TdSize.rSm)],
    );
  }
}

Widget _bar(TdColors td, {required double radius}) => Container(
  height: TdSize.sp12,
  decoration: BoxDecoration(
    color: td.dl,
    borderRadius: BorderRadius.circular(radius),
  ),
);
