// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/dot_grid.dart';
import 'package:heliolytics/core/widgets/strap_parts_card.dart';
import 'package:heliolytics/core/widgets/strap_parts_copy.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/value_fade.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';
import 'package:heliolytics/modules/recovery/views/recovery_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/recovery_contributors_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Recovery page of one day: the strap's score, its parts and the 30-day
/// baseline.
class RecoveryView extends GetView<RecoveryController> {
  const RecoveryView({super.key});

  static const String _title = 'Recovery';

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Obx(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            TdBackBar(
              title: _title,
              actions: [
                TdTap(
                  label: RecoveryContributorsCopy.title,
                  onTap: () => Get.toNamed<void>(
                    Routes.recoveryContributors(controller.dayKey),
                  ),
                  child: Container(
                    width: TdSize.sp32,
                    height: TdSize.sp32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: context.td.card,
                      borderRadius: BorderRadius.circular(TdSize.rXl),
                    ),
                    child: Icon(
                      TdIcons.listFilter,
                      size: TdSize.sp16,
                      color: context.td.ink,
                    ),
                  ),
                ),
              ],
            ),
            ..._body(context, controller),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, RecoveryController c) {
    final date = c.dayLabel;
    switch (c.state) {
      case RecoveryState.loading:
        return const [
          TdLoading(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                _HeroSkeleton(),
                _DotsSkeleton(),
                _RowsSkeleton(),
                _TilesSkeleton(),
              ],
            ),
          ),
        ];
      case RecoveryState.error:
        return [
          _ProblemBanner(onRetry: c.load),
          const _HeroCard(date: '\u2014'),
          const _ErrorStatusCard(),
          const _HandNoteRow(RecoveryCopy.checkConnection),
        ];
      case RecoveryState.nothingStored:
        return [
          _EmptyCard(
            date: date,
            sync: c.manualSync,
            onSync: c.syncNow,
          ),
          const _HandNoteRow(RecoveryCopy.nothingToScore),
        ];
      case RecoveryState.noScore:
        return [
          _HeroCard(date: date, word: RecoveryCopy.noScore),
          const _StatusCard(text: RecoveryCopy.noStrapScore),
          _RawSignalsCard(rows: c.rawSignals),
          if (c.baselineAverage != null)
            _BaselineCard(
              average: c.baselineAverage,
              nights: c.baselineNightsScored,
              day: c.scoreDayLabel,
            ),
          ManualSyncButton(
            sync: c.manualSync,
            label: 'Sync again',
            kind: ButtonKind.secondary,
            onPressed: c.syncNow,
          ),
        ];
      case RecoveryState.scored:
        final heldBack = [
          for (final part
              in c.day.value?.strapReadiness?.holdingBack ?? const <String>[])
            ?StrapPartsCopy.holdingBack(part),
        ];
        return [
          _HeroCard(
            date: date,
            score: c.score,
            verdict: c.day.value?.verdict,
            note: c.note,
          ),
          if (c.day.value?.strapReadiness case final strap?)
            StrapPartsCard(readiness: strap),
          _BaselineCard(
            average: c.baselineAverage,
            nights: c.baselineNightsScored,
            day: c.scoreDayLabel,
            score: c.score,
          ),
          if (heldBack.isNotEmpty)
            _StatusCard(text: RecoveryCopy.heldBack, flags: heldBack),
        ];
    }
  }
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

/// A card surface of the page: the card fill, the card radius and its padding.
class _Card extends StatelessWidget {
  const _Card({required this.children, this.gap = TdSize.sp4});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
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

/// Two ends of one line; the second moves under the first when large text
/// leaves no room.
class _Spread extends StatelessWidget {
  const _Spread({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: TdSize.sp8,
    runSpacing: TdSize.sp4,
    children: children,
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
        _Spread(
          children: [
            const _Caption('RECOVERY'),
            Text(
              date,
              style: _sans(size: TdSize.fsSm, color: td.mut),
            ),
          ],
        ),
        if (value != null)
          MergeSemantics(
            child: _Spread(
              children: [
                // OpenPencil centres the font's natural line inside the 86 px
                // line box; Flutter would scale it, so keep natural metrics and
                // centre them in the box here.
                SizedBox(
                  height: 86,
                  child: Center(
                    widthFactor: 1,
                    child: OverflowBox(
                      fit: OverflowBoxFit.deferToChild,
                      maxHeight: double.infinity,
                      child: ValueFade(
                        entity: date,
                        value: value,
                        child: Text(
                          '$value',
                          textScaler: TextScaler.noScaling,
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
                ),
                if (verdict != null)
                  TdVerdict(
                    icon: TdVerdict.arrowFor(verdict!),
                    label: verdict!.label,
                  ),
              ],
            ),
          )
        else if (pendingWord != null)
          _Spread(
            children: [
              const _PendingNumber(),
              _PendingChip(word: pendingWord),
            ],
          )
        else
          const Align(alignment: Alignment.centerLeft, child: _PendingNumber()),
        if (note != null)
          Align(alignment: Alignment.centerRight, child: TdHandNote(note!)),
      ],
    );
  }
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
          TdTap(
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

/// The four readings of a night without a score.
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
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
                  child: MergeSemantics(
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

/// The 30-day baseline: where the day sits against the usual score. A day
/// without a score, or a user without a baseline, has no mark for it.
class _BaselineCard extends StatelessWidget {
  const _BaselineCard({
    required this.average,
    required this.nights,
    required this.day,
    this.score,
  });

  final int? average;
  final int? nights;
  final String day;
  final int? score;

  /// The score circle's radius: it stays inside the track at 0 and 100.
  static const double _radius = TdSize.sp8;

  Widget _circle(TdColors td, double size, double outline) => DecoratedBox(
    decoration: BoxDecoration(
      color: td.ac,
      shape: BoxShape.circle,
      border: Border.all(color: td.ink, width: outline),
    ),
    child: SizedBox.square(dimension: size),
  );

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final avg = average;
    final today = score;
    final scored = nights;
    return _Card(
      gap: TdSize.sp12,
      children: [
        _Spread(
          children: [
            const _Caption('30-DAY BASELINE'),
            if (scored != null)
              Text(
                RecoveryCopy.nightsScored(scored),
                style: _sans(size: TdSize.fsSm, color: td.mut),
              ),
          ],
        ),
        Semantics(
          container: true,
          label: RecoveryCopy.spokenBaseline(day, today, avg),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              SizedBox(
                height: TdSize.sp18,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Both marks share one scale, inset by the circle.
                    final span = constraints.maxWidth - _radius * 2;
                    double at(int value) =>
                        _radius + span * value.clamp(0, 100) / 100;
                    return Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: TdSize.sp5,
                          height: TdSize.sp8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: td.well,
                              borderRadius: BorderRadius.circular(TdSize.rXs),
                            ),
                          ),
                        ),
                        if (today != null)
                          Positioned(
                            left: 0,
                            top: TdSize.sp5,
                            width: at(today),
                            height: TdSize.sp8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: td.ink,
                                borderRadius: BorderRadius.circular(TdSize.rXs),
                              ),
                            ),
                          ),
                        if (avg != null)
                          Positioned(
                            key: const ValueKey('baseline-usual'),
                            left: at(avg) - TdSize.sp1,
                            top: 0,
                            width: TdSize.sp2,
                            height: TdSize.sp18,
                            child: ColoredBox(color: td.ink),
                          ),
                        if (today != null)
                          Positioned(
                            key: const ValueKey('baseline-score'),
                            left: at(today) - _radius,
                            top: TdSize.sp1,
                            child: _circle(td, _radius * 2, TdSize.sp2),
                          ),
                      ],
                    );
                  },
                ),
              ),
              _Spread(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp6,
                    children: [
                      if (avg != null)
                        ColoredBox(
                          color: td.ink,
                          child: const SizedBox(
                            width: TdSize.sp2,
                            height: TdSize.sp12,
                          ),
                        ),
                      Text(
                        avg == null
                            ? RecoveryCopy.noBaseline
                            : RecoveryCopy.usual(avg),
                        style: _sans(size: TdSize.fsCaption, color: td.mut),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp6,
                    children: [
                      if (today != null) _circle(td, TdSize.sp10, 1.5),
                      Text(
                        RecoveryCopy.dayScore(day, today),
                        style: _sans(
                          size: TdSize.fsCaption,
                          weight: TdWeight.fwBold,
                          color: td.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.text, this.flags = const []});

  final String text;

  /// The chip words for the parts holding the day back; empty draws none.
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
            children: [for (final label in flags) _FlagChip(label)],
          ),
      ],
    );
  }
}

/// One low-day flag: the accent pill with the part's word.
class _FlagChip extends StatelessWidget {
  const _FlagChip(this.label);

  final String label;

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
        label,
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
  const _EmptyCard({
    required this.date,
    required this.sync,
    required this.onSync,
  });

  final String date;
  final ManualSync sync;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      gap: TdSize.sp14,
      children: [
        _Spread(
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
        ManualSyncButton(sync: sync, label: 'Sync now', onPressed: onSync),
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

/// A state note line under a card, right aligned as in OpenPencil.
class _HandNoteRow extends StatelessWidget {
  const _HandNoteRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.centerRight, child: TdHandNote(text));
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
      children: [DotGrid(dot: (_) => const TdDot(kind: DotKind.empty))],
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
